-- simfileshare.net
--
-- The link of a file (/download/<id>/) is the file itself; where the site shows a page
-- instead, the page names the file and its size. A folder (/folder/<id>/) lists its files
-- and the folders inside it.

local SITE = "https://simfileshare.net"

local function file_address(link)
	return SITE .. "/download/" .. link.id .. "/"
end

local function check_page(page)
	if page.status == 404 or page:contains("couldn't find that file") then
		fail.offline()
	end
	if page.status == 503 then
		fail.unavailable("SimFileShare: too many connections", 30)
	end
end

local function is_page(answer)
	local kind = string.lower(answer:header("content-type") or "")
	return not answer:file_name() and string.find(kind, "text/html", 1, true) ~= nil
end

function check(link)
	if not link.id then
		return nil
	end
	local probe = http.probe(file_address(link))
	check_page(probe)
	if not is_page(probe) then
		return { name = probe:file_name(), size = probe:file_size() }
	end
	local page = http.get(file_address(link))
	check_page(page)
	local found = page:captures([[(?s)<h3.*?>\s*(.*?)\s*\((.*?)\)\s*<]]) or fail.outdated("file page")
	return { name = text.decode_entities(found[1]), size = text.size(found[2]) }
end

function resolve(link)
	if not link.id then
		fail.outdated("a folder is not a file")
	end
	check_page(http.probe(file_address(link)))
	return { url = file_address(link), max_connections = 1 }
end

function folder(link)
	if not link.folder then
		return nil
	end
	local page = http.get(SITE .. "/folder/" .. link.folder .. "/")
	if page.status == 404 or page:matches([[>\s*No files in this folder]]) then
		fail.offline()
	end
	local parent = page:capture([[>\s*Back to parent:\s*</strong>\s*<a href="/folder/(\d+)/?"]])
	local links = {}
	local seen = {}
	for _, id in page:capture_all([[/download/(\d+)/?]]) do
		if not seen["d" .. id] then
			seen["d" .. id] = true
			table.insert(links, SITE .. "/download/" .. id .. "/")
		end
	end
	for _, id in page:capture_all([[/folder/(\d+)/?]]) do
		if id ~= link.folder and id ~= parent and not seen["f" .. id] then
			seen["f" .. id] = true
			table.insert(links, SITE .. "/folder/" .. id .. "/")
		end
	end
	if #links == 0 then
		fail.outdated("file list")
	end
	local name = page:capture([[<h4>\s*Folder:\s*([^<]+?)\s*</h4>]])
	return { links = links, package = name and text.decode_entities(name) or nil }
end
