-- gigafile.nu
--
-- A link is one file, or several files uploaded together ("matomete"): then the link is a
-- folder, and a file inside it is linked as <link>?file=<file id>. The page names its files
-- in scripts (`var files = [...]`, `var file = "..."`); a file is at /download.php?file=<id>
-- on the server of the link, several files as one archive at /dl_zip.php?file=<id>.
-- Short links (xgf.nu/...) redirect to the link.
--
-- Files behind a download key are not supported.

-- What the site shows instead of a name it has replaced ("the file name was replaced").
local REPLACED = "ファイル名が置換されました"

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

-- A name as the page shows it, or nil for none and for the site's placeholder.
local function shown(name)
	if not is_text(name) or string.find(name, REPLACED, 1, true) then
		return nil
	end
	name = string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return is_text(name) and name or nil
end

local function open(link)
	local site = "https://" .. string.lower(link.host)
	local page = http.get(site .. "/" .. link.id)
	-- A link the site no longer knows leads to its front page.
	if page.status == 404 or not string.find(page.url, link.id, 1, true) then
		fail.offline()
	end
	return page, site
end

-- The name the page shows next to the download button of file `id`.
local function button_name(page, id)
	return shown(page:capture([[download\(']] .. id .. [=[[^>]*>\s*(.*?)\s*<]=]))
end

-- The files of an upload of several files: id, size and name (where the page shows it).
local function listed(page)
	local raw = page:capture([=[(?s)var files = (\[.*?\]);]=])
	local files = raw and json.decode(raw)
	local found = {}
	if type(files) ~= "table" then
		return found
	end
	local names = page:capture_all(
		[[class="matomete_file_name[^"]*"[^>]*>(?:\s*<span[^>]*"unchecked_filename_filter"[^<]*</span>)?\s*([^<]*?)\s*</span>]]
	)
	for index, file in files do
		local id = type(file) == "table" and file.file
		if is_text(id) and text.matches(id, [[^[A-Za-z0-9_-]+$]]) then
			local name = #names == #files and shown(names[index]) or button_name(page, id)
			table.insert(found, { id = id, size = tonumber(file.size), name = name })
		end
	end
	return found
end

-- The file a link without `file` stands for: a single file, or an archive of all files.
local function single(page)
	local id = page:capture([[var file = "([A-Za-z0-9_-]+)"]])
	if not id then
		return nil
	end
	local archive = page:contains("download_zip('" .. id)
	if not archive and not page:contains("download('" .. id) then
		return nil
	end
	local name = shown(page:capture([=[matomete_zip_filename"[^>]*>\s*(.*?)\s*<]=])) or button_name(page, id)
	return {
		id = id,
		archive = archive,
		name = name or (archive and id .. ".zip" or nil),
		size = tonumber(page:capture([[var size = (\d+);]])),
	}
end

-- The file a link names; nil for a link that is a folder.
local function file_of(link, page)
	local files = listed(page)
	if link.file then
		for _, file in files do
			if file.id == link.file then
				return file
			end
		end
		fail.offline()
	end
	if #files > 0 then
		return nil
	end
	return single(page) or fail.offline()
end

-- Asks the site for the name of a file the page does not name.
local function asked_name(page, site, id)
	local server = page:capture([[var dl_ajax_server = "([a-z0-9.-]+\.gigafile\.nu)";]])
	local answer = http.ajax("https://" .. (server or string.sub(site, 9)) .. "/get_uploaded_file_name_jx.php?file=" .. id
		.. "&_=" .. string.format("%.0f", os.time() * 1000)):json()
	if type(answer) ~= "table" or tostring(answer.status) ~= "0" then
		return nil
	end
	return shown(answer.filename)
end

function check(link)
	if link.short then
		return nil
	end
	local page, site = open(link)
	local file = file_of(link, page)
	if not file then
		return nil
	end
	return { name = file.name or asked_name(page, site, file.id), size = file.size }
end

function resolve(link)
	if link.short then
		fail.outdated("a short link is not a file")
	end
	local page, site = open(link)
	local file = file_of(link, page) or fail.outdated("an upload of several files is not a file")
	local path = file.archive and "/dl_zip.php?file=" or "/download.php?file="
	return { url = site .. path .. file.id, file_name = file.name }
end

function folder(link)
	if link.short then
		local answer = http.request({ url = "https://xgf.nu/" .. link.short, redirects = false })
		local target = answer:header("location")
		if answer.status == 404 or not is_text(target) then
			fail.offline()
		end
		return { links = { target } }
	end
	if link.file then
		return nil
	end
	local page, site = open(link)
	local files = listed(page)
	if #files == 0 then
		-- One file (or an archive): the link itself. A page without any file is gone.
		if not single(page) then
			fail.offline()
		end
		return nil
	end
	local links = {}
	for _, file in files do
		table.insert(links, site .. "/" .. link.id .. "?file=" .. file.id)
	end
	return { links = links, package = link.id }
end
