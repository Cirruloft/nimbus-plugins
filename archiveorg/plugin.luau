-- archive.org
--
-- File:  /download/<item>/<path> redirects to the file on one of the archive's servers.
-- Item:  /details/<item> lists the item's own files (no derived copies, no metadata files)
--        from the metadata API, one /download link each.

local SITE = "https://archive.org"

-- Files of an item the archive keeps about the item itself.
local OWN_FILES = { "^__ia_", "_meta%.xml$", "_meta%.sqlite$", "_files%.xml$", "_reviews%.xml$", "_archive%.torrent$" }

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9._-]+$]]) then
		fail.outdated(what)
	end
	return value
end

local function first_byte(link)
	local answer = http.probe(link.url)
	if answer.status == 404 then
		fail.offline()
	end
	if answer.status == 401 or answer.status == 403 then
		-- Lending library books and restricted items need a logged-in archive.org user.
		fail.account_required()
	end
	if answer.status >= 400 then
		fail.unexpected_status(answer.status)
	end
	return answer
end

function check(link)
	if link.folder then
		return nil
	end
	local answer = first_byte(link)
	return { name = answer:file_name() or url.decode(string.match(link.path, "([^/]+)$") or ""), size = answer:file_size() }
end

function resolve(link, ctx)
	first_byte(link)
	return { url = link.url }
end

local function own_file(name)
	for _, pattern in OWN_FILES do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

-- The path of a file in an item as a URL path, each part percent-encoded.
local function encoded_path(name)
	local parts = {}
	for part in string.gmatch(name, "[^/]+") do
		table.insert(parts, url.encode(part))
	end
	return table.concat(parts, "/")
end

function folder(link)
	if not link.folder then
		return nil
	end
	local item = token(link.folder, "item name")
	local metadata = http.get(SITE .. "/metadata/" .. item):json()
	if type(metadata) ~= "table" or type(metadata.files) ~= "table" then
		-- The API answers `{}` for items that do not exist.
		fail.offline()
	end
	local links = {}
	for _, file in metadata.files do
		if type(file) == "table" and file.source == "original" and type(file.name) == "string" and not own_file(file.name) then
			table.insert(links, SITE .. "/download/" .. item .. "/" .. encoded_path(file.name))
		end
	end
	return links
end
