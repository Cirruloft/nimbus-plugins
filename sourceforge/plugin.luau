-- sourceforge.net
--
-- The file area of a project is a tree of folders. A folder page lists its entries as JSON
-- (`net.sf.files`); a file is linked as .../files/<path>/download and folders inside as
-- .../files/<path>/. Every file is also at downloads.sourceforge.net/project/<project>/<path>,
-- which redirects to a mirror. .../files/latest/download is the file the project offers first.

local SITE = "https://sourceforge.net"
local DOWNLOADS = "https://downloads.sourceforge.net/project/"

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

-- The file a link names: its path below the project's files, "" for the project's latest
-- download, nil for a folder. (The patterns overlap, so the groups of a link need sorting out:
-- the folder pattern matches every link and the file pattern the latest download too.)
local function file_of(link)
	if string.find(string.lower(link.url), "/files/latest/download", 1, true) then
		return ""
	end
	return link.path
end

-- The address of the file `path`: built from the path, or read from the page of the
-- project's latest download.
local function file_address(link, path)
	if path ~= "" then
		return DOWNLOADS .. link.project .. "/" .. path
	end
	local page = http.get(SITE .. "/projects/" .. link.project .. "/files/latest/download")
	if page.status == 404 or page.status == 410 then
		fail.offline()
	end
	local found = page:capture([[(?s)Please use this\s*<a href="([^"]+)"]])
		or page:capture([["(https?://downloads\.sourceforge\.net/project/[^"]+)"]])
		or page:capture([[<a href="(https?://downloads\.sourceforge\.net/[^"]+)" class="direct-download"]])
		or fail.offline()
	return text.decode_entities(found)
end

local function name_in(address)
	local path = string.match(address, "^[^?#]+") or address
	local last = string.match(path, "([^/]+)/?$")
	return last and url.decode(last) or nil
end

function check(link)
	local path = file_of(link)
	if not path then
		return nil
	end
	local address = file_address(link, path)
	local probe = http.probe(address)
	if probe.status == 404 or probe.status == 410 then
		fail.offline()
	end
	return { name = probe:file_name() or name_in(address), size = probe:file_size() }
end

function resolve(link)
	local path = file_of(link) or fail.outdated("a folder is not a file")
	local address = file_address(link, path)
	return { url = address, file_name = path ~= "" and name_in(address) or nil }
end

function folder(link)
	if file_of(link) then
		return nil
	end
	local address = SITE .. "/projects/" .. link.project .. "/files/" .. (link.dir or "")
	local page = http.get(address)
	if page.status == 404 or page.status == 410 or page:matches([[>\s*This folder has no files]]) then
		fail.offline()
	end
	local raw = page:capture([[(?s)net\.sf\.files\s*=\s*(\{.*?\}\});]])
	local entries = raw and json.decode(raw)
	if type(entries) ~= "table" then
		fail.outdated("file list")
	end
	local found = {}
	for _, entry in entries do
		if type(entry) == "table" and is_text(entry.name) then
			local target = entry.downloadable == true and entry.download_url or entry.url
			if is_text(target) then
				if string.sub(target, 1, 1) == "/" then
					target = SITE .. target
				end
				table.insert(found, { name = entry.name, link = target })
			end
		end
	end
	-- The page's data has no order of its own.
	table.sort(found, function(a, b)
		return a.name < b.name
	end)
	local links = {}
	for _, entry in found do
		table.insert(links, entry.link)
	end
	local title = page:capture([[<title>[^\r\n<]*Browse\s*/\s*([^<\r\n]*?)\s*(?:at SourceForge\.net)?\s*</title>]])
	return { links = links, package = title and text.decode_entities(title) or nil }
end
