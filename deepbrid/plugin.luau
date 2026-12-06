-- Deepbrid
--
-- Accounts:   GET /user with the API key -> account type, end date and connections.
-- Hosts:      GET /hosts -> groups of "domain,domain" with "up" or "down (...)".
-- Unrestrict: POST /generate/link -> the link.

local API = "https://www.deepbrid.com/api/v1"

-- Error numbers of the API and what they mean here.
local function failure(code, message, in_login)
	local reason = "Deepbrid: " .. message
	if code == 8 then
		-- "You have already downloaded, wait 12:30 minutes"
		local minutes = tonumber(text.capture(message, [[wait\D*(\d{1,3}):\d{1,2}]]))
		fail.account_unavailable(reason, (minutes or 4) + 1)
	elseif code == 15 then
		fail.account_unavailable("Deepbrid: proxies, VPNs and servers are not allowed for this account", 15)
	elseif code == 3 or code == 9 or code == 10 then
		-- The hoster is not supported, down or over its limit.
		fail.unavailable(reason, 5)
	elseif in_login then
		fail.invalid_credentials()
	end
	fail.unavailable(reason, 5)
end

-- An API call with the account's key; the decoded answer, or the error as a failure.
local function api(method, path, form, in_login)
	local answer = http.request({
		url = API .. path,
		method = method,
		headers = { Authorization = "Bearer " .. (session.get("key") or "") },
		form = form,
		redirects = false,
	})
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		-- Without a valid key the site sends its login page.
		if answer.status == 401 or answer.status == 403 or (answer.status >= 300 and answer.status < 400) then
			fail.invalid_credentials()
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. path)
	end
	local code = tonumber(decoded.error)
	if code and code ~= 0 then
		failure(code, tostring(decoded.message or ("error " .. code)), in_login)
	end
	return decoded
end

function login(credentials)
	session.set("key", credentials.password)
	local user = api("GET", "/user", nil, true)
	local connections = tonumber(user.maxConnections)
	session.set("connections", connections and tostring(math.floor(connections)) or "")
	if string.lower(tostring(user.type)) ~= "premium" then
		return { kind = "free" }
	end
	-- The account works until the end of its last day ("2027-01-31").
	local ends = text.date(tostring(user.expiration or ""))
	return { kind = "premium", valid_until = ends and (ends + 24 * 60 * 60) or nil }
end

function hosts()
	local groups = api("GET", "/hosts")
	local list = {}
	for _, group in pairs(groups) do
		if type(group) == "table" then
			for domains, state in pairs(group) do
				if type(domains) == "string" and type(state) == "string" and string.lower(state) == "up" then
					for domain in string.gmatch(string.lower(domains), "[^,%s]+") do
						table.insert(list, domain)
					end
				end
			end
		end
	end
	table.sort(list)
	return list
end

function unrestrict(link)
	local file = api("POST", "/generate/link", { link = link.url })
	if type(file.link) ~= "string" or file.link == "" then
		fail.outdated("link in /generate/link")
	end
	local connections = tonumber(session.get("connections")) or 0
	return {
		url = file.link,
		file_name = type(file.filename) == "string" and file.filename ~= "" and file.filename or nil,
		max_connections = connections > 0 and math.min(connections, 16) or nil,
	}
end
