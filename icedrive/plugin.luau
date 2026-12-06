-- icedrive.net
--
-- A shared link (/s/<id>, older: /0/<id>) is a file or a folder: its page carries the id of
-- the one or the other. The site's API lists a folder by its id and hands out the address of
-- a file by the file's id. A file is linked as /file/<file id> and a folder inside a shared
-- folder as <shared link>?dir=<folder id>.

local SITE = "https://icedrive.net"
local FILES = "https://apis.icedrive.net/v3/webapp"

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function id_text(value)
	if type(value) == "number" then
		return string.format("%.0f", value)
	end
	return is_text(value) and value or nil
end

-- What the API says about a file: its address, name and size.
local function file_of(id)
	-- The address has no "?": the API reads it this way.
	local page = http.ajax(FILES .. "/download-multi&items=file-" .. url.encode(id) .. "&public=1")
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if answer.error == true then
		local message = is_text(answer.message) and answer.message or "unknown error"
		if message == "No files found" or message == "Error 5050" then
			fail.offline()
		end
		fail.unavailable("Icedrive: " .. message, 10)
	end
	local file = type(answer.urls) == "table" and answer.urls[1]
	if type(file) ~= "table" or not is_text(file.url) then
		fail.unavailable("Icedrive gave no download address", 10)
	end
	return file
end

-- The files and folders of folder `id` as links.
local function list(link, id)
	local page = http.ajax(SITE .. "/API/Internal/V1/?request=collection&type=public&folderId=" .. url.encode(id) .. "&sess=1")
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if answer.error == true or type(answer.data) ~= "table" or #answer.data == 0 then
		-- Gone, or an empty folder with nothing to download.
		fail.offline()
	end
	local base = SITE .. "/" .. link.kind .. "/" .. link.share .. "?dir="
	local links = {}
	for _, entry in answer.data do
		local entry_id = type(entry) == "table" and id_text(entry.id)
		if entry_id and text.matches(entry_id, [[^[A-Za-z0-9_-]+$]]) then
			if entry.isFolder == true or entry.isFolder == 1 then
				table.insert(links, base .. entry_id)
			else
				table.insert(links, SITE .. "/file/" .. entry_id)
			end
		end
	end
	return links
end

function check(link)
	if not link.file then
		return nil
	end
	local file = file_of(link.file)
	local size = tonumber(file.filesize)
	return { name = is_text(file.filename) and file.filename or nil, size = size and size >= 0 and size or nil }
end

function resolve(link)
	if not link.file then
		fail.outdated("a shared link is not a file")
	end
	local file = file_of(link.file)
	return { url = file.url, file_name = is_text(file.filename) and file.filename or nil }
end

function folder(link)
	if link.file then
		return nil
	end
	if link.dir then
		return { links = list(link, link.dir) }
	end
	local page = http.get(SITE .. "/" .. link.kind .. "/" .. link.share)
	if page.status == 404 then
		fail.offline()
	end
	local folder_id = page:capture([[downloadFolderZip\(\s*'?([A-Za-z0-9_-]+)'?\s*\)]])
	local file_id = page:capture([[previewItem\('([A-Za-z0-9_-]+)']])
	if folder_id then
		local name = page:capture([[>\s*Filename\s*</p>\s*<p\s*class\s*=\s*"value"\s*>\s*(.*?)\s*<]])
		return { links = list(link, folder_id), package = name and text.decode_entities(name) or nil }
	end
	if file_id then
		-- The shared link is one file.
		return { links = { SITE .. "/file/" .. file_id } }
	end
	fail.offline()
end
