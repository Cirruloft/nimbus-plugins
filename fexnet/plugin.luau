-- fex.net
--
-- A share is a folder of files and folders. A folder inside it is linked as
-- <share link>?dir=<folder id> (the site's own form <share link>#<folder id> works too) and a
-- file as <share link>?file=<file id>, with the folder it is in before it.
--
-- The site's API lists a folder for the token of a visitor; a protected share trades its
-- password for another token. The address of a file is in the list and wants the token as a
-- cookie.

local SITE = "https://fex.net"
local API = "https://api.fex.net/api"
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function id_text(value)
	if type(value) == "number" then
		return string.format("%.0f", value)
	end
	return is_text(value) and value or nil
end

local function headers_for(token)
	return { Accept = "application/json", Authorization = "Bearer " .. token }
end

local function visitor_token()
	local page = http.request({ url = API .. "/v1/anonymous/upload-token", headers = { Accept = "application/json" } })
	local answer = page:json()
	local token = type(answer) == "table" and answer.token
	if not is_text(token) then
		fail.unavailable("FEX.NET gave no visitor token", 10)
	end
	return token
end

-- One page of the folder a share is opened at.
local function list(share, number)
	local address = API .. "/v2/file/" .. (share.protected and "share/s" or "share") .. "/children/" .. share.id
	if share.dir then
		address ..= "/" .. share.dir
	end
	address ..= "?page=" .. number .. "&sort_by=name&per_page=500&is_desc=1"
	return http.request({ url = address, headers = headers_for(share.token) })
end

-- Opens the share of a link at the link's folder: the share and the first page of the list.
-- Without `may_ask` a protected share gives nil.
local function open(link, may_ask)
	local share = {
		id = string.lower(link.share),
		dir = link.dir or link.sub,
		token = visitor_token(),
		protected = false,
	}
	local page = list(share, 1)
	if page.status == 401 then
		if not may_ask then
			return nil
		end
		local opened = false
		for try = 1, PASSWORD_TRIES do
			local auth = http.request({
				url = API .. "/v2/file/share/" .. share.id .. "/auth",
				method = "POST",
				headers = headers_for(share.token),
				json = { password = ask.password(SITE .. "/s/" .. share.id, { wrong = try > 1 }) },
			})
			if auth.status ~= 400 and auth.status ~= 401 and auth.status ~= 403 then
				local answer = auth:json()
				if type(answer) == "table" and is_text(answer.token) then
					share.token = answer.token
				end
				opened = true
				break
			end
		end
		if not opened then
			fail.password_required()
		end
		share.protected = true
		page = list(share, 1)
	end
	if page.status == 400 or page.status == 404 then
		fail.offline()
	end
	if page.status ~= 200 then
		fail.unexpected_status(page.status)
	end
	return share, page
end

-- Calls `visit` with every entry of the folder until it returns true.
local function each_entry(share, first, visit)
	local page = first
	-- A bound for a list that never ends.
	for number = 1, 1000 do
		local answer = page:json()
		if type(answer) ~= "table" then
			fail.outdated("folder data")
		end
		if type(answer.children) == "table" then
			for _, entry in answer.children do
				if type(entry) == "table" and visit(entry) then
					return
				end
			end
		end
		local pages = type(answer.pagination) == "table" and tonumber(answer.pagination.pages) or 1
		if number >= pages then
			return
		end
		page = list(share, number + 1)
		if page.status ~= 200 then
			fail.unexpected_status(page.status)
		end
	end
end

-- The entry of the file a link names; fails if the folder does not hold it.
local function file_in(link, share, first)
	local found = nil
	each_entry(share, first, function(entry)
		if entry.is_dir ~= true and id_text(entry.id) == link.file then
			found = entry
			return true
		end
		return false
	end)
	return found or fail.offline()
end

function check(link)
	if not link.file then
		return nil
	end
	local share, first = open(link, false)
	if not share then
		-- A protected share tells nothing before its password is typed.
		return {}
	end
	local file = file_in(link, share, first)
	local size = tonumber(file.size)
	return { name = is_text(file.name) and file.name or nil, size = size and size > 0 and size or nil }
end

function resolve(link)
	if not link.file then
		fail.outdated("a folder is not a file")
	end
	local share, first = open(link, true)
	local file = file_in(link, share, first)
	if not is_text(file.download_url) then
		fail.outdated("download address")
	end
	-- The file server knows the visitor by the token cookie.
	if text.matches(file.download_url, [[(?i)^https://(?:[a-z0-9-]+\.)*fex\.net/]]) then
		http.set_cookie(file.download_url, "token=" .. share.token .. "; Path=/")
	end
	return { url = file.download_url, file_name = is_text(file.name) and file.name or nil, max_connections = 1 }
end

function folder(link)
	if link.file then
		return nil
	end
	local share, first = open(link, true)
	local base = SITE .. "/s/" .. share.id
	local links = {}
	each_entry(share, first, function(entry)
		local id = id_text(entry.id)
		if not id or not text.matches(id, [[^\d+$]]) then
			return false
		end
		if entry.is_dir == true then
			table.insert(links, base .. "?dir=" .. id)
		elseif share.dir then
			table.insert(links, base .. "?dir=" .. share.dir .. "&file=" .. id)
		else
			table.insert(links, base .. "?file=" .. id)
		end
		return false
	end)
	if #links == 0 then
		-- An empty folder has nothing to download.
		fail.offline()
	end
	return { links = links }
end
