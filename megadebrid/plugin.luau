-- Mega-Debrid
--
-- Accounts:   GET api.php?action=connectUser -> a token and when the premium time ends.
-- Hosts:      GET api.php?action=getHostersList -> the hosters that are up, with their domains.
-- Unrestrict: POST api.php?action=getLink with the token -> the link.

local API = "https://www.mega-debrid.eu/api.php"

-- An API call; the decoded answer, or its error as a failure. `in_login`: a refused call
-- means the credentials are wrong.
local function api(query, form, in_login)
	local answer = http.request({ url = API .. "?" .. query, method = form and "POST" or "GET", form = form })
	local decoded = answer:json()
	if type(decoded) ~= "table" then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of the API")
	end
	local code = tostring(decoded.response_code or "")
	if string.lower(code) == "ok" then
		return decoded
	end
	local reason = "Mega-Debrid: " .. tostring(decoded.response_text or code)
	if code == "UNALLOWED_IP" then
		fail.account_unavailable(reason, 5)
	elseif in_login then
		fail.invalid_credentials()
	elseif code == "TOKEN_ERROR" then
		fail.account_unavailable(reason, 1)
	end
	fail.unavailable(reason, 5)
end

function login(credentials)
	local query = "action=connectUser&login=" .. url.encode(credentials.username) .. "&password=" .. url.encode(credentials.password)
	local user = api(query, nil, true)
	if type(user.token) ~= "string" or user.token == "" then
		fail.outdated("token of connectUser")
	end
	session.set("token", user.token)
	-- `vip_end`: the time the premium ends, in seconds since 1970.
	local ends = tonumber(user.vip_end)
	if not ends or ends <= os.time() then
		return { kind = "free", traffic_left = 0 }
	end
	return { kind = "premium", valid_until = ends }
end

function hosts()
	local services = api("action=getHostersList").hosters
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for _, service in ipairs(services) do
		if type(service) == "table" and string.lower(tostring(service.status)) == "up" and type(service.domains) == "table" then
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
	local token = url.encode(session.get("token") or "")
	local file = api("action=getLink&token=" .. token, { link = link.url })
	if type(file.debridLink) ~= "string" or file.debridLink == "" then
		fail.outdated("debridLink of getLink")
	end
	return {
		url = file.debridLink,
		file_name = type(file.filename) == "string" and file.filename ~= "" and file.filename or nil,
	}
end
