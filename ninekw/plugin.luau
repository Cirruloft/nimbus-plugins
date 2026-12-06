-- 9kw.eu
--
-- Every call is a GET of /index.cgi with `action` and the API key.
--
-- Accounts: action=usercaptchaguthaben -> the credits of the account.
-- Solve:    action=usercaptchaupload with the site key -> the captcha's number, then
--           action=usercaptchacorrectdata until it has an answer.
--
-- Errors come as "<4 digits> <message>", as text or in the `error` field.

local API = "https://www.9kw.eu/index.cgi"
local NAME = "9kw.eu"

-- The `oldsource` value for each captcha kind Nimbus names.
local SOURCES = { recaptcha_v2 = "recaptchav2", hcaptcha = "hcaptcha" }

-- Seconds the service's users get for the captcha; the plugin polls that long.
local TIMEOUT = 180

-- Error numbers that mean the key is wrong or may not be used.
local KEY_ERRORS = { 1, 2, 3, 4, 5, 24, 26, 30, 32, 34, 35, 36, 55 }

-- Minutes to pause the account for the error numbers that are limits.
local LIMITS = { [11] = 60, [15] = 1, [31] = 1440, [33] = 60, [56] = 15 }

local function failure(number, message)
	local reason = NAME .. ": " .. message
	if LIMITS[number] then
		fail.account_unavailable(reason, LIMITS[number])
	end
	for _, known in ipairs(KEY_ERRORS) do
		if number == known then
			fail.invalid_credentials()
		end
	end
	fail.unavailable(reason, 1)
end

-- A call of the API with the fields `query`; the decoded answer, or its error as a failure.
local function call(query)
	local address = API .. "?json=1&source=nimbus&apikey=" .. url.encode(session.get("key"))
	for name, value in pairs(query) do
		address = address .. "&" .. name .. "=" .. url.encode(value)
	end
	local answer = http.get(address)
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		local number, message = table.unpack(text.captures(answer.body or "", [[^\s*(\d{4}) (.+)]]) or {})
		if number then
			failure(tonumber(number), message)
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of the API")
	end
	if type(decoded.error) == "string" and decoded.error ~= "" then
		local number = tonumber(text.capture(decoded.error, [[^(\d{1,4})]]))
		if not number then
			fail.invalid_credentials()
		end
		failure(number, decoded.error)
	end
	return decoded
end

function login(credentials)
	session.set("key", credentials.password)
	local credits = tonumber(call({ action = "usercaptchaguthaben" }).credits) or 0
	if credits <= 0 then
		fail.account_unavailable(NAME .. ": no credits left", 60)
	end
	return { kind = "premium" }
end

function solve(challenge)
	local source = SOURCES[challenge.kind]
	if not source then
		fail.captcha_required()
	end
	local created = call({
		action = "usercaptchaupload",
		interactive = "1",
		oldsource = source,
		pageurl = challenge.page_url,
		maxtimeout = tostring(TIMEOUT),
		["data-sitekey"] = challenge.site_key,
	})
	if created.captchaid == nil then
		fail.outdated("captchaid of the upload")
	end
	local id = type(created.captchaid) == "number" and string.format("%d", created.captchaid) or tostring(created.captchaid)
	for _ = 1, TIMEOUT / 5 do
		local state = call({ action = "usercaptchacorrectdata", id = id })
		if tonumber(state.try_again) ~= 1 then
			if type(state.answer) ~= "string" or state.answer == "" then
				fail.unavailable(NAME .. ": nobody solved the captcha", 1)
			end
			return state.answer
		end
		wait(5)
	end
	fail.unavailable(NAME .. ": no answer within three minutes", 1)
end
