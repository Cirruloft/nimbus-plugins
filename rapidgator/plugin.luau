-- rapidgator.net
--
-- Accounts: API user/login with e-mail and password -> session token, premium end, traffic.
-- Check:    API file/info with the token; without an account only the name in the link.
-- Premium:  API file/download with the token -> file URL.

local API = "https://rapidgator.net/api/v2"

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[0-9a-f]+$]]) then
		fail.outdated(what)
	end
	return value
end

-- An API call; the decoded `response`, or the error mapped to a failure.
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
	if decoded.status ~= 200 or type(decoded.response) ~= "table" then
		local details = tostring(decoded.details or decoded.status)
		if text.matches(details, [[(?i)file not found|deleted|removed]]) then
			fail.offline()
		end
		if text.matches(details, [[(?i)login or password is wrong|wrong password|invalid login]]) then
			fail.invalid_credentials()
		end
		if text.matches(details, [[(?i)session doesn.t exist|token|unauthori[sz]ed]]) then
			fail.account_unavailable("Rapidgator: the login expired", 1)
		end
		if text.matches(details, [[(?i)traffic|limit]]) then
			fail.account_unavailable("Rapidgator: " .. details, 60)
		end
		fail.unavailable("Rapidgator: " .. details, 30)
	end
	return decoded.response
end

-- The file name in a link such as /file/<id>/<name>.html.
local function name_in_link(link)
	local name = text.capture(link.url, [[/file/[0-9a-f]+/([^/?#]+?)(?:\.html)?(?:$|[/?#])]])
	return name and url.decode(name)
end

function check(link)
	local key = session.get("token")
	if not key then
		return { name = name_in_link(link) }
	end
	local file = api("file/info", { file_id = token(link.id, "file id"), token = key }).file
	if type(file) ~= "table" then
		fail.outdated("file in file/info")
	end
	return { name = file.name, size = tonumber(file.size) }
end

function resolve(link, ctx)
	local key = session.get("token")
	if ctx.mode ~= "account" or not key then
		fail.premium_required()
	end
	local result = api("file/download", { file_id = token(link.id, "file id"), token = key })
	if type(result.download_url) ~= "string" then
		fail.outdated("download_url in file/download")
	end
	return { url = result.download_url }
end

function login(credentials)
	local result = api("user/login", { login = credentials.username, password = credentials.password })
	if type(result.token) ~= "string" then
		fail.outdated("token in user/login")
	end
	session.set("token", result.token)
	local user = type(result.user) == "table" and result.user or {}
	if not user.is_premium then
		return { kind = "free" }
	end
	local traffic = type(user.traffic) == "table" and user.traffic or {}
	return {
		kind = "premium",
		valid_until = tonumber(user.premium_end_time),
		traffic_left = tonumber(traffic.left),
		traffic_max = tonumber(traffic.total),
	}
end
