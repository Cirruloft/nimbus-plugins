-- Captchas.io
--
-- Accounts: GET /res.php?action=getbalance with the API key.
-- Solve:    POST /in.php with the captcha, then GET /res.php?action=get until the answer
--           is ready.

local API = "https://api.captchas.io"
local NAME = "Captchas.io"

-- The upload fields for each captcha kind Nimbus names.
local UPLOADS = {
	recaptcha_v2 = function(challenge)
		return { method = "userrecaptcha", googlekey = challenge.site_key, version = "v2" }
	end,
	hcaptcha = function(challenge)
		return { method = "hcaptcha", sitekey = challenge.site_key }
	end,
	turnstile = function(challenge)
		return { method = "turnstile", sitekey = challenge.site_key }
	end,
}

-- The word the API answers while the captcha is not solved yet.
local PENDING = "CAPCHA_NOT_READY"

-- How long to wait for an answer: polls every five seconds, three minutes in total.
local POLLS = 36

-- Reads an answer: its `request` value, or the error mapped to a failure.
local function read(answer)
	local decoded = answer:json()
	if type(decoded) ~= "table" or decoded.request == nil then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of the API")
	end
	local value = tostring(decoded.request)
	if decoded.status == nil or tonumber(decoded.status) == 1 or value == PENDING then
		return value
	end
	local reason = NAME .. ": " .. value
	if value == "ERROR_API_KEY_NOT_FOUND" or value == "ERROR_ACCESS_DENIED" or text.matches(value, [[WRONG_USER_KEY|KEY_DOES_NOT_EXIST]]) then
		fail.invalid_credentials()
	elseif value == "ERROR_DAILY_SOLVES_LIMIT_REACHED" or value == "ERROR_NO_AVAILABLE_THREADS" or text.matches(value, [[BALANCE]]) then
		fail.account_unavailable(reason, 5)
	end
	fail.unavailable(reason, 1)
end

local function result(query)
	return read(http.get(API .. "/res.php?json=1&key=" .. url.encode(session.get("key")) .. "&" .. query))
end

function login(credentials)
	session.set("key", credentials.password)
	local balance = tonumber(result("action=getbalance")) or 0
	if balance <= 0 then
		fail.account_unavailable(NAME .. ": no balance left", 60)
	end
	return { kind = "premium" }
end

function solve(challenge)
	local upload = UPLOADS[challenge.kind]
	if not upload then
		fail.captcha_required()
	end
	local fields = upload(challenge)
	fields.key = session.get("key")
	fields.json = "1"
	fields.pageurl = challenge.page_url
	local id = read(http.request({ url = API .. "/in.php", method = "POST", form = fields }))
	for _ = 1, POLLS do
		local answer = result("action=get&id=" .. url.encode(id))
		if answer ~= PENDING then
			return answer
		end
		wait(5)
	end
	fail.unavailable(NAME .. ": no answer within three minutes", 1)
end
