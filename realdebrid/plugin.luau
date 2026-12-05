-- Real-Debrid
--
-- Accounts:  GET /user with the API token -> premium seconds left, fidelity points.
-- Hosts:     GET /hosts/domains -> every domain Real-Debrid downloads from.
-- Unrestrict: POST /unrestrict/link -> the generated download link.

local API = "https://api.real-debrid.com/rest/1.0"

-- Error codes of the API (https://api.real-debrid.com/, "Errors") and what they mean here.
local function failure(code, message)
	local reason = "Real-Debrid: " .. message
	if code == 8 or code == 12 or code == 13 then
		fail.invalid_credentials()
	elseif code == 9 or code == 14 then
		fail.suspended()
	elseif code == 15 then
		fail.unsupported_account()
	elseif code == 20 then
		fail.premium_required()
	elseif code == 23 or code == 36 then
		fail.account_unavailable(reason, 60)
	elseif code == 21 or code == 5 or code == 34 then
		fail.account_unavailable(reason, 5)
	elseif code == 24 or code == 35 or code == 7 then
		fail.offline()
	elseif code == 16 or code == 17 or code == 18 or code == 19 then
		fail.unavailable(reason, 30)
	end
	fail.unavailable(reason, 15)
end

-- An API call with the account's token; the decoded answer, or the error mapped to a failure.
local function api(method, path, form)
	local answer = http.request({
		url = API .. path,
		method = method,
		headers = { Authorization = "Bearer " .. (session.get("token") or "") },
		form = form,
	})
	local decoded = answer:json()
	if answer.status >= 400 or (type(decoded) == "table" and decoded.error_code ~= nil) then
		if type(decoded) == "table" and tonumber(decoded.error_code) then
			failure(tonumber(decoded.error_code), tostring(decoded.error or "error"))
		end
		if answer.status == 401 then
			fail.invalid_credentials()
		elseif answer.status == 403 then
			fail.suspended()
		end
		fail.unexpected_status(answer.status)
	end
	if type(decoded) ~= "table" then
		fail.outdated("answer of " .. path)
	end
	return decoded
end

function login(credentials)
	session.set("token", credentials.password)
	local user = api("GET", "/user")
	if user.type ~= "premium" then
		return { kind = "free" }
	end
	local left = tonumber(user.premium)
	return {
		kind = "premium",
		valid_until = left and (os.time() + math.floor(left)) or nil,
	}
end

function hosts()
	local domains = api("GET", "/hosts/domains")
	local list = {}
	for _, domain in ipairs(domains) do
		if type(domain) == "string" then
			table.insert(list, domain)
		end
	end
	return list
end

function unrestrict(link)
	local file = api("POST", "/unrestrict/link", { link = link.url })
	if type(file.download) ~= "string" then
		fail.outdated("download in /unrestrict/link")
	end
	local chunks = tonumber(file.chunks) or 0
	return {
		url = file.download,
		file_name = type(file.filename) == "string" and file.filename or nil,
		-- How many connections Real-Debrid allows for the file; 0 or less means no limit.
		max_connections = chunks > 0 and math.min(math.floor(chunks), 16) or nil,
	}
end
