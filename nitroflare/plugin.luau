-- nitroflare.com
--
-- Check:    API getFileInfo (public) -> name, size, status.
-- Free:     post goToFreePage on the file page -> start the timer -> wait -> the user solves
--           the hCaptcha -> fetchDownload answers with the link to the file.
-- Premium:  API getDownloadLink with the account's e-mail and premium key -> file URL.
-- Accounts: API getKeyInfo tells whether the premium key is still active.

local SITE = "https://nitroflare.com"
local API = SITE .. "/api/v2"

-- Extra time on top of the timer, so the captcha is never sent too early.
local TIMER_MARGIN = 1.1
local DEFAULT_TIMER = 120

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9]+$]]) then
		fail.outdated(what)
	end
	return value
end

-- An API call; the decoded `result`, or the error mapped to a failure.
local function api(method, query)
	local parts = {}
	for name, value in pairs(query) do
		table.insert(parts, name .. "=" .. url.encode(value))
	end
	table.sort(parts)
	local answer = http.get(API .. "/" .. method .. "?" .. table.concat(parts, "&"))
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		fail.unexpected_status(answer.status)
	end
	if decoded.type ~= "success" then
		local message = tostring(decoded.message or "error")
		local minutes = tonumber(text.capture(message, [[(?i)wait (\d+) minutes]]))
		if minutes then
			fail.wait(minutes)
		end
		if decoded.code == 8 or text.matches(message, [[(?i)wrong login|premium key]]) then
			fail.invalid_credentials()
		end
		if text.matches(message, [[(?i)not found|removed|doesn.t exist]]) then
			fail.offline()
		end
		fail.unavailable("Nitroflare: " .. message, 30)
	end
	return decoded.result or {}
end

local function file_info(link)
	local id = token(link.id, "file id")
	local files = api("getFileInfo", { files = id }).files
	local file = type(files) == "table" and files[id]
	if type(file) ~= "table" or file.status ~= "online" then
		fail.offline()
	end
	return file
end

local function premium_file(link, credentials)
	local result = api("getDownloadLink", {
		file = token(link.id, "file id"),
		user = credentials.user,
		premiumKey = credentials.key,
	})
	if type(result.url) ~= "string" then
		fail.outdated("file URL in getDownloadLink")
	end
	return result.url
end

-- Text of an HTML snippet, for messages.
local function plain(html)
	local stripped = string.gsub(html, "<[^>]+>", " ")
	return text.decode_entities((string.gsub(stripped, "%s+", " "):match("^%s*(.-)%s*$")))
end

local function free_ajax(fields)
	local answer = http.request({
		url = SITE .. "/ajax/freeDownload.php",
		method = "POST",
		form = fields,
		headers = { ["X-Requested-With"] = "XMLHttpRequest" },
	})
	errors.check(answer)
	if answer.status >= 400 then
		fail.unexpected_status(answer.status)
	end
	return answer
end

local function free_file(link, info)
	if info.premiumOnly == true then
		fail.premium_required()
	end
	local id = token(link.id, "file id")
	local page = http.request({ url = SITE .. "/view/" .. id, method = "POST", form = { goToFreePage = "" } })
	errors.check(page)
	local key = page:capture([[class="h-captcha"\s+data-sitekey="([^"]+)"]]) or fail.outdated("hCaptcha on the free page")
	local timer = tonumber(page:capture([[var timerSeconds = (\d+);]])) or DEFAULT_TIMER

	local started = free_ajax({ method = "startTimer", fileId = id })
	if plain(started.body) ~= "1" then
		fail.unavailable("Nitroflare: " .. plain(started.body), 30)
	end
	wait(timer * TIMER_MARGIN)

	local answer = captcha.hcaptcha(key, page.url)
	local result = free_ajax({
		method = "fetchDownload",
		["g-recaptcha-response"] = answer,
		["h-captcha-response"] = answer,
	})
	if string.sub(result.body, 1, 1) == "0" then
		fail.unavailable("Nitroflare: " .. plain(string.sub(result.body, 2)), 5)
	end
	local file = result:capture([[<a[^>]*id="download"[^>]*href="([^"]+)"]])
		or result:capture([[href="([^"]+)"[^>]*id="download"]])
		or fail.outdated("link to the file after the captcha")
	return file, page.url
end

function check(link)
	local file = file_info(link)
	return { name = file.name, size = tonumber(file.size) }
end

function resolve(link, ctx)
	local info = file_info(link)
	local user, key = session.get("user"), session.get("premium_key")
	if ctx.mode == "account" and user and key then
		return { url = premium_file(link, { user = user, key = key }), file_name = info.name }
	end
	local file, referer = free_file(link, info)
	return { url = file, file_name = info.name, referer = referer }
end

function login(credentials)
	local result = api("getKeyInfo", { user = credentials.username, premiumKey = credentials.password })
	if result.status ~= "active" then
		if result.status == "expired" then
			fail.expired()
		end
		fail.invalid_credentials()
	end
	session.set("user", credentials.username)
	session.set("premium_key", credentials.password)
	return { kind = "premium", valid_until = type(result.expiryDate) == "string" and text.date(result.expiryDate) or nil }
end
