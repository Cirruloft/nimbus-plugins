-- High-Way
--
-- Accounts:   POST apiV2.php?login with user name and password -> the session's cookies.
--             GET apiV2.php?hoster&user -> premium end, traffic, connections.
-- Hosts:      the same answer lists every hoster with its state.
-- Unrestrict: GET load.php?json=1&link=... -> the link. Files High-Way has to load first
--             carry a `cache` address that reports the progress.

local SITE = "https://high-way.me"
local API = SITE .. "/apiV2.php"

-- How long to wait for High-Way to load a file before asking Nimbus to come back later.
local CACHE_SECONDS = 90

-- Entries of the hoster list that are services of the site itself.
local OWN_SERVICES = { ["beta"] = true, ["TV Recorder"] = true, ["WebDav"] = true }

-- Error numbers of the API and what they mean here. `retry`: the seconds the API asks for.
local function failure(code, message, retry, in_login)
	local reason = "High-Way: " .. message
	local minutes = math.max(1, math.ceil((tonumber(retry) or 180) / 60))
	if code == 1 or message == "UserOrPassInvalid" then
		fail.invalid_credentials()
	elseif code == 9 then
		fail.offline()
	elseif code == 2 or code == 3 or code == 5 or code == 12 or in_login then
		fail.account_unavailable(reason, minutes)
	elseif code == 13 then
		fail.unavailable(reason .. " (links with a password are not supported)", 60)
	end
	fail.unavailable(reason, minutes)
end

-- A request with the account's credentials; the decoded answer, or the error as a failure.
local function call(request, in_login)
	request.headers = { Authorization = "Basic " .. (session.get("basic") or "") }
	local answer = http.request(request)
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status == 401 or answer.status == 403 then
			fail.invalid_credentials()
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of the API")
	end
	local code = tonumber(decoded.code)
	local message = type(decoded.error) == "string" and decoded.error or nil
	if (code and code ~= 0) or (not code and message) then
		failure(code, message or ("error " .. tostring(code)), decoded.retry_in_seconds, in_login)
	end
	return decoded
end

-- The account and the hosters in one answer.
local function overview(in_login)
	return call({ url = API .. "?hoster&user" }, in_login)
end

function login(credentials)
	session.set("basic", text.base64_encode(credentials.username .. ":" .. credentials.password))
	call({ url = API .. "?login", method = "POST", form = { user = credentials.username, pass = credentials.password } }, true)
	local data = overview(true)
	local user = data.user
	if type(user) ~= "table" then
		fail.outdated("user in the account answer")
	end
	local chunks = tonumber(user.max_chunks)
	session.set("connections", chunks and tostring(math.floor(chunks)) or "")
	if data.premium ~= true then
		return {
			kind = "free",
			traffic_left = tonumber(user.remain_free_traffic),
			traffic_max = tonumber(user.free_traffic),
		}
	end
	return {
		kind = "premium",
		valid_until = tonumber(user.premium_bis),
		traffic_left = tonumber(user.premium_traffic),
		traffic_max = tonumber(user.premium_max),
	}
end

function hosts()
	local services = overview().hoster
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for _, service in ipairs(services) do
		if type(service) == "table" and type(service.name) == "string" then
			if tonumber(service.active) == 1 and not OWN_SERVICES[service.name] then
				table.insert(list, service.name)
			end
		end
	end
	return list
end

function unrestrict(link)
	local file = call({ url = SITE .. "/load.php?json=1&link=" .. url.encode(link.url) })
	if type(file.cache) == "string" and file.cache ~= "" then
		-- High-Way loads the file first: "i" and "s" say it is there.
		local waited = 0
		while true do
			local state = call({ url = file.cache })
			local status = string.lower(tostring(state.cacheStatus or ""))
			if status == "i" or status == "s" then
				file = state
				break
			end
			local pause = math.max(5, math.min(tonumber(state.retry_in_seconds) or 30, CACHE_SECONDS - waited))
			if waited >= CACHE_SECONDS then
				local told = type(state.for_jd) == "string" and state.for_jd or "still loading the file from the hoster"
				fail.unavailable("High-Way: " .. told, math.max(1, math.ceil((tonumber(state.retry_in_seconds) or 60) / 60)))
			end
			wait(pause)
			waited = waited + pause
		end
	end
	if type(file.download) ~= "string" or file.download == "" then
		fail.outdated("download in load.php")
	end
	local connections = tonumber(session.get("connections")) or 0
	local sum = type(file.hash) == "string" and string.lower(file.hash) or ""
	return {
		url = file.download,
		max_connections = connections > 0 and math.min(connections, 16) or nil,
		checksum = text.matches(sum, [[^md5:[0-9a-f]{32}$]]) and sum or nil,
	}
end
