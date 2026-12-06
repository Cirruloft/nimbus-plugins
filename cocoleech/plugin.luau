-- Cocoleech
--
-- Accounts:   GET /info?key=... -> account type, end date and traffic left.
-- Hosts:      GET /hosts-status -> every hoster with "online" or not.
-- Unrestrict: GET ?key=...&link=... -> the link and its connections.

local API = "https://members.cocoleech.com/auth/api"

-- The API reports errors as English sentences in `message`.
local function failure(message, in_login)
	local reason = "Cocoleech: " .. message
	local lower = string.lower(message)
	if string.find(lower, "incorrect api key", 1, true) or string.find(lower, "incorrect log-in", 1, true) then
		fail.invalid_credentials()
	elseif string.find(lower, "link is dead", 1, true) then
		fail.offline()
	elseif string.find(lower, "membership expired", 1, true) then
		fail.expired()
	elseif string.find(lower, "ip is blocked", 1, true) or in_login then
		fail.account_unavailable(reason, 5)
	end
	fail.unavailable(reason, 5)
end

-- An API call; the decoded answer, or its error as a failure.
local function api(path, in_login)
	local answer = http.get(API .. path)
	-- Some answers carry text in front of the JSON document.
	local decoded = json.decode(string.match(answer.body, "{.*") or "")
	if type(decoded) ~= "table" then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of the API")
	end
	if type(decoded.message) == "string" and decoded.message ~= "" then
		failure(decoded.message, in_login)
	end
	return decoded
end

function login(credentials)
	session.set("key", credentials.password)
	local account = api("/info?key=" .. url.encode(credentials.password), true)
	local ends = text.date(tostring(account.expire_date or ""))
	local premium = string.lower(tostring(account.type)) == "premium" or (ends ~= nil and ends > os.time())
	if not premium then
		return { kind = "free", traffic_left = 0 }
	end
	-- "unlimited" or the bytes left.
	return { kind = "premium", valid_until = ends, traffic_left = tonumber(account.traffic_left) }
end

function hosts()
	local services = api("/hosts-status").result
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for _, service in ipairs(services) do
		if type(service) == "table" and type(service.host) == "string" then
			if string.lower(tostring(service.status)) == "online" then
				table.insert(list, string.lower(service.host))
			end
		end
	end
	return list
end

function unrestrict(link)
	local key = url.encode(session.get("key") or "")
	local file = api("?key=" .. key .. "&link=" .. url.encode(link.url))
	if type(file.download) ~= "string" or file.download == "" then
		fail.outdated("download in the API answer")
	end
	local chunks = tonumber(file.chunks) or 0
	return {
		url = file.download,
		file_name = type(file.filename) == "string" and file.filename ~= "" and file.filename or nil,
		max_connections = chunks > 0 and math.min(math.floor(chunks), 16) or nil,
	}
end
