-- Debrid-Link
--
-- Accounts:   GET /account/infos with the API key -> account type and premium seconds left.
-- Hosts:      GET /downloader/hosts -> the hosters that work, with their domains.
-- Unrestrict: POST /downloader/add -> the generated link and its connections.

local API = "https://debrid-link.com/api/v2"

-- Error names of the API (https://debrid-link.com/api_doc/v2/errors) and what they mean here.
local function failure(name)
	local reason = "Debrid-Link: " .. name
	if name == "badToken" or name == "hidedToken" then
		fail.invalid_credentials()
	elseif name == "fileNotFound" then
		fail.offline()
	elseif name == "accountLocked" then
		fail.suspended()
	elseif name == "serverNotAllowed" or name == "floodDetected" or name == "maxLink" or name == "maxData" then
		fail.account_unavailable(reason, name == "floodDetected" and 60 or 5)
	elseif name == "notFreeHost" then
		fail.premium_required()
	elseif name == "badFilePassword" then
		fail.unavailable(reason .. " (links with a password are not supported)", 60)
	end
	-- The hoster or the file cannot be loaded right now (notDebrid, maintenanceHost...).
	fail.unavailable(reason, 5)
end

-- An API call with the account's key; its `value`, or the error mapped to a failure.
local function api(method, path, form)
	local answer = http.request({
		url = API .. path,
		method = method,
		headers = { Authorization = "Bearer " .. (session.get("key") or "") },
		form = form,
	})
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status == 401 then
			fail.invalid_credentials()
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. path)
	end
	if decoded.success ~= true then
		failure(tostring(decoded.error or "error"))
	end
	return decoded.value
end

function login(credentials)
	session.set("key", credentials.password)
	local account = api("GET", "/account/infos")
	if type(account) ~= "table" then
		fail.outdated("value of /account/infos")
	end
	if account.serverDetected == true then
		fail.account_unavailable("Debrid-Link: servers and VPNs are not allowed for this account", 5)
	end
	-- 0: free, 1: premium, 2: lifetime.
	local kind = tonumber(account.accountType)
	session.set("premium", (kind == 1 or kind == 2) and "1" or "0")
	if kind == 2 then
		return { kind = "premium" }
	elseif kind ~= 1 then
		return { kind = "free" }
	end
	local left = tonumber(account.premiumLeft)
	return { kind = "premium", valid_until = left and (os.time() + math.floor(left)) or nil }
end

function hosts()
	local services = api("GET", "/downloader/hosts?keys=status%2CisFree%2Cname%2Cdomains")
	local free_only = session.get("premium") == "0"
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for _, service in ipairs(services) do
		-- status 1: the hoster works.
		local usable = type(service) == "table" and tonumber(service.status) == 1
		if usable and (not free_only or service.isFree == true) and type(service.domains) == "table" then
			for _, domain in ipairs(service.domains) do
				if type(domain) == "string" then
					table.insert(list, domain)
				end
			end
		end
	end
	return list
end

function unrestrict(link)
	local file = api("POST", "/downloader/add", { url = link.url })
	if type(file) ~= "table" or type(file.downloadUrl) ~= "string" or file.downloadUrl == "" then
		fail.outdated("downloadUrl in /downloader/add")
	end
	local chunks = tonumber(file.chunk) or 0
	return {
		url = file.downloadUrl,
		file_name = type(file.name) == "string" and file.name ~= "" and file.name or nil,
		max_connections = chunks > 0 and math.min(math.floor(chunks), 16) or nil,
	}
end
