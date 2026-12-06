-- LinkSnappy
--
-- Accounts:   GET /api/AUTHENTICATE with user name and password -> the session's cookies,
--             GET /api/USERDETAILS -> when the account ends and the traffic left.
-- Hosts:      GET /api/FILEHOSTS -> every hoster with its state.
-- Unrestrict: GET /api/linkgen?genLinks={"link":...} -> the link. Files LinkSnappy has to
--             load first carry `cacheDL`: GET /api/CACHEDLSTATUS reports the progress.

local API = "https://linksnappy.com/api"

-- How long to wait for LinkSnappy to load a file before asking Nimbus to come back later.
local CACHE_SECONDS, CACHE_STEP = 300, 10

-- The API reports errors as English sentences.
local function failure(message, in_login)
	local reason = "LinkSnappy: " .. message
	local lower = string.lower(message)
	local function says(part)
		return string.find(lower, part, 1, true) ~= nil
	end
	if says("incorrect username or password") then
		fail.invalid_credentials()
	elseif says("file not found") or says("file deleted on") then
		fail.offline()
	elseif says("two-factor verification required") then
		fail.account_unavailable(reason .. " (confirm the sign-in on linksnappy.com first)", 5)
	elseif says("your account has expired") then
		fail.expired()
	elseif says("reached max download limit") or says("exceeded the daily quota") or says("upgrade to elite") then
		fail.account_unavailable(reason, 10)
	elseif says("this file requires password") then
		fail.unavailable(reason .. " (links with a password are not supported)", 60)
	elseif in_login then
		fail.account_unavailable(reason, 10)
	end
	-- "No server available for this filehost", "You have reached max download request"...
	fail.unavailable(reason, 5)
end

-- The error an answer (or one of its links) reports, if any.
local function problem(entry)
	if type(entry.status) == "string" and string.upper(entry.status) == "OK" then
		return nil
	elseif type(entry.error) == "string" and entry.error ~= "" then
		return entry.error
	elseif entry.status ~= nil or (entry.error ~= nil and entry.error ~= false) then
		return "the request failed"
	end
	return nil
end

-- An API call with the session's cookies; the decoded answer, or the error as a failure.
local function api(path, in_login)
	local answer = http.get(API .. path)
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. string.match(path, "^[^?]*"))
	end
	local message = problem(decoded)
	if message then
		failure(message, in_login)
	end
	return decoded
end

function login(credentials)
	api("/AUTHENTICATE?username=" .. url.encode(credentials.username) .. "&password=" .. url.encode(credentials.password), true)
	local user = api("/USERDETAILS", true)["return"]
	if type(user) ~= "table" then
		fail.outdated("return in /USERDETAILS")
	end
	local traffic = tonumber(user.trafficleft)
	local max = tonumber(user.maxtraffic)
	local ends = tostring(user.expire or "")
	if string.lower(ends) == "lifetime" then
		session.set("plan", "premium")
		return { kind = "premium", traffic_left = traffic, traffic_max = traffic and max or nil }
	end
	local stamp = tonumber(ends)
	if not stamp or stamp <= os.time() then
		session.set("plan", "free")
		return { kind = "free" }
	end
	session.set("plan", "premium")
	return {
		kind = "premium",
		valid_until = stamp,
		-- A text ("unlimited") instead of a number means no traffic limit.
		traffic_left = traffic and math.max(0, traffic) or nil,
		traffic_max = traffic and max or nil,
	}
end

function hosts()
	local services = api("/FILEHOSTS")["return"]
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for domain, service in pairs(services) do
		if type(domain) == "string" and type(service) == "table" then
			if tonumber(service.Status) == 1 and tonumber(service.canDownload) == 1 then
				table.insert(list, domain)
			end
		end
	end
	table.sort(list)
	return list
end

function unrestrict(link)
	-- Free accounts get a few links a day from an address of their own.
	local path = session.get("plan") == "free" and "/linkfree" or "/linkgen"
	local request = json.encode({ link = link.url, type = "" })
	local answer = api(path .. "?genLinks=" .. url.encode(request))
	local file = type(answer.links) == "table" and answer.links[1]
	if type(file) ~= "table" then
		fail.outdated("links in " .. path)
	end
	local message = problem(file)
	if message then
		failure(message)
	end
	if type(file.generated) ~= "string" or file.generated == "" then
		fail.outdated("generated in " .. path)
	end
	if file.cacheDL ~= nil and file.hash ~= nil then
		-- LinkSnappy loads the file first and reports the progress in percent.
		local waited = 0
		while true do
			local state = api("/CACHEDLSTATUS?id=" .. url.encode(tostring(file.hash)))["return"]
			if type(state) ~= "table" or (tonumber(state.percent) or 0) >= 100 then
				break
			elseif waited >= CACHE_SECONDS then
				fail.unavailable("LinkSnappy is still loading the file from the hoster", 5)
			end
			wait(CACHE_STEP)
			waited = waited + CACHE_STEP
		end
	end
	return {
		url = (string.gsub(file.generated, "^http://", "https://")),
		file_name = type(file.filename) == "string" and file.filename ~= "" and file.filename or nil,
	}
end
