-- filester.me
--
-- The page of a file (/d/<id>) shows its name, size and SHA-256; the site's API trades the id
-- for the server, the stored name and a token, which together are the address of the file.
-- A folder (/f/<id>) lists its files and the folders inside it page by page.
-- A protected folder (and a file in it) shows a password form first; the password is sent
-- Base64-coded together with the time and a one-time value of the form.

local PASSWORD_TRIES = 3
local PASSWORD_FORM = [[>\s*(?:Access\s*Folder|Folder\s*password)\s*<]]

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function site_of(link)
	return "https://" .. string.lower(link.host)
end

-- Loads a page of the site and types the password if it asks for one. Without `may_ask` a
-- protected page gives nil.
local function open(address, may_ask)
	local page = http.get(address)
	if page.status == 404 then
		fail.offline()
	end
	for try = 1, PASSWORD_TRIES do
		local locked = form.matching(page, PASSWORD_FORM)
		if not locked then
			return page
		end
		if not may_ask then
			return nil
		end
		local password = ask.password(address, { wrong = try > 1 })
		local stamp = string.format("%.0f", os.time() * 1000)
		locked:set("password", text.base64_encode(password .. "|" .. stamp .. "|" .. (locked:get("nonce") or "")))
		page = http.submit(locked)
	end
	if form.matching(page, PASSWORD_FORM) then
		fail.password_required()
	end
	return page
end

function check(link)
	if not link.id then
		return nil
	end
	local page = open(site_of(link) .. "/d/" .. link.id, false)
	if not page then
		-- A file of a protected folder tells nothing before the password is typed.
		return {}
	end
	local name = page:capture([[window\.fileName = "((?:[^"\\]|\\.)+)"]])
	name = name and (json.decode('"' .. name .. '"') or name)
	local size = page:capture([[Size\s*</span[^>]*>\s*<span[^>]*>([^<]+)</span]])
	local sha256 = page:capture([[(?s)SHA-256</span.*?>([a-f0-9]{64})]])
	return { name = name, size = size and text.size(size), checksum = sha256 and "sha256:" .. sha256 or nil }
end

function resolve(link)
	if not link.id then
		fail.outdated("a folder is not a file")
	end
	local site = site_of(link)
	open(site .. "/d/" .. link.id, true)
	local page = http.request({
		url = site .. "/v2/api/public/download",
		method = "POST",
		headers = { Accept = "application/json", Origin = site, Referer = site .. "/d/" .. link.id },
		json = { file_slug = link.id },
	})
	if page.status == 429 then
		fail.unavailable("Filester: too many requests", 1)
	end
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if answer.success == false then
		local reason = is_text(answer.message) and answer.message or is_text(answer.error) and answer.error
		fail.unavailable("Filester: " .. (reason or "the download was refused"), 30)
	end
	if not (is_text(answer.server) and is_text(answer.file) and is_text(answer.token)) then
		fail.outdated("download data")
	end
	local address = answer.server .. "/v2/" .. answer.file .. "?token=" .. url.encode(answer.token) .. "&download=true"
	if is_text(answer.name) then
		address ..= "&n=" .. url.encode(answer.name)
	end
	return { url = address, file_name = is_text(answer.name) and answer.name or nil }
end

function folder(link)
	if not link.folder then
		return nil
	end
	local site = site_of(link)
	local own = string.lower(link.folder)
	local address = site .. "/f/" .. own
	local page = open(address, true)
	local title = page:capture([[class="folder-title"[^>]*>\s*([^<]+?)\s*</h1>]])
		or page:capture([[>\s*([^<]*?)\s*</h\d+>\s*<div[^>]*>\s*<span[^>]*>\s*Created]])
		or page:capture([[property="og:title"\s+content="([^"]+)"]])
	local links = {}
	local seen = { [own] = true }
	-- A bound for a folder whose pages never end.
	for number = 1, 500 do
		local new = 0
		for _, id in page:capture_all([[downloadFile\('([a-zA-Z0-9]+)'\)]]) do
			if not seen[id] then
				seen[id] = true
				new += 1
				table.insert(links, site .. "/d/" .. id)
			end
		end
		for _, id in page:capture_all([[/f/([a-f0-9]{16})]]) do
			if not seen[id] then
				seen[id] = true
				new += 1
				table.insert(links, site .. "/f/" .. id)
			end
		end
		if new == 0 or not page:contains("page=" .. (number + 1)) then
			break
		end
		-- The site answers quick page turns with an error.
		wait(2)
		page = http.get(address .. "?page=" .. (number + 1))
	end
	if #links == 0 then
		-- An empty folder has nothing to download.
		fail.offline()
	end
	return { links = links, package = title and text.decode_entities(title) or nil }
end
