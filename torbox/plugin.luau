-- TorBox
--
-- Accounts:   GET /user/me with the API key -> when the plan ends.
-- Hosts:      GET /webdl/hosters -> the hosters that work, with their domains.
-- Unrestrict: TorBox loads a link into the account first ("web download"):
--             GET /webdl/mylist -> the download of this link, if the account has it already,
--             else POST /webdl/createwebdownload -> its number. Once the list says the file
--             is there, GET /webdl/requestdl -> the link.

local API = "https://api.torbox.app/v1/api"

-- How long to wait for TorBox to load a file before asking Nimbus to come back later.
local READY_SECONDS, READY_STEP = 60, 10

-- Error names of the API and what they mean here.
local function failure(name, detail, status)
	local reason = "TorBox: " .. detail
	if name == "BAD_TOKEN" or name == "AUTH_ERROR" or name == "NO_AUTH" then
		fail.invalid_credentials()
	elseif name == "LINK_OFFLINE" then
		fail.offline()
	elseif name == "PLAN_RESTRICTED_FEATURE" or name == "DOWNLOAD_TOO_LARGE" then
		fail.premium_required()
	elseif name == "ACTIVE_LIMIT" or name == "MONTHLY_LIMIT" then
		fail.account_unavailable(reason, 5)
	elseif name == "RATE_LIMIT_EXCEEDED" or status == 429 then
		fail.account_unavailable(reason, string.find(detail, "hour", 1, true) and 60 or 1)
	elseif string.find(detail, "password protected", 1, true) then
		fail.unavailable(reason .. " (links with a password are not supported)", 60)
	end
	-- The hoster or the file cannot be loaded right now (UNSUPPORTED_SITE, COOLDOWN_LIMIT...).
	fail.unavailable(reason, 5)
end

-- An API call with the account's key; its `data`, or the error mapped to a failure.
local function api(method, path, form)
	local answer = http.request({
		url = API .. path,
		method = method,
		headers = { Authorization = "Bearer " .. (session.get("key") or "") },
		form = form,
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
		local detail = type(decoded.detail) == "string" and decoded.detail or "the request failed"
		failure(tostring(decoded.error or ""), detail, answer.status)
	end
	return decoded.data
end

function login(credentials)
	session.set("key", credentials.password)
	local user = api("GET", "/user/me?settings=true")
	if type(user) ~= "table" then
		fail.outdated("data of /user/me")
	end
	-- "2027-01-31T12:00:00Z" (sometimes with fractions of a second and an offset).
	local stamp = tostring(user.premium_expires_at or "")
	local day, time = table.unpack(text.captures(stamp, [[^(\d{4}-\d\d-\d\d)[T ](\d\d:\d\d:\d\d)]]) or {})
	local ends = day and text.date(day .. " " .. time) or nil
	if not ends or ends <= os.time() then
		return { kind = "free", traffic_left = 0 }
	end
	return { kind = "premium", valid_until = ends }
end

function hosts()
	local services = api("GET", "/webdl/hosters")
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for _, service in ipairs(services) do
		if type(service) == "table" and service.status ~= false and service.name ~= "usenet" then
			local domains = type(service.domains) == "table" and service.domains or { service.name }
			for _, domain in ipairs(domains) do
				if type(domain) == "string" and domain ~= "usenet" then
					table.insert(list, domain)
				end
			end
		end
	end
	return list
end

-- The account's web downloads: the API sends a list, one download, or nothing.
local function downloads()
	local data = api("GET", "/webdl/mylist?bypass_cache=true")
	if type(data) ~= "table" then
		return {}
	elseif data.id ~= nil then
		return { data }
	end
	return data
end

-- The web download for `address` or with the number `id`, if the account has it.
local function find(address, id)
	local found
	for _, item in ipairs(downloads()) do
		if type(item) == "table" and item.id ~= nil then
			if (id and tostring(item.id) == id) or (not id and item.original_url == address) then
				found = item
				if item.download_present == true then
					break
				end
			end
		end
	end
	return found
end

function unrestrict(link)
	local item = find(link.url, nil)
	local id = item and tostring(item.id) or nil
	if not id then
		local created = api("POST", "/webdl/createwebdownload", { link = link.url })
		if type(created) ~= "table" or created.webdownload_id == nil then
			fail.unavailable("TorBox did not start the download", 1)
		end
		id = tostring(created.webdownload_id)
		item = find(link.url, id)
	end
	local waited = 0
	while true do
		if item then
			local problem = item.error
			local state = tostring(item.download_state or "")
			if item.download_present == true and (item.cached == true or item.download_finished == true) then
				break
			elseif string.find(string.lower(state), "^failed") or (type(problem) == "string" and problem ~= "") then
				fail.unavailable("TorBox could not load the file: " .. tostring(problem or state), 180)
			end
		end
		if waited >= READY_SECONDS then
			fail.unavailable("TorBox is still loading the file from the hoster", 1)
		end
		wait(READY_STEP)
		waited = waited + READY_STEP
		item = find(link.url, id)
	end
	local key = url.encode(session.get("key") or "")
	local target = api("GET", "/webdl/requestdl?token=" .. key .. "&web_id=" .. url.encode(id) .. "&zip=false")
	if type(target) ~= "string" or target == "" then
		fail.outdated("link in /webdl/requestdl")
	end
	return { url = target, max_connections = 16 }
end
