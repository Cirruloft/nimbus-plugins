-- uploadcafe.com
--
-- The file page shows name and size and carries a CSRF token. The site checks a captcha
-- (/download/<id>/verify), then /download/<id>/prepare has the form whose answer is the file.

local SITE = "https://uploadcafe.com"

local function file_page(link)
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 or page:matches([[>\s*File Not Found]]) or not page:matches([[const fileId = \d+;]]) then
		fail.offline()
	end
	return page
end

local function shown(page)
	local name = page:capture([[File Name</div>\s*<div[^>]*title="([^"]+)]])
		or page:capture([[<title>Uploadcafe - Download ([^<]+)</title>]])
	local size = page:capture([[Size</div>\s*<div[^>]*>([^<]+)</div>]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name, size and text.size(size)
end

-- The answer to the page's captcha: Turnstile, hCaptcha or reCAPTCHA.
local function solved(page)
	local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("captcha key")
	if page:contains("cf-turnstile") then
		return captcha.turnstile(key, page.url)
	end
	if page:contains("h-captcha") then
		return captcha.hcaptcha(key, page.url)
	end
	return captcha.recaptcha_v2(key, page.url)
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = file_page(link)
	local name = shown(page)
	local token = page:capture([[const csrfToken = "([^"]+)]]) or fail.outdated("CSRF token")
	local answer = solved(page)
	local verdict = http.request({
		url = SITE .. "/download/" .. link.id .. "/verify",
		method = "POST",
		headers = { ["x-csrf-token"] = token },
		json = {
			["cf-turnstile-response"] = answer,
			["g-recaptcha-response"] = answer,
			["h-captcha-response"] = answer,
		},
	})
	local data = verdict:json()
	if type(data) ~= "table" or data.success ~= true then
		local message = type(data) == "table" and data.message
		if type(message) == "string" and message ~= "" then
			fail.unavailable("Uploadcafe: " .. message, 5)
		end
		fail.outdated("captcha check")
	end
	local ready = http.get(SITE .. "/download/" .. link.id .. "/prepare")
	local download = form.matching(ready, [[(?i)id="download-form"]]) or fail.outdated("download form")
	return { url = download.action, form = download:fields(), file_name = name }
end
