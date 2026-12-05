-- 1fichier.com
--
-- Free:     download page (name, size, countdown on the button) -> wait -> post the form
--           f1 -> page with the link to the file on a download server.
-- Premium:  API download/get_token with the account's API key -> file URL.
-- Accounts: API user/info with the key tells whether the subscription still runs.

local SITE = "https://1fichier.com"
local API = "https://api.1fichier.com/v1"

-- Extra time on top of the countdown, so the form is never sent too early.
local COUNTDOWN_MARGIN = 1.1
local DEFAULT_COUNTDOWN = 60

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[a-z0-9]+$]]) then
		fail.outdated(what)
	end
	return value
end

local function page_url(link)
	return SITE .. "/?" .. token(link.id, "file id") .. "&lg=en"
end

local function download_page(link)
	local page = http.get(page_url(link))
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	if page.status >= 500 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[<span class="tier-name">\s*([^<>]+?)\s*</span>]])
		or page:capture([[(?i)>\s*File\s*name\s*:\s*</td>\s*<td[^>]*>\s*([^<>]+?)\s*</td>]])
	return name and text.decode_entities(name)
end

local function file_size(page)
	local size = page:capture([[<span class="tier-feat">\s*([\d.,]+\s*[KMGT]?B)\s*</span>]])
		or page:capture([[(?i)>\s*Size\s*:\s*</td>\s*<td[^>]*>\s*([\d.,]+\s*[KMGT]?B)\s*</td>]])
	return size and text.size(size)
end

-- An API call with the account's key; the decoded answer.
local function api(path, key, body)
	local answer = http.request({
		url = API .. path,
		method = "POST",
		headers = { Authorization = "Bearer " .. key, ["Content-Type"] = "application/json" },
		body = body,
	})
	if answer.status == 401 or answer.status == 403 then
		fail.invalid_credentials()
	end
	local result = answer:json()
	if type(result) ~= "table" then
		fail.unexpected_status(answer.status)
	end
	return result
end

local function premium_file(link, key)
	local result = api("/download/get_token.cgi", key, json.encode({ url = SITE .. "/?" .. token(link.id, "file id") }))
	if result.status ~= "OK" or type(result.url) ~= "string" then
		local message = tostring(result.message or "no file URL")
		if text.matches(message, [[(?i)not found|deleted|does not exist]]) then
			fail.offline()
		end
		fail.unavailable("1fichier: " .. message, 30)
	end
	return result.url
end

-- The link to the file on the page after the free form.
local function free_link(page)
	return page:capture([[href="(https://[a-z0-9-]+\.1fichier\.com/[A-Za-z0-9][^"]{8,})"[^>]*class="[^"]*\bok\b]])
		or page:capture([[href="(https://(?:a-|[a-z]-?\d)[a-z0-9-]*\.1fichier\.com/[A-Za-z0-9][^"]{8,})"]])
end

local function free_file(link, page)
	local f = form.find(page, "f1") or fail.outdated("download form")
	local countdown = tonumber(page:capture([[(?s)id="dlw"[^>]*>[^<]*?(\d+)\s*<]])) or DEFAULT_COUNTDOWN
	wait(countdown * COUNTDOWN_MARGIN)
	local key = page:contains("g-recaptcha") and page:capture([=[data-sitekey\s*=\s*["']([^"']+)["']]=])
	if key then
		f:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	end
	local after = http.submit(f)
	errors.check(after)
	local file = free_link(after)
	if not file then
		if after:matches([[(?i)captcha]]) then
			fail.captcha_required()
		end
		fail.outdated("link to the file after the free form")
	end
	return file
end

function check(link)
	local page = download_page(link)
	return { name = file_name(page), size = file_size(page) }
end

function resolve(link, ctx)
	local key = session.get("api_key")
	if ctx.mode == "account" and key then
		return { url = premium_file(link, key) }
	end
	local page = download_page(link)
	return { url = free_file(link, page), file_name = file_name(page), referer = page.url }
end

function login(credentials)
	local key = credentials.password
	if not text.matches(key, [[^[A-Za-z0-9_=-]{16,}$]]) then
		-- 1fichier accounts log in to Nimbus with their API key, not the site password.
		fail.invalid_credentials()
	end
	local info = api("/user/info.cgi", key, "{}")
	if info.status ~= "OK" then
		fail.invalid_credentials()
	end
	session.set("api_key", key)
	local valid_until = type(info.subscription_end) == "string" and text.date(info.subscription_end)
	if valid_until and valid_until > os.time() then
		return { kind = "premium", valid_until = valid_until }
	end
	return { kind = "free" }
end
