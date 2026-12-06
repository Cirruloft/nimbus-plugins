-- swisstransfer.com
--
-- A transfer holds one or more files; its link is a folder, and a file inside it is linked as
-- <transfer link>?file=<file id> (`file=zip` is the whole transfer as one archive).
--
-- Older links (/d/<id>) are read through the site's API: the answer lists the files and names
-- the download server. A password travels Base64-coded in the Authorization header and buys
-- a token for each download.
-- Newer links (/dl/<id>) carry the transfer as JSON in the page (an Inertia page). A password
-- is posted to the page with the XSRF token of the site's cookie; the address of a file comes
-- from the API.

local SITE = "https://www.swisstransfer.com"
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function id_text(value)
	if type(value) == "number" then
		return string.format("%.0f", value)
	end
	return is_text(value) and value or nil
end

-- The first line of a sender's message, as a package name.
local function title_of(...)
	for _, value in { ... } do
		local line = is_text(value) and string.match(value, "^%s*([^\r\n]-)%s*[\r\n]") or value
		line = is_text(line) and string.match(line, "^%s*(.-)%s*$")
		if is_text(line) then
			return line
		end
	end
	return nil
end

-- Seconds since 1970 of `2026-05-01T10:00:00+02:00` or `2026-05-01 10:00:00`, or nil.
local function time_of(value)
	if not is_text(value) then
		return nil
	end
	local date, clock = string.match(value, "^(%d%d%d%d%-%d%d%-%d%d)[T ](%d%d:%d%d:%d%d)")
	return date and text.date(date .. " " .. clock)
end

-- Older links ---------------------------------------------------------------------------------

-- The data of an older transfer and the password that opened it. Without `may_ask` a
-- protected transfer gives nil.
local function old_transfer(link, may_ask)
	local password = nil
	for try = 0, PASSWORD_TRIES do
		local headers = { Accept = "application/json" }
		if password then
			headers.Authorization = text.base64_encode(password)
		end
		local page = http.request({ url = SITE .. "/api/links/" .. link.id, headers = headers })
		if page.status == 404 then
			fail.offline()
		end
		local answer = page:json()
		local data = type(answer) == "table" and answer.data
		if type(data) ~= "table" then
			fail.unexpected_status(page.status)
		end
		if data.type ~= "need_password" and data.type ~= "wrong_password" then
			return data, password
		end
		if not may_ask then
			return nil
		end
		if try < PASSWORD_TRIES then
			password = ask.password(SITE .. "/d/" .. link.id, { wrong = try > 0 })
		end
	end
	fail.password_required()
end

-- The files of an older transfer; fails if it is gone or used up.
local function old_files(data)
	local expires = time_of(data.expiredDate)
	if data.type == "expired" or is_text(data.deletedDate) or (expires and expires < os.time()) then
		fail.offline()
	end
	local container = type(data.container) == "table" and data.container or fail.outdated("transfer data")
	local files = type(container.files) == "table" and container.files or fail.outdated("file list")
	local credit = tonumber(data.downloadCounterCredit)
	if credit and credit <= 0 then
		-- Every download the sender allowed has been used.
		fail.offline()
	end
	return files, container, credit
end

local function old_file(link, data)
	local files, container = old_files(data)
	if link.file == "zip" then
		local id = id_text(data.containerUUID) or link.id
		return { name = "swisstransfer_" .. id .. ".zip", size = tonumber(container.sizeUploaded) }
	end
	for _, file in files do
		if type(file) == "table" and id_text(file.UUID) == link.file then
			return {
				id = link.file,
				name = is_text(file.fileName) and file.fileName or nil,
				size = tonumber(file.fileSizeInBytes) or tonumber(file.receivedSizeInBytes),
			}
		end
	end
	fail.offline()
end

local function old_resolve(link)
	local data, password = old_transfer(link, true)
	local file = old_file(link, data)
	local host = data.downloadHost
	if not is_text(host) or not text.matches(host, [[^[A-Za-z0-9.-]+$]]) then
		fail.outdated("download server")
	end
	local address = "https://" .. host .. "/api/download/" .. link.id
	if file.id then
		address ..= "/" .. file.id
	end
	if password then
		local page = http.request({
			url = SITE .. "/api/generateDownloadToken",
			method = "POST",
			headers = { Accept = "application/json, text/plain, */*", Origin = SITE, Referer = SITE .. "/" },
			json = { password = password, containerUUID = id_text(data.containerUUID), fileUUID = file.id },
		})
		local token = page:capture([[^\s*"([a-f0-9-]+)"\s*$]]) or fail.unavailable("SwissTransfer gave no download token", 5)
		address ..= "?token=" .. token
	end
	return { url = address, file_name = file.name }
end

