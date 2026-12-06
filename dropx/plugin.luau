-- DropX
--
-- Accounts:   POST /account with the API key -> account type, traffic and time left.
-- Hosts:      POST /hosts -> every hoster and whether it works.
-- Unrestrict: POST /download -> the link.

local API = "https://dropx.to/api/jd"

-- The API numbers its errors in ranges: 1-50 the login, 51-100 the account, 101-200 the link.
local function failure(status, message, retry, in_login)
	local reason = "DropX: " .. message
	local minutes = math.max(1, math.ceil((tonumber(retry) or 300) / 60))
	if status >= 1 and status <= 50 then
		fail.invalid_credentials()
	elseif (status >= 51 and status <= 100) or in_login then
		fail.account_unavailable(reason, minutes)
	elseif status == 101 then
		fail.offline()
	elseif status == 110 then
		fail.unavailable(reason .. " (links with a password are not supported)", 60)
	end
	fail.unavailable(reason, minutes)
end

-- An API call with the account's key; the decoded answer, or its error as a failure.
local function api(path, form, in_login)
	local answer = http.request({
		url = API .. path,
		method = "POST",
		headers = { Authorization = "Bearer " .. (session.get("key") or "") },
		form = form or {},
	})
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status == 401 or answer.status == 403 then
			fail.invalid_credentials()
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. path)
	end
	if decoded.success ~= true then
		failure(tonumber(decoded.status) or 0, tostring(decoded.msg or "the request failed"), decoded.retry_in_seconds, in_login)
	end
	return decoded
end

function login(credentials)
	session.set("key", credentials.password)
	local account = api("/account", nil, true).account
	if type(account) ~= "table" then
		fail.outdated("account in /account")
	end
	if account.type == nil or string.lower(tostring(account.type)) == "free" then
		return { kind = "free", traffic_left = 0 }
	end
	-- `timeleft`: milliseconds until the premium time ends.
	local left = tonumber(account.timeleft)
	local traffic = tonumber(account.trafficleft)
	return {
		kind = "premium",
		valid_until = left and left > 0 and (os.time() + math.floor(left / 1000)) or nil,
		traffic_left = traffic and math.max(0, traffic) or nil,
		traffic_max = traffic and tonumber(account.trafficmax_daily) or nil,
	}
end

function hosts()
	local services = api("/hosts").supportedhosts
	local list, chunks = {}, {}
	if type(services) == "table" then
		for _, service in ipairs(services) do
			if type(service) == "table" and type(service.host) == "string" and service.currently_working ~= false then
				local domain = string.lower(service.host)
				table.insert(list, domain)
				chunks[domain] = tonumber(service.maxChunks)
			end
		end
	end
	-- The connections per file belong to the hoster: `unrestrict` looks them up.
	session.set("chunks", json.encode(chunks))
	return list
end

function unrestrict(link)
	local file = api("/download", { url = link.url }).data
	if type(file) ~= "table" or type(file.link) ~= "string" or file.link == "" then
		fail.unavailable("DropX sent no link", 5)
	end
	local limits = json.decode(session.get("chunks") or "") or {}
	local domain = string.lower(text.capture(link.url, [[^https?://(?:www\.)?([^/:?#]+)]]) or "")
	local chunks = tonumber(limits[domain]) or 0
	return {
		url = file.link,
		file_name = type(file.filename) == "string" and file.filename ~= "" and file.filename or nil,
		max_connections = chunks > 0 and math.min(math.floor(chunks), 16) or nil,
	}
end
