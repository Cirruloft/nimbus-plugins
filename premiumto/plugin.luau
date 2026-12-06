-- Premium.to
--
-- Accounts:   GET /traffic.php with user ID and API key in the `API` header -> traffic left.
-- Hosts:      GET /hosts.php -> the domains of every supported hoster.
-- Unrestrict: /getfile.php?link=... is the file itself. Its first byte is requested once, so
--             an error answer shows up here and not in the middle of the download.
--
-- Hosters that Premium.to only loads into its storage first are not offered.

local API = "https://api.premium.to/api"

-- Error numbers of the API and what they mean here.
local function failure(code, message, in_login)
	local reason = "Premium.to: " .. message
	if code == 401 or (code == 400 and in_login) then
		fail.invalid_credentials()
	elseif code == 403 then
		fail.account_unavailable("Premium.to: not enough traffic left", 5)
	elseif code == 404 and not in_login then
		fail.offline()
	elseif code == 400 or in_login then
		fail.account_unavailable(reason, 5)
	end
	fail.unavailable(reason, 3)
end

-- The error a JSON answer reports, mapped to a failure; else the decoded answer.
local function checked(answer, in_login)
	local decoded = answer:json()
	if type(decoded) == "table" then
		local code = tonumber(decoded.code)
		if code and code ~= 0 and code ~= 200 then
			failure(code, tostring(decoded.message or ("error " .. code)), in_login)
		end
		return decoded
	end
	return nil
end

local function api(path, in_login)
	local answer = http.request({ url = API .. path, headers = { API = session.get("auth") or "" } })
	local decoded = checked(answer, in_login)
	if not decoded then
		if answer.status == 401 or answer.status == 403 then
			fail.invalid_credentials()
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. path)
	end
	return decoded
end

function login(credentials)
	-- The header is the user ID directly followed by the API key.
	session.set("auth", credentials.username .. credentials.password)
	local account = api("/traffic.php", true)
	local traffic = (tonumber(account.traffic) or 0) + (tonumber(account.specialtraffic) or 0)
	return { kind = "premium", traffic_left = math.max(0, traffic) }
end

function hosts()
	local domains = api("/hosts.php").hosts
	local list = {}
	if type(domains) == "table" then
		for _, domain in ipairs(domains) do
			if type(domain) == "string" and domain ~= "usenet" then
				table.insert(list, string.lower(domain))
			end
		end
	end
	return list
end

function unrestrict(link)
	local auth = session.get("auth") or ""
	local target = API .. "/getfile.php?link=" .. url.encode(link.url)
	local first = http.request({ url = target, headers = { API = auth, Range = "bytes=0-0" } })
	local kind = string.lower(first:header("content-type") or "")
	-- An error is a JSON document, whatever the answer calls it; a file sends one byte.
	if string.find(kind, "json", 1, true) or checked(first, false) then
		checked(first, false)
		fail.unavailable("Premium.to did not send the file", 3)
	elseif string.find(first.body, "no available premium acc", 1, true) then
		fail.unavailable("Premium.to has no account for this hoster right now", 30)
	elseif first.status == 404 or first.status == 420 or first.status >= 500 then
		fail.unavailable("Premium.to answered with HTTP " .. first.status, 3)
	elseif first.status >= 400 then
		fail.unexpected_status(first.status)
	end
	return { url = target, headers = { API = auth }, file_name = first:file_name() }
end
