-- DebridPlanet
--
-- Accounts:   POST /login.php with the user name and the SHA-256 of the password -> a token,
--             POST /user-info.php -> account type and end date.
-- Hosts:      GET /supportedhosts.php -> every hoster and whether it works.
-- Unrestrict: POST /gen_link.php with a list of links -> one answer per link.

local API = "https://debridplanet.com/v1"

-- What a refused call means. `status` is the HTTP-like number the API puts into its answer.
local function failure(status, message, in_login)
	local reason = "DebridPlanet: " .. message
	if status == 422 then
		fail.invalid_credentials()
	elseif status == 401 or in_login then
		fail.account_unavailable(reason, 5)
	end
	fail.unavailable(reason, 5)
end

-- The decoded answer of a request with the account's token (none for the sign-in itself), or
-- its error as a failure.
local function call(request, in_login, anonymous)
	local token = not anonymous and session.get("token") or nil
	request.url = API .. request.url
	request.headers = token and { Authorization = "Bearer " .. token } or nil
	local answer = http.request(request)
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status == 401 or answer.status == 403 then
			fail.account_unavailable("DebridPlanet: the session ended", 1)
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. request.url)
	end
	-- A list answers per link; a single object says `success: 0` when the call was refused.
	if decoded.success ~= nil and tonumber(decoded.success) ~= 1 and decoded.success ~= true then
		failure(tonumber(decoded.status), tostring(decoded.message or "the request failed"), in_login)
	end
	return decoded
end

function login(credentials)
	local fields = { username = credentials.username, password = text.sha256(credentials.password) }
	local signed_in = call({ url = "/login.php", method = "POST", json = fields }, true, true)
	if type(signed_in.token) ~= "string" or signed_in.token == "" then
		fail.invalid_credentials()
	end
	session.set("token", signed_in.token)
	local user = call({ url = "/user-info.php", method = "POST", body = "" }, true).user
	if type(user) ~= "table" then
		fail.outdated("user in /user-info.php")
	end
	if string.lower(tostring(user.account_type)) == "free" then
		return { kind = "free", traffic_left = 0 }
	end
	-- "2027-01-31T12:00:00"
	local stamp = string.gsub(tostring(user.expire or ""), "T", " ")
	return { kind = "premium", valid_until = text.date(string.sub(stamp, 1, 19)) }
end

function hosts()
	local services = call({ url = "/supportedhosts.php" }).supportedhosts
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for _, service in ipairs(services) do
		if type(service) == "table" and type(service.host) == "string" and service.currently_working ~= false then
			table.insert(list, string.lower(service.host))
		end
	end
	return list
end

function unrestrict(link)
	local answers = call({ url = "/gen_link.php", method = "POST", json = { listurl = { link.url } } })
	local first = answers[1]
	if type(first) ~= "table" then
		fail.unavailable("DebridPlanet sent no answer for the link", 5)
	end
	if first.success ~= nil and tonumber(first.success) ~= 1 and first.success ~= true then
		failure(tonumber(first.status), tostring(first.message or "the link could not be generated"))
	end
	local file = type(first.data) == "table" and first.data or {}
	if type(file.link) ~= "string" or file.link == "" then
		fail.unavailable("DebridPlanet sent no link", 5)
	end
	return {
		url = file.link,
		file_name = type(file.filename) == "string" and file.filename ~= "" and file.filename or nil,
	}
end
