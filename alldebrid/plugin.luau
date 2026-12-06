-- AllDebrid
--
-- Accounts:   GET /user with the API key -> premium end, or the traffic left of a trial.
-- Hosts:      GET /user/hosts -> the domains of every hoster the account may use.
-- Unrestrict: POST /link/unlock -> the link, or the number of a "delayed" link that
--             POST /link/delayed reports ready; stream sites list qualities instead, and
--             POST /link/streaming hands out the best one.

local API = "https://api.alldebrid.com/v4.1"

-- How long a delayed link may take, and how often to ask.
local DELAYED_SECONDS, DELAYED_STEP = 300, 5

-- Error codes of the API (https://docs.alldebrid.com/, "Errors") and what they mean here.
local function failure(code, message)
	local reason = "AllDebrid: " .. message
	if code == "AUTH_MISSING_APIKEY" or code == "AUTH_BAD_APIKEY" or code == "ACCOUNT_INVALID" then
		fail.invalid_credentials()
	elseif code == "AUTH_USER_BANNED" then
		fail.suspended()
	elseif code == "LINK_DOWN" then
		fail.offline()
	elseif code == "MUST_BE_PREMIUM" then
		fail.premium_required()
	elseif
		code == "AUTH_BLOCKED"
		or code == "MAINTENANCE"
		or code == "NO_SERVER"
		or code == "FREE_TRIAL_LIMIT_REACHED"
		or code == "INSUFFICIENT_BALANCE"
	then
		fail.account_unavailable(reason, 5)
	elseif code == "LINK_PASS_PROTECTED" then
		fail.unavailable(reason .. " (links with a password are not supported)", 60)
	end
	-- The hoster or the file cannot be loaded right now (LINK_HOST_UNAVAILABLE, LINK_ERROR...).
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
		if answer.status == 401 then
			fail.invalid_credentials()
		elseif answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("answer of " .. path)
	end
	if decoded.status ~= "success" then
		local problem = type(decoded.error) == "table" and decoded.error or {}
		failure(tostring(problem.code or ""), tostring(problem.message or "error"))
	end
	if type(decoded.data) ~= "table" then
		fail.outdated("data of " .. path)
	end
	return decoded.data
end

function login(credentials)
	session.set("key", credentials.password)
	local user = api("GET", "/user").user
	if type(user) ~= "table" then
		fail.outdated("user in /user")
	end
	local ends = tonumber(user.premiumUntil)
	if user.isTrial == true then
		-- A trial downloads until its quota (megabytes) is used up.
		local left = tonumber(user.remainingTrialQuota)
		session.set("premium", "1")
		return {
			kind = "premium",
			valid_until = ends and ends > 0 and ends or nil,
			traffic_left = left and math.floor(left * 1000 * 1000) or nil,
		}
	elseif user.isPremium ~= true then
		session.set("premium", "0")
		return { kind = "free" }
	end
	session.set("premium", "1")
	return { kind = "premium", valid_until = ends and ends > 0 and ends or nil }
end

function hosts()
	local services = api("GET", "/user/hosts").hosts
	local free_only = session.get("premium") == "0"
	local list = {}
	if type(services) ~= "table" then
		return list
	end
	for _, service in pairs(services) do
		if type(service) == "table" and type(service.domains) == "table" then
			if not free_only or service.type == "free" then
				for _, domain in ipairs(service.domains) do
					if type(domain) == "string" then
						table.insert(list, domain)
					end
				end
			end
		end
	end
	table.sort(list)
	return list
end

-- Waits until AllDebrid has loaded a delayed link and returns it.
local function delayed(id)
	for _ = 1, DELAYED_SECONDS / DELAYED_STEP do
		local state = api("POST", "/link/delayed", { id = tostring(id) })
		local status = tonumber(state.status)
		if status == 2 and type(state.link) == "string" and state.link ~= "" then
			return state.link
		elseif status ~= 1 then
			fail.unavailable("AllDebrid could not load the file from the hoster", 5)
		end
		wait(DELAYED_STEP)
	end
	fail.unavailable("AllDebrid is still loading the file from the hoster", 5)
end

function unrestrict(link)
	local file = api("POST", "/link/unlock", { link = link.url })
	local target = type(file.link) == "string" and file.link ~= "" and file.link or nil
	if not target and file.delayed ~= nil then
		target = delayed(file.delayed)
	end
	if not target and type(file.streams) == "table" then
		-- A stream site: ask for the quality with the highest rank.
		local best
		for _, stream in ipairs(file.streams) do
			if type(stream) == "table" and stream.id ~= nil then
				if not best or (tonumber(stream.qualityRank) or 0) > (tonumber(best.qualityRank) or 0) then
					best = stream
				end
			end
		end
		if best and file.id ~= nil then
			local chosen = api("POST", "/link/streaming", { id = tostring(file.id), stream = tostring(best.id) })
			target = type(chosen.link) == "string" and chosen.link ~= "" and chosen.link or nil
			if not target and chosen.delayed ~= nil then
				target = delayed(chosen.delayed)
			end
		end
	end
	if not target then
		fail.outdated("link in /link/unlock")
	end
	local chunks = tonumber(file.max_chunks) or 0
	return {
		url = target,
		file_name = type(file.filename) == "string" and file.filename ~= "" and file.filename or nil,
		max_connections = chunks > 0 and math.min(math.floor(chunks), 16) or nil,
	}
end