local function old_folder(link)
	local data = old_transfer(link, true)
	local files, container, credit = old_files(data)
	local base = SITE .. "/d/" .. link.id .. "?file="
	local links = {}
	if #files > 1 and credit and #files > credit then
		-- Not enough downloads left for every file: take the archive.
		table.insert(links, base .. "zip")
	else
		for _, file in files do
			local id = type(file) == "table" and id_text(file.UUID)
			if id and text.matches(id, [[^[A-Za-z0-9-]+$]]) then
				table.insert(links, base .. id)
			end
		end
	end
	return { links = links, package = title_of(container.message) }
end

-- Newer links ---------------------------------------------------------------------------------

-- The data of an Inertia page: in its `data-page` script, or the whole answer.
local function page_data(page)
	local raw = page:capture([[(?s)data-page="app"[^>]*>(.*?)</script>]])
	if not raw and string.match(page.body, "^%s*{") then
		raw = page.body
	end
	local data = raw and json.decode(raw)
	if type(data) ~= "table" then
		fail.outdated("page data")
	end
	return data
end

-- The transfer of a newer link. Without `may_ask` a protected transfer gives nil.
local function new_transfer(link, may_ask)
	local address = SITE .. "/dl/" .. link.id
	local page = http.get(address)
	if page.status == 404 then
		fail.offline()
	end
	local data = page_data(page)
	for try = 0, PASSWORD_TRIES do
		if is_text(data.component) and string.sub(data.component, 1, 7) == "errors/" then
			fail.offline()
		end
		local transfer = type(data.props) == "table" and data.props.transfer
		if type(transfer) == "table" then
			local expires = tonumber(transfer.expires_at)
			if expires and expires > 0 and expires < os.time() then
				fail.offline()
			end
			if type(transfer.files) ~= "table" or #transfer.files == 0 then
				fail.offline()
			end
			return transfer
		end
		if not may_ask then
			return nil
		end
		if try < PASSWORD_TRIES then
			local headers = {
				["X-Inertia"] = "true",
				["X-Requested-With"] = "XMLHttpRequest",
				Accept = "text/html, application/xhtml+xml",
			}
			if is_text(data.version) then
				headers["X-Inertia-Version"] = data.version
			end
			local xsrf = http.cookie(SITE, "XSRF-TOKEN")
			if xsrf then
				headers["X-XSRF-TOKEN"] = url.decode(xsrf)
			end
			data = page_data(http.request({
				url = address,
				method = "POST",
				headers = headers,
				form = { password = ask.password(address, { wrong = try > 0 }) },
			}))
		end
	end
	fail.password_required()
end

local function new_file(link, transfer)
	for _, file in transfer.files do
		if type(file) == "table" and id_text(file.id) == link.file then
			local name = is_text(file.path) and string.match(file.path, "([^/]+)$") or nil
			return { id = link.file, name = name, size = tonumber(file.size) }
		end
	end
	fail.offline()
end

local function new_resolve(link)
	local file = new_file(link, new_transfer(link, true))
	local page = http.request({
		url = SITE .. "/api/1/links/" .. link.id .. "/files/" .. file.id,
		headers = { Accept = "application/json" },
	})
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	local address = type(answer.data) == "table" and answer.data.url
	if answer.result ~= "success" or not is_text(address) then
		local message = is_text(answer.message) and answer.message or "no download address"
		if string.lower(message) == "download number exceeded" then
			fail.offline()
		end
		fail.unavailable("SwissTransfer: " .. message, 10)
	end
	return { url = address, file_name = file.name }
end

local function new_folder(link)
	local transfer = new_transfer(link, true)
	local links = {}
	for _, file in transfer.files do
		local id = type(file) == "table" and id_text(file.id)
		if id and text.matches(id, [[^[A-Za-z0-9-]+$]]) then
			table.insert(links, SITE .. "/dl/" .. link.id .. "?file=" .. id)
		end
	end
	return { links = links, package = title_of(transfer.title, transfer.message) }
end

-- ---------------------------------------------------------------------------------------------

local function is_new(link)
	return string.lower(link.mode) == "dl"
end

function check(link)
	if not link.file then
		return nil
	end
	local file
	if is_new(link) then
		local transfer = new_transfer(link, false)
		file = transfer and new_file(link, transfer)
	else
		local data = old_transfer(link, false)
		file = data and old_file(link, data)
	end
	-- A protected transfer tells nothing before its password is typed.
	return file and { name = file.name, size = file.size } or {}
end

function resolve(link)
	if not link.file then
		fail.outdated("a transfer is not a file")
	end
	return is_new(link) and new_resolve(link) or old_resolve(link)
end

function folder(link)
	if link.file then
		return nil
	end
	return is_new(link) and new_folder(link) or old_folder(link)
end
