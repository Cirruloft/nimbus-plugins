-- pCloud
--
-- showpublink tells what a shared link is: one file, or a folder tree. getpublinkdownload
-- names the servers and path of a file. Links in the EU region (e.pcloud.link) use
-- eapi.pcloud.com. Files of a shared folder are links with `&fileid=<id>` added.

-- API answers for links that do not exist (any more).
local GONE = { [7001] = true, [7002] = true, [7004] = true, [7005] = true }

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9]+$]]) then
		fail.outdated(what)
	end
	return value
end

local function api_host(link)
	if link.region == "e" or link.region == "e1" then
		return "https://eapi.pcloud.com"
	end
	return "https://api.pcloud.com"
end

-- The id of the file a link names inside a shared folder, or nil.
local function file_id(link)
	local id = url.query(link.url, "fileid")
	if id and not text.matches(id, [[^\d+$]]) then
		fail.outdated("file id")
	end
	return id
end

local function api(link, call, extra)
	local page = http.get(api_host(link) .. "/" .. call .. "?code=" .. token(link.code, "link code") .. (extra or ""))
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	local result = tonumber(answer.result) or -1
	if GONE[result] then
		fail.offline()
	end
	if result ~= 0 then
		fail.unavailable("pCloud: " .. tostring(answer.error or result), 30)
	end
	return answer
end

local function id_text(number)
	return string.format("%.0f", number)
end

-- The file `id` in the folder tree `entry`, or nil.
local function find_file(entry, id)
	if not entry.isfolder then
		return (entry.fileid and id_text(entry.fileid) == id) and entry or nil
	end
	for _, child in entry.contents or {} do
		local found = find_file(child, id)
		if found then
			return found
		end
	end
	return nil
end

-- Metadata of the file the link names; fails for a folder without a file id.
local function file_metadata(link)
	local metadata = api(link, "showpublink").metadata or fail.outdated("link metadata")
	local id = file_id(link)
	if id then
		return find_file(metadata, id) or fail.offline()
	end
	if metadata.isfolder then
		fail.outdated("a folder link where a file was expected")
	end
	return metadata
end

function check(link)
	local file = file_metadata(link)
	return { name = file.name, size = file.size }
end

function resolve(link, ctx)
	local file = file_metadata(link)
	local id = file_id(link)
	local answer = api(link, "getpublinkdownload", id and ("&fileid=" .. id) or "")
	local host = type(answer.hosts) == "table" and answer.hosts[1]
	if type(host) ~= "string" or type(answer.path) ~= "string" or not text.matches(host, [[^[a-z0-9.-]+\.pcloud\.com$]]) then
		fail.outdated("download servers")
	end
	return { url = "https://" .. host .. answer.path, file_name = file.name }
end

function folder(link)
	if file_id(link) then
		return nil
	end
	local metadata = api(link, "showpublink").metadata or fail.outdated("link metadata")
	if not metadata.isfolder then
		return nil
	end
	local base = string.gsub(link.url, "#.*$", "")
	local links = {}
	local function walk(entry)
		for _, child in entry.contents or {} do
			if child.isfolder then
				walk(child)
			elseif child.fileid then
				table.insert(links, base .. "&fileid=" .. id_text(child.fileid))
			end
		end
	end
	walk(metadata)
	return links
end
