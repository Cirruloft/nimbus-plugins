-- Anti-Captcha
--
-- Accounts: getBalance with the API key; an account without balance is paused.
-- Solve:    createTask, then getTaskResult until the answer is ready.

local API = "https://api.anti-captcha.com"
local NAME = "Anti-Captcha"

-- The task type for each captcha kind Nimbus names.
local TASKS = {
	recaptcha_v2 = "RecaptchaV2TaskProxyless",
	turnstile = "TurnstileTaskProxyless",
}

-- How long to wait for an answer: polls every five seconds, three minutes in total.
local POLLS = 36

-- An API call with the account's key; the decoded answer, or the error mapped to a failure.
local function call(method, body)
	body.clientKey = session.get("key")
	local answer = http.request({ url = API .. "/" .. method, method = "POST", json = body })
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		fail.unexpected_status(answer.status)
	end
	if (tonumber(decoded.errorId) or 0) ~= 0 then
		local code = tostring(decoded.errorCode or "")
		local reason = NAME .. ": " .. tostring(decoded.errorDescription or code)
		if text.matches(code, [[KEY|IP_NOT_ALLOWED|IP_BANNED]]) then
			fail.invalid_credentials()
		elseif text.matches(code, [[BALANCE]]) then
			fail.account_unavailable(reason, 60)
		end
		fail.unavailable(reason, 1)
	end
	return decoded
end

function login(credentials)
	session.set("key", credentials.password)
	local balance = tonumber(call("getBalance", {}).balance) or 0
	if balance <= 0 then
		fail.account_unavailable(NAME .. ": no balance left", 60)
	end
	return { kind = "premium" }
end

function solve(challenge)
	local kind = TASKS[challenge.kind]
	if not kind then
		fail.captcha_required()
	end
	local created = call("createTask", {
		task = { type = kind, websiteURL = challenge.page_url, websiteKey = challenge.site_key },
	})
	if created.taskId == nil then
		fail.outdated("taskId in createTask")
	end
	for _ = 1, POLLS do
		local result = call("getTaskResult", { taskId = created.taskId })
		if result.status == "ready" then
			local solution = type(result.solution) == "table" and result.solution or {}
			local answer = solution.gRecaptchaResponse or solution.token
			if type(answer) ~= "string" then
				fail.outdated("solution in getTaskResult")
			end
			return answer
		end
		wait(5)
	end
	fail.unavailable(NAME .. ": no answer within three minutes", 1)
end
