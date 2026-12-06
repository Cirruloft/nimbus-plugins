-- download.ru
--
-- Every file and folder has a JSON twin (<link>.json). A folder lists what it holds; a file
-- carries its name, size, SHA-1 and the address of the download. A file that is only shared
-- as part of a folder answers through the folder, so such a file is linked as
-- /files/<id>?folder=<folder id>.

local SITE = "https://download.ru"

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

-- Loads the JSON twin of a page. Without `strict` a page that wants a login gives nil.
local function load(path, strict)
	local page = http.request({
		url = SITE .. path .. ".json",
		headers = { Accept = "application/json, text/plain, */*", Referer = SITE .. path },
	})
	if page.status == 404 then
		fail.offline()
	end
	if page.status == 403 then
		if strict then
			fail.account_required()
		end
		return nil
	end
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	return answer
end

-- The entry of the file a link names: from its folder, or its own.
local function file_of(link, strict)
	local file
	if link.parent then
		local answer = load("/folders/" .. link.parent, strict)
		if not answer then
			return nil
		end
		if type(answer.contents) == "table" then
			for _, item in answer.contents do
				if type(item) == "table" and item.id == link.id then
					file = item
					break
				end
			end
		end
	else
		local answer = load("/files/" .. link.id, strict)
		if not answer then
			return nil
		end
		file = answer.object
	end
	if type(file) ~= "table" or file.is_dir == true then
		fail.offline()
	end
	return file
end

function check(link)
	if not link.id then
		return nil
	end
	local file = file_of(link, false)
	if not file then
		-- Only logged-in users learn more about this file.
		return {}
	end
	local size = tonumber(file.size)
	return {
		name = is_text(file.name) and file.name or nil,
		size = size and size > 0 and size or nil,
		checksum = is_text(file.sha1) and "sha1:" .. string.lower(file.sha1) or nil,
	}
end

function resolve(link)
	if not link.id then
		fail.outdated("a folder is not a file")
	end
	local file = file_of(link, true)
	if not is_text(file.secure_url) then
		fail.outdated("download address")
	end
	return {
		url = file.secure_url .. "?inline=" .. tostring(file.inline == true),
		file_name = is_text(file.name) and file.name or nil,
	}
end

function folder(link)
	if not link.folder then
		return nil
	end
	local answer = load("/folders/" .. link.folder, true)
	local links = {}
	if type(answer.contents) == "table" then
		for _, item in answer.contents do
			if type(item) == "table" and is_text(item.id) and text.matches(item.id, [[^[A-Za-z0-9]{8}$]]) then
				if item.is_dir == true then
					table.insert(links, SITE .. "/folders/" .. item.id)
				else
					table.insert(links, SITE .. "/files/" .. item.id .. "?folder=" .. link.folder)
				end
			end
		end
	end
	if #links == 0 then
		-- An empty folder has nothing to download.
		fail.offline()
	end
	local name = type(answer.object) == "table" and answer.object.name
	return { links = links, package = is_text(name) and name or nil }
end
