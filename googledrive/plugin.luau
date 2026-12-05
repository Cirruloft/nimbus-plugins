-- Google Drive
--
-- File:    drive.usercontent.google.com/download?id=...&export=download&confirm=t serves the
--          file itself, also files too large for the virus scan. A request for its first
--          byte tells name and size.
-- Folder:  embeddedfolderview?id=... lists the files and sub folders of a shared folder.

local DOWNLOAD = "https://drive.usercontent.google.com/download"
local DRIVE = "https://drive.google.com"

-- Sub folders deeper than this are left out.
local MAX_DEPTH = 4

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9_-]+$]]) then
		fail.outdated(what)
	end
	return value
end

local function file_url(link)
	return DOWNLOAD .. "?id=" .. token(link.id, "file id") .. "&export=download&confirm=t"
end

-- The first byte of the file, which carries its name and size. Fails if the file is gone,
-- private, or over its download quota.
local function first_byte(link)
	local answer = http.request({
		url = file_url(link),
		headers = { Range = "bytes=0-0" },
		redirects = false,
	})
	if answer.status == 404 then
		fail.offline()
	end
	if answer.status >= 300 and answer.status < 400 then
		-- Google sends visitors to its login page for files that are not shared publicly.
		fail.account_required()
	end
	-- Files come as attachments; a page without one is Google's error or quota page.
	local kind = answer:header("content-type") or ""
	if not answer:file_name() and string.find(kind, "^text/") then
		errors.check(answer)
		if answer.status == 403 then
			fail.account_required()
		end
		fail.outdated("file answer")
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
	return { name = answer:file_name(), size = answer:file_size() }
end

function resolve(link, ctx)
	local answer = first_byte(link)
	return { url = file_url(link), file_name = answer:file_name() }
end

function folder(link)
	if not link.folder then
		return nil
	end
	local links = {}
	local function walk(id, depth)
		local page = http.get(DRIVE .. "/embeddedfolderview?id=" .. token(id, "folder id"))
		if page.status == 404 then
			fail.offline()
		end
		if page.status >= 400 then
			fail.unexpected_status(page.status)
		end
		for _, file in page:capture_all([[/file/d/([A-Za-z0-9_-]{10,})]]) do
			table.insert(links, DRIVE .. "/file/d/" .. file .. "/view")
		end
		if depth < MAX_DEPTH then
			for _, sub in page:capture_all([[/drive/(?:u/\d+/)?folders/([A-Za-z0-9_-]{10,})]]) do
				if sub ~= id then
					walk(sub, depth + 1)
				end
			end
		end
	end
	walk(link.folder, 1)
	return links
end
