-- files.fm
--
-- A file has a page (/f/<id>) that tells its name and size in a script; the file itself is at
-- /down.php?i=<id>. A file its owner keeps private is only there as a preview.
-- A folder (/u/<id>) lists its files as JSON in the page and links the folders inside it.
-- Folders behind a password and files that are only shared as a torrent are not supported.

local SITE = "https://files.fm"

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

-- A text of a script, without its JavaScript escapes.
local function unescaped(raw)
	return json.decode('"' .. raw .. '"') or raw
end

-- Asks for the first byte of `address` without following a redirect.
local function first_byte(address)
	return http.request({ url = address, headers = { Range = "bytes=0-0" }, redirects = false })
end

-- The address of a file and the answer to asking for its first byte.
local function download_of(id)
	local address = SITE .. "/down.php?i=" .. id
	local answer = first_byte(address)
	local target = answer:header("location")
	if target and string.find(target, "/private", 1, true) then
		-- A private file: what the owner lets everybody see.
		address = SITE .. "/thumb_show.php?i=" .. id .. "&refresh1"
		answer = first_byte(address)
		target = answer:header("location")
	end
	if answer.status == 404 or answer.status == 410 then
		fail.offline()
	end
	local kind = string.lower(answer:header("content-type") or "")
	if not target and not answer:file_name() and string.find(kind, "text/html", 1, true) then
		-- A page instead of the file: it is gone, or only there as a torrent.
		fail.offline()
	end
	return address, answer
end

function check(link)
	if not link.id then
		return nil
	end
	local id = string.lower(link.id)
	-- The site wants to see its visitors on the front page first.
	http.get(SITE .. "/")
	local page = http.get(SITE .. "/f/" .. id)
	if page.status == 404 then
		fail.offline()
	end
	local name = page:capture([=[var\s*arrDisplayNames\s*=\s*\["([^"]+)"\];]=])
	if name then
		name = unescaped(name)
	else
		local coded = page:capture([=[var\s*arrNames\s*=\s*\["([^"]+)"\];]=])
		name = coded and url.decode((string.gsub(coded, "%+", " ")))
	end
	local size = tonumber(page:capture([=[arrSizesInBytes\s*=\s*\[(\d+)\];]=]))
	if not (name and size) then
		local _, answer = download_of(id)
		-- Only the file itself tells its name and size, not a redirect to it.
		if answer.status == 200 or answer.status == 206 then
			name = name or answer:file_name()
			size = size or answer:file_size()
		end
	end
	return { name = name, size = size }
end

function resolve(link)
	if not link.id then
		fail.outdated("a folder is not a file")
	end
	http.get(SITE .. "/")
	local address = download_of(string.lower(link.id))
	return { url = address, max_connections = 1 }
end

function folder(link)
	if not link.folder then
		return nil
	end
	local id = string.lower(link.folder)
	local page = http.get(SITE .. "/u/" .. id .. "?view=gallery&items_only=true&index=0&count=10000")
	if
		page.status == 404
		or page:matches(
			[[>This link does not contain any files|These files are deleted by the owner<|The expiry date of these files is over<|class="deleted_wrapper"|_no_files_message"|list_private_upload_msg]]
		)
	then
		fail.offline()
	end
	if page:contains('name="upl_passw"') then
		fail.unavailable("Files.fm: folders behind a password are not supported", 24 * 60)
	end
	local links = {}
	local seen = { [id] = true }
	-- Folders inside this one.
	for _, other in page:capture_all([[files\.fm/u/([a-z0-9]+)]]) do
		if not seen[other] then
			seen[other] = true
			table.insert(links, SITE .. "/u/" .. other)
		end
	end
	local raw = page:capture([[(?s)var\s+objFilesData\s*=\s*(\{.*?\});]])
	local files = raw and json.decode(raw)
	local found = {}
	if type(files) == "table" then
		for _, file in files do
			local hash = type(file) == "table" and file.hash
			if is_text(hash) and text.matches(hash, [[^[a-z0-9]+$]]) and not seen[hash] then
				seen[hash] = true
				table.insert(found, { name = is_text(file.display_name) and file.display_name or hash, hash = hash })
			end
		end
	end
	-- The page's data has no order of its own.
	table.sort(found, function(a, b)
		return a.name < b.name
	end)
	for _, file in found do
		table.insert(links, SITE .. "/f/" .. file.hash)
	end
	if #links == 0 then
		fail.outdated("file list")
	end
	local title = page:capture([[<title>\s*([^<]+?)\s*</title>]])
	if title then
		title = text.replace(text.decode_entities(title), [[(?i)\s*\|\s*files\.fm\.?\s*$]], "")
	end
	return { links = links, package = is_text(title) and title or nil }
end
