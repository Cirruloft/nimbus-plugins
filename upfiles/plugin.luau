-- upfiles.com
--
-- The file page shows name and size. "Free download" leads to a captcha (the kind is named
-- in the page's settings), then to a countdown, and the last form (/file/go) is answered
-- with the file.

-- Domains the site no longer uses; their links work on the main domain.
local GONE = { ["upfiles.io"] = true, ["upfiles.app"] = true, ["upfilesurls.com"] = true }

local function origin(link)
	local host = string.lower(text.capture(link.url, [[(?i)^https?://(?:www\.)?([^/:?#]+)]]) or "")
	if host == "" or GONE[host] then
		host = "upfiles.com"
	end
	return "https://" .. host
end

local function file_page(link)
	local page = http.get(origin(link) .. "/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	if page.status == 403 then
		fail.unavailable("UpFiles: the file cannot be reached at the moment", 30)
	end
	return page
end

local function shown(page)
	local name = page:capture([[class="file-title[^"]+"[^>]*>([^<]+)</div>]])
	local size = page:capture([[<h[0-9]>\s*Download(?:\s*:)? [^<]* \(([0-9.]+ [A-Za-z]{1,5})\)</h[0-9]>]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name, size and text.size(size)
end

local function key_of(config, name)
	local key = config[name]
	return type(key) == "string" and key ~= "" and key or nil
end

-- The form fields with the answer to the captcha the settings ask for; none without one.
local function solved(config, page_url)
	local kind = type(config.captchatype) == "string" and string.lower(config.captchatype) or nil
	if not kind and config.captcha_download ~= true then
		return {}
	end
	local turnstile = key_of(config, "turnstile_site_key")
	if turnstile then
		return { ["cf-turnstile-response"] = captcha.turnstile(turnstile, page_url) }
	end
	if kind == "recaptcha_v2_checkbox" then
		local key = key_of(config, "recaptcha_v2_checkbox_site_key") or fail.outdated("reCAPTCHA key")
		return { ["g-recaptcha-response"] = captcha.recaptcha_v2(key, page_url) }
	end
	local key = key_of(config, "hcaptcha_checkbox_site_key") or fail.outdated("captcha key")
	local answer = captcha.hcaptcha(key, page_url)
	return { ["g-recaptcha-response"] = answer, ["h-captcha-response"] = answer }
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = file_page(link)
	local name = shown(page)
	local token = page:capture([[csrf-token" content="([^"]+)"]]) or fail.outdated("CSRF token")
	local step = http.post(page.url, { _token = token, download_type = "free" })
	local raw = step:capture([[(?s)id="app-config">(\{.*?\})</script>]]) or fail.outdated("page settings")
	local config = json.decode(raw)
	if type(config) ~= "table" then
		fail.outdated("page settings")
	end
	local fields = solved(config, step.url)
	fields._token = token
	fields.action = "captcha"
	step = http.post(step.url, fields)
	local data = step:capture([[view_form_data" value="([^"]+)"]]) or fail.outdated("download form")
	wait(tonumber(step:capture([[class="timer-value"[^>]*>\s*(\d+)]])) or 0)
	return {
		url = step:join("/file/go"),
		form = { _token = token, view_form_data = text.decode_entities(data) },
		file_name = name,
		referer = step.url,
	}
end
