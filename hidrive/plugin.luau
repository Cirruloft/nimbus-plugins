-- HiDrive (my.hidrive.com, hidrive.strato.com)
--
-- A file link (/lnk/<id>, /wget/<id>) is one file: the API tells its name and size and, for
-- the right password, the code that downloads it.
-- A share (/share/<id>) is a folder tree. The API trades the share's id (and password) for
-- an access token that lists a folder and downloads its files. A folder inside a share is
-- linked as <share link>?dir=<path> (the site's own form <share link>#$<path> works too) and
-- a file as <share link>?file=<file id>.

local SITE = "https://my.hidrive.com"
local API = SITE .. "/api"
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function headers_for(token)
	return {
		Accept = "application/json, text/javascript, */*; q=0.01",
		["X-Requested-With"] = "XMLHttpRequest",
		Authorization = token and "Bearer " .. token or nil,
	}
end

-- File links ----------------------------------------------------------------------------------

-- Asks the API about a file link; `with_code` asks for the download code too.
local function link_info(id, password, with_code)
	local fields = "name,type,size,ttl,remaining,mime_type"
	if with_code then
		fields ..= ",download_code"
	end
	local page = http.request({
		url = API .. "/sharelink/info",
		method = "POST",
		headers = headers_for(),
		form = { id = id, fields = fields, password = password },
	})
	if page.status == 403 or page.status == 404 or page.status == 410 then
		fail.offline()
	end
	return page
end

local function link_check(link)
	local page = link_info(link.id, nil, false)
	if page.status == 401 then
		-- A protected file tells nothing before its password is typed.
		return {}
	end
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	return { name = is_text(answer.name) and url.decode(answer.name) or nil, size = tonumber(answer.size) }
end

local function link_resolve(link)
	local password = nil
	for try = 0, PASSWORD_TRIES do
		local page = link_info(link.id, password, true)
		if page.status ~= 401 then
			local answer = page:json()
			if type(answer) ~= "table" then
				fail.unexpected_status(page.status)
			end
			local address = "https://www.hidrive.strato.com/wget/" .. link.id
			if is_text(answer.download_code) then
				address = API .. "/sharelink/download?id=" .. link.id .. "&download_code=" .. url.encode(answer.download_code)
			end
			return {
				url = address,
				file_name = is_text(answer.name) and url.decode(answer.name) or nil,
				max_connections = 1,
			}
		end
		if try < PASSWORD_TRIES then
			password = ask.password(SITE .. "/lnk/" .. link.id, { wrong = try > 0 })
		end
	end
	fail.password_required()
end

-- Shares --------------------------------------------------------------------------------------

-- Opens a share: its id, access token and name. Without `may_ask` a protected share gives nil.
local function open(link, may_ask)
	local id = url.decode(link.share)
	local info = http.request({ url = API .. "/share/info?id=" .. url.encode(id), headers = headers_for() })
	if info.status == 404 or info.status == 410 then
		fail.offline()
	end
	local about = info:json()
	if type(about) ~= "table" then
		fail.unexpected_status(info.status)
	end
	local protected = about.has_password == true
	if protected and not may_ask then
		return nil
	end
	for try = 1, protected and PASSWORD_TRIES or 1 do
		local password = nil
		if protected then
			password = ask.password(SITE .. "/share/" .. link.share, { wrong = try > 1 })
		end
		local page = http.request({
			url = API .. "/share/token",
			method = "POST",
			headers = headers_for(),
			form = { id = id, password = password },
		})
		if page.status ~= 403 then
			local answer = page:json()
			if type(answer) ~= "table" or not is_text(answer.access_token) then
				fail.unexpected_status(page.status)
			end
			return {
				id = id,
				token = answer.access_token,
				name = is_text(answer.root_name) and text.decode_entities(answer.root_name) or nil,
			}
		end
		if not protected then
			fail.unexpected_status(page.status)
		end
	end
	fail.password_required()
end

local function file_address(share, file)
	return API .. "/file?attachment=true&pid=" .. url.encode(file) .. "&access_token=" .. url.encode(share.token)
end

local function share_check(link)
	local share = open(link, false)
	if not share then
		return {}
	end
	local probe = http.probe(file_address(share, url.decode(link.file)))
	if probe.status ~= 200 and probe.status ~= 206 then
		fail.offline()
	end
	return { name = probe:file_name(), size = probe:file_size() }
end

-- The path of the folder a link names inside its share.
local function path_of(link)
	local raw = link.dir or link.path or link.tail
	local path = is_text(raw) and url.decode(raw) or "/"
	if string.sub(path, 1, 1) ~= "/" then
		path = "/" .. path
	end
	return path
end

local function share_folder(link)
	local share = open(link, true)
	local path = path_of(link)
	local page = http.request({
		url = API
			.. "/dir?path="
			.. url.encode(path)
			.. "&fields="
			.. url.encode("id,path,members.id,members.name,members.path,members.type,members.size")
			.. "&members=all&limit="
			.. url.encode("0,5000")
			.. "&sort=none",
		headers = headers_for(share.token),
	})
	if page.status == 404 then
		fail.offline()
	end
	local answer = page:json()
	local members = type(answer) == "table" and answer.members
	if type(members) ~= "table" then
		fail.unexpected_status(page.status)
	end
	local base = SITE .. "/share/" .. url.encode(share.id)
	local links = {}
	for _, member in members do
		if type(member) == "table" then
			if member.type == "file" and is_text(member.id) then
				table.insert(links, base .. "?file=" .. url.encode(member.id))
			elseif member.type == "dir" and is_text(member.path) then
				-- The API gives paths percent-encoded.
				table.insert(links, base .. "?dir=" .. url.encode(url.decode(member.path)))
			end
		end
	end
	if #links == 0 then
		-- An empty folder has nothing to download.
		fail.offline()
	end
	local name = share.name
	if path ~= "/" then
		name = string.match(path, "([^/]+)/*$") or name
	end
	return { links = links, package = name }
end

-- ---------------------------------------------------------------------------------------------

function check(link)
	if link.id then
		return link_check(link)
	end
	if not link.file then
		return nil
	end
	return share_check(link)
end

function resolve(link)
	if link.id then
		return link_resolve(link)
	end
	if not link.file then
		fail.outdated("a folder is not a file")
	end
	local share = open(link, true)
	return { url = file_address(share, url.decode(link.file)), max_connections = 1 }
end

function folder(link)
	if link.id or link.file then
		return nil
	end
	return share_folder(link)
end
