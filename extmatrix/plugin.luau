-- extmatrix.com
--
-- Check:    API files/check-links.
-- Download: API download/<id> describes the file and the viewer; download/<id>/link answers
--           with the address of the file.
-- Accounts: API auth/login, with a Turnstile check when the site asks for one.

local SITE = "https://www.extmatrix.com"
local API = SITE .. "/v2/api"
-- The Turnstile widget of the login page.
local SITE_KEY = "0x4AAAAAAFJ5UTqieM77S3Qo"

local function post(path, body, headers)
	local answer = http.request({ url = API .. path, method = "POST", json = body, headers = headers })
	local data = answer:json()
	if type(data) ~= "table" then
		fail.unexpected_status(answer.status)
	end
	return data
end

function check(link)
	local items = post("/files/check-links", { urls = SITE .. "/files/" .. link.id }).items
	for _, item in ipairs(type(items) == "table" and items or {}) do
		if item.fileId == link.id then
			if item.status ~= "valid" then
				fail.offline()
			end
			return { name = item.name, size = tonumber(item.size) }
		end
	end
	fail.offline()
end

function resolve(link, ctx)
	local headers = { Origin = SITE, Referer = SITE .. "/files/" .. link.id }
	local answer = http.request({ url = API .. "/download/" .. link.id, headers = headers })
	local data = answer:json()
	data = type(data) == "table" and data or {}
	local file = type(data.file) == "table" and data.file or {}
	if file.premiumOnly == true and ctx.mode ~= "account" then
		fail.premium_required()
	end
	if file.unavailable == true then
		fail.unavailable("ExtMatrix: the file is not available at the moment", 30)
	end
	if answer.status == 401 or (type(data.viewer) == "table" and data.viewer.loggedIn ~= true) then
		fail.account_required()
	end
	local made = http.request({
		url = API .. "/download/" .. link.id .. "/link",
		method = "POST",
		headers = { Origin = SITE, Referer = headers.Referer, ["Content-Type"] = "application/json" },
		body = "{}",
	}):json()
	made = type(made) == "table" and made or {}
	if type(made.url) ~= "string" or made.url == "" then
		local problem = type(made.error) == "table" and made.error or {}
		if problem.code == "file_unavailable" then
			fail.offline()
		end
		fail.unavailable("ExtMatrix: " .. tostring(problem.message or "no address for the file"), 5)
	end
	return { url = made.url, file_name = file.name, referer = headers.Referer }
end

function login(credentials)
	local body = { login = credentials.username, password = credentials.password }
	local answer = post("/auth/login", body)
	if type(answer.error) == "table" and answer.error.code == "captcha_required" then
		body.captchaToken = captcha.turnstile(SITE_KEY, SITE .. "/v2/login")
		answer = post("/auth/login", body)
	end
	if type(answer.error) == "table" then
		if answer.error.code == "captcha_required" then
			fail.captcha_required()
		end
		fail.invalid_credentials()
	end
	local user = type(answer.user) == "table" and answer.user or {}
	if user.isPremium == true then
		return { kind = "premium", valid_until = tonumber(user.premiumEnd) }
	end
	return { kind = "free" }
end
