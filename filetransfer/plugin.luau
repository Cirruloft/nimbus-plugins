-- filetransfer.io
--
-- A data package is one download: a single file as it is, several files as one archive named
-- after the package. The page of a package tells its name and size; the download is at
-- <package link>/download.

local SITE = "https://filetransfer.io"

local function open(link)
	local page = http.get(SITE .. "/data-package/" .. link.id)
	-- A package the site no longer knows leads to another page.
	if page.status == 404 or not string.find(page.url, link.id, 1, true) then
		fail.offline()
	end
	if
		page:matches(
			[[(?i)>\s*(?:The data package cannot be downloaded anymore, it was deleted from the server|This data package cannot be downloaded anymore because)]]
		)
	then
		fail.offline()
	end
	return page
end

function check(link)
	local page = open(link)
	local name = nil
	local title = page:capture([[(?i)<title>\s*([^<>"]+?)\s+-\s+FileTransfer\.io\s*</title>]])
	if title then
		title = text.decode_entities(title)
		if string.lower(title) == "data package deleted" then
			fail.offline()
		end
		-- A package without a file extension comes as an archive.
		if string.sub(title, -1) == "." or not string.find(title, ".", 1, true) then
			name = title .. ".zip"
		else
			name = title
		end
	end
	local size = tonumber(page:capture([[data-bytes="(\d+)"]]))
	if not size then
		local shown = page:capture([[(?i)Size:\s*<span[^>]*>([^<>"]+)</span>]])
		size = shown and text.size(shown)
	end
	return { name = name, size = size }
end

function resolve(link)
	open(link)
	return { url = SITE .. "/data-package/" .. link.id .. "/download" }
end
