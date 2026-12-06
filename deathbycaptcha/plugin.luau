-- DeathByCaptcha
--
-- Accounts: POST /user with user name and password, or with the authentication token
--           (typed as the password) -> balance in US cents.
-- Solve:    POST /captcha with the captcha's type and parameters, then GET /captcha/<id>
--           until it has a text.

local API = "https://api.dbcapi.me/api"
local NAME = "DeathByCaptcha"

-- The type number and the parameter field for each captcha kind Nimbus names.
local UPLOADS = {
	recaptcha_v2 = function(challenge)
		return "4", "token_params", { googlekey = challenge.site_key, pageurl = challenge.page_url }
	end,
	turnstile = function(challenge)
		return "12", "turnstile_params", { sitekey = challenge.site_key, pageurl = challenge.page_url }
	end,
}

-- How long to wait for an answer: polls every five seconds, three minutes in total.
local POLLS = 36

-- The login fields of the account: its token, or its user name and password.
local function credentials_of(fields)
	if session.get("mode") == "token" then
		fields.authtoken = session.get("secret")
	else
		fields.username = session.get("user")
		fields.password = session.get("secret")
	end
	return fields
end

-- A call of the API; the decoded answer, or its error as a failure.
local function call(request)
	request.headers = { Accept = "application/json" }
	local answer = http.request(request)
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status == 403 then
			fail.invalid_credentials()
		end
		fail.unexpected_status(answer.status)
	end
	if decoded.is_banned == true then
		fail.suspended()
	end
	if (tonumber(decoded.status) or 0) ~= 0 and decoded.error ~= nil then
		local reason = NAME .. ": " .. tostring(decoded.error)
		if answer.status == 403 then
			fail.invalid_credentials()
		elseif answer.status == 503 then
			fail.account_unavailable(reason, 1)
		end
		fail.unavailable(reason, 1)
	end
	return decoded
end

local function account()
	return call({ url = API .. "/user", method = "POST", form = credentials_of({}) })
end

function login(credentials)
	session.set("user", credentials.username or "")
	session.set("secret", credentials.password)
	-- A token is a long run of letters and digits; a password of that shape is tried as one first.
	local user
	if text.matches(credentials.password, [[^[A-Za-z0-9]{100,}$]]) then
		session.set("mode", "token")
		if (credentials.username or "") == "" then
			user = account()
		else
			local ok, found = pcall(account)
			user = ok and found or nil
		end
	end
	if not user then
		session.set("mode", "password")
		user = account()
	end
	if (tonumber(user.balance) or 0) <= 0 then
		fail.account_unavailable(NAME .. ": no balance left", 60)
	end
	return { kind = "premium" }
end

function solve(challenge)
	local upload = UPLOADS[challenge.kind]
	if not upload then
		fail.captcha_required()
	end
	local kind, field, parameters = upload(challenge)
	local fields = credentials_of({ type = kind })
	fields[field] = json.encode(parameters)
	local created = call({ url = API .. "/captcha", method = "POST", form = fields })
	local id = tonumber(created.captcha) or 0
	if id <= 0 then
		fail.unavailable(NAME .. ": the captcha was not accepted", 1)
	end
	-- The answer to the upload is the captcha's first state; a new one is asked for every five seconds.
	local state = created
	for _ = 1, POLLS do
		if state.is_correct == false or state.is_correct == 0 or state.is_correct == "0" then
			fail.unavailable(NAME .. ": the captcha could not be solved", 1)
		end
		if type(state.text) == "string" and state.text ~= "" and state.text ~= "?" then
			return state.text
		end
		wait(5)
		state = call({ url = API .. "/captcha/" .. string.format("%d", id) })
	end
	fail.unavailable(NAME .. ": no answer within three minutes", 1)
end
