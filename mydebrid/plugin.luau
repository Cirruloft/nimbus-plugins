-- MyDebrid
--
-- Accounts:   POST /login -> a token, POST /account-status -> account type and end date.
-- Hosts:      POST /get-hosts -> every hoster with its connections per file.
-- Unrestrict: POST /get-download-url -> the link.

local API = "https://api.mydebrid.com/v1"

-- Error names of the API and what they mean here.
local function failure(name, in_login)
	local reason = "MyDebrid: " .. name
	if name == "INVALID_CREDENTIALS" then
		fail.invalid_credentials()
	elseif name == "FILE_NOT_FOUND" then
		fail.offline()
	elseif name == "TOKEN_EXPIRED" or name == "INVALID_TOKEN" then
		fail.account_unavailable(reason, 1)
	elseif in_login then
		fail.account_unavailable(reason, 10)
	end
	-- LIMIT_EXCEEDED, HOST_UNAVAILABLE, INVALID_URL...
	fail.unavailable(reason, 5)
end

-- An API call; the decoded answer, or its error as a failure.
local function api(path, form, in_login)
	local answer = http.request({ url = API .. path, method = "POST", form = form })
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. path)
	end
	if decoded.success ~= true then
		failure(string.upper(tostring(decoded.error or "error")), in_login)
	end
	return decoded
end

function login(credentials)
	local signed_in = api("/login", { username = credentials.username, password = credentials.password }, true)
	if type(signed_in.token) ~= "string" or signed_in.token == "" then
		fail.invalid_credentials()
	end
	session.set("token", signed_in.token)
	local account = api("/account-status", { token = signed_in.token }, true)
	-- "01-31-2027", or "expired".
	local month, day, year = table.unpack(text.captures(tostring(account.expiryDate or ""), [[^(\d\d)-(\d\d)-(\d{4})$]]) or {})
	if string.lower(tostring(account.accountType)) ~= "premium" or not year then
		return { kind = "free", traffic_left = 0 }
	end
	return { kind = "premium", valid_until = text.date(year .. "-" .. month .. "-" .. day) }
end

function hosts()
	local services = api("/get-hosts", { token = session.get("token") or "" }).hosts
	local list, chunks = {}, {}
	if type(services) == "table" then
		for _, service in ipairs(services) do
			if type(service) == "table" and type(service.name) == "string" then
				local domain = string.lower(service.name)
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
	local file = api("/get-download-url", { token = session.get("token") or "", fileUrl = link.url })
	if type(file.downloadUrl) ~= "string" or file.downloadUrl == "" then
		fail.outdated("downloadUrl in /get-download-url")
	end
	local limits = json.decode(session.get("chunks") or "") or {}
	local domain = string.lower(text.capture(link.url, [[^https?://(?:www\.)?([^/:?#]+)]]) or "")
	local chunks = tonumber(limits[domain]) or 0
	return {
		url = file.downloadUrl,
		max_connections = chunks > 0 and math.min(math.floor(chunks), 16) or nil,
	}
end
