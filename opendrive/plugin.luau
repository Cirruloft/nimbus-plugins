-- opendrive.com
--
-- A file is described by the site's web API (name, size, MD5 and download address). A folder
-- page hands out a CSRF token; with it the folder's content loads as JSON, a hundred entries
-- at a time. Files and folders inside carry their own links.

local WEB = "https://web.opendrive.com"
local SHORT = "https://od.lk"
local PAGE_SIZE = 100
local MAX_PAGES = 100

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function file_info(link)
	local page = http.request({
		url = WEB .. "/api/file/info.json/" .. link.id,
		headers = { Accept = "application/json, text/javascript, */*; q=0.01", ["X-Requested-With"] = "XMLHttpRequest" },
	})
	if page.status == 400 or page.status == 404 then
		fail.offline()
	end
	local info = page:json()
	if type(info) ~= "table" or not is_text(info.Name) then
		fail.unexpected_status(page.status)
	end
	return info
end

function check(link)
	if link.folder then
		return nil
	end
	local info = file_info(link)
	local md5 = is_text(info.FileHash) and text.matches(info.FileHash, [[^[0-9a-fA-F]{32}$]]) and info.FileHash
	return { name = info.Name, size = tonumber(info.Size), checksum = md5 and ("md5:" .. string.lower(md5)) or nil }
end

function resolve(link)
	if link.folder then
		fail.outdated("a folder is not a file")
	end
	local info = file_info(link)
	local address = info.DownloadLink
	if not is_text(address) or string.lower(address) == "n/a" then
		-- The API keeps the address of some files to itself; the file page shows it.
		local page = http.get(SHORT .. "/f/" .. link.id)
		if page.status == 404 or page:matches([[>\s*File not found<|>or access limited<|File was not found]]) then
			fail.offline()
		end
		if page:contains("File is private and cannot be downloaded") then
			fail.account_required()
		end
		address = page:capture([["(https?://[^/"]+/api/v\d+/download/file\.json/[^<>"]+)"]])
			or page:capture([[<a class="[^"]*download" href="(https?://[^"]+)"]])
			or fail.outdated("download address")
		address = text.decode_entities(address)
	end
	return { url = address, file_name = info.Name, max_connections = 1 }
end

function folder(link)
	if not link.folder then
		return nil
	end
	local page = http.get(SHORT .. "/fl/" .. link.folder)
	if page.status == 400 or page.status == 404 then
		fail.offline()
	end
	local csrf = page:capture([[data-csrftoken="([^"]+)"]]) or fail.outdated("CSRF token")
	local links, seen, package = {}, {}, nil
	local offset, updated = 0, "0"
	for _ = 1, MAX_PAGES do
		local answer = http.request({
			url = SHORT .. "/ajax",
			method = "POST",
			headers = {
				Accept = "application/json, text/javascript, */*; q=0.01",
				["X-Requested-With"] = "XMLHttpRequest",
				["X-Ajax-CSRF-Token"] = csrf,
				Origin = SHORT,
			},
			form = {
				action = "files.load-folder-content",
				folder_id = link.folder,
				with_breadcrumbs = "1",
				last_request_time = updated,
				public = "1",
				offset = tostring(offset),
				order_by = "name",
				order_type = "asc",
				search_query = "",
			},
		})
		local data = answer:json()
		if answer.status == 400 or answer.status == 404 or type(data) ~= "table" or type(data.error) == "table" then
			fail.offline()
		end
		package = package or (is_text(data.Name) and data.Name or nil)
		local new = 0
		for _, kind in { { "Files", "FileId" }, { "Folders", "FolderID" } } do
			for _, entry in type(data[kind[1]]) == "table" and data[kind[1]] or {} do
				local id = type(entry) == "table" and entry[kind[2]]
				id = (type(id) == "string" or type(id) == "number") and tostring(id) or nil
				if id and not seen[id] and is_text(entry.Link) then
					seen[id] = true
					new += 1
					table.insert(links, entry.Link)
				end
			end
		end
		if new < PAGE_SIZE then
			break
		end
		offset += new
		local time = data.DirUpdateTime
		updated = (type(time) == "string" or type(time) == "number") and tostring(time) or "0"
	end
	return { links = links, package = package }
end
