-- icerbox.com
--
-- Check:    API files?ids=<id> -> name, size, MD5.
-- Download: API dl/ticket with the token of a logged-in user answers with the address.
-- Accounts: API auth/login (a reCAPTCHA when the site answers 429) -> token -> user/account.

local SITE = "https://icerbox.com"
local API = SITE .. "/api/v1"
-- The reCAPTCHA of the login page.
local SITE_KEY = "6LcKRRITAAAAAExk3Pb2MfEBMP7HGTk8HG4cRBXv"

-- The decoded answer of an API request; errors are mapped. `account` says whose request it is.
local function decoded(answer, account)
	local data = answer:json()
	if type(data) ~= "table" then
		fail.unavailable("IcerBox: the API did not answer", 1)
	end
	if data.err ~= nil then
		fail.invalid_credentials()
	end
	local status = tonumber(data.status_code) or answer.status
	if status == 200 then
		return data
	end
	if status == 401 then
		fail.invalid_credentials()
	end
	if status == 404 then
		fail.offline()
	end
	if status == 422 or status == 429 then
		fail.captcha_required()
	end
	if account then
		fail.invalid_credentials()
	end
	fail.unavailable("IcerBox: " .. tostring(data.message or status), 5)
end

local function described(link)
	local answer = http.request({ url = API .. "/files?ids=" .. link.id, headers = { Accept = "application/json" } })
	local files = decoded(answer).data
	for _, file in ipairs(type(files) == "table" and files or {}) do
		if tostring(file.id) == link.id then
			if string.lower(tostring(file.status)) ~= "active" then
				fail.offline()
			end
			return file
		end
	end
	fail.offline()
end

function check(link)
	local file = described(link)
	local md5 = type(file.md5) == "string" and text.matches(file.md5, [[^[0-9a-fA-F]{32}$]]) and file.md5
	return { name = file.name, size = tonumber(file.size), checksum = md5 and "md5:" .. string.lower(md5) or nil }
end

function resolve(link, ctx)
	local file = described(link)
	local token = session.get("token")
	if ctx.mode ~= "account" or not token then
		fail.premium_required()
	end
	local ticket = decoded(http.request({
		url = API .. "/dl/ticket",
		method = "POST",
		form = { file = link.id },
		headers = { Accept = "application/json", Authorization = "Bearer " .. token },
	}))
	if type(ticket.url) ~= "string" or ticket.url == "" then
		fail.outdated("address of the file")
	end
	return { url = ticket.url, file_name = file.name }
end

function login(credentials)
	local fields = { email = credentials.username, password = credentials.password }
	local headers = { Accept = "application/json" }
	local answer = http.request({ url = API .. "/auth/login", method = "POST", form = fields, headers = headers })
	if answer.status == 429 then
		fields["g-recaptcha-response"] = captcha.recaptcha_v2(SITE_KEY, SITE .. "/login")
		answer = http.request({ url = API .. "/auth/login", method = "POST", form = fields, headers = headers })
	end
	local token = decoded(answer, true).token
	if type(token) ~= "string" or token == "" then
		fail.invalid_credentials()
	end
	session.set("token", token)
	headers.Authorization = "Bearer " .. token
	local data = decoded(http.request({ url = API .. "/user/account", headers = headers }), true).data
	if type(data) ~= "table" or data.has_premium ~= true then
		return { kind = "free" }
	end
	local info = { kind = "premium" }
	local premium = type(data.premium) == "table" and data.premium.date
	info.valid_until = type(premium) == "string" and text.date(premium) or nil
	local plan = type(data.package) == "table" and data.package or {}
	local total, daily = tonumber(plan.bandwidth), tonumber(plan.volume)
	if total and daily then
		local max = math.min(total - (tonumber(data.downloaded) or 0), daily)
		info.traffic_max = math.max(max, 0)
		info.traffic_left = math.max(max - (tonumber(data.downloaded_today) or 0), 0)
	end
	return info
end
