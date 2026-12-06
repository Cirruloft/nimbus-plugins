-- ImageTyperz
--
-- Accounts: POST /Forms/RequestBalanceToken.ashx with the access token -> the balance as text.
-- Solve:    POST the captcha to its upload page -> the captcha's number, then
--           GET /captchaapi/GetCaptchaResponseJson.ashx until its status is "Solved".
--
-- The API answers errors as text: "ERROR: <WORD>".

local API = "https://captchatypers.com"
local NAME = "ImageTyperz"

-- The upload page and its fields for each captcha kind Nimbus names.
local UPLOADS = {
	recaptcha_v2 = function(challenge)
		return "/captchaapi/UploadRecaptchaToken.ashx", { googlekey = challenge.site_key, recaptchatype = "1" }
	end,
	hcaptcha = function(challenge)
		return "/captchaapi/UploadHCaptchaUser.ashx", { sitekey = challenge.site_key, captchatype = "11" }
	end,
	turnstile = function(challenge)
		return "/captchaapi/Uploadturnstile.ashx", { sitekey = challenge.site_key }
	end,
}

-- How long to wait for an answer: polls every five seconds, three minutes in total.
local POLLS = 36

-- The text of an answer without the space around it. An error becomes a failure, except
-- the one that says the captcha is not solved yet (returned as `nil`).
local function read(answer)
	local body = string.match(answer.body or "", "^%s*(.-)%s*$")
	local code = string.match(body, "^ERROR:%s*(.-)%s*$")
	if not code then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		return body
	end
	code = string.upper(code)
	if code == "NOT_DECODED" then
		return nil
	end
	local reason = NAME .. ": " .. code
	if text.matches(code, [[^(AUTHENTICATION_FAILED|INVALID_USERNAME|INVALID_PASSWORD|INVALID_TOKEN)$]]) then
		fail.invalid_credentials()
	elseif text.matches(code, [[BALANCE|CREDIT]]) then
		fail.account_unavailable(reason, 60)
	end
	fail.unavailable(reason, 1)
end

function login(credentials)
	session.set("token", credentials.password)
	local balance = read(http.request({
		url = API .. "/Forms/RequestBalanceToken.ashx",
		method = "POST",
		form = { action = "REQUESTBALANCE", token = credentials.password },
	}))
	local amount = tonumber(text.capture(balance or "", [[(-?\d+(?:\.\d+)?)]]))
	if amount == nil then
		fail.outdated("balance of the account")
	elseif amount <= 0 then
		fail.account_unavailable(NAME .. ": no balance left", 60)
	end
	return { kind = "premium" }
end

-- The first object of an answer that is a JSON object or a list of them.
local function object(body)
	local decoded = json.decode(body)
	if type(decoded) == "table" and type(decoded[1]) == "table" then
		return decoded[1]
	end
	return type(decoded) == "table" and decoded or nil
end

function solve(challenge)
	local upload = UPLOADS[challenge.kind]
	if not upload then
		fail.captcha_required()
	end
	local path, fields = upload(challenge)
	fields.action = "UPLOADCAPTCHA"
	fields.token = session.get("token")
	fields.pageurl = challenge.page_url
	local created = read(http.request({ url = API .. path, method = "POST", form = fields })) or ""
	local id = created
	if string.sub(created, 1, 1) == "[" or string.sub(created, 1, 1) == "{" then
		local first = object(created)
		id = first and first.CaptchaId ~= nil and tostring(first.CaptchaId) or ""
	end
	if not text.matches(id, [[^\d+$]]) then
		fail.outdated("captcha number of the upload")
	end
	local poll = API
		.. "/captchaapi/GetCaptchaResponseJson.ashx?action=GETTEXT&captchaid="
		.. id
		.. "&token="
		.. url.encode(session.get("token"))
	for _ = 1, POLLS do
		local state = object(read(http.get(poll)) or "")
		if state and string.lower(tostring(state.Status)) == "solved" and type(state.Response) == "string" then
			return state.Response
		end
		wait(5)
	end
	fail.unavailable(NAME .. ": no answer within three minutes", 1)
end
