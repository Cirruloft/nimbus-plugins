-- box.com
--
-- A shared link (/s/<name>) is one file or a folder. The page of a folder carries its items
-- as JSON (`Box.postStreamData`), page by page; files are linked as /s/<name>/file/<id> and
-- folders inside as /s/<name>/folder/<id>.
-- A file is read through the API the site's own preview uses: the page hands out a request
-- token, which buys a read token for the file; with it the API tells name, size and SHA-1
-- and, where the owner allows downloads, the address of the file.
-- A protected link shows a password form first.

local APP = "https://app.box.com"
local API = "https://api.box.com/2.0/files/"
local PASSWORD_TRIES = 3
local MAX_PAGES = 200

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function id_text(value)
	if type(value) == "number" then
		return string.format("%.0f", value)
	end
	return is_text(value) and text.matches(value, [[^\d+$]]) and value or nil
end

local function shared_name(link)
	return string.lower(link.shared)
end

local function get(address)
	return http.request({ url = address, headers = { ["Accept-Language"] = "en-gb, en;q=0.8" } })
end

local function is_locked(page)
	return (page:contains("passwordRequired") or page:contains("incorrectPassword"))
		and page:matches([["status"\s*:\s*403]])
end

local function gone(page)
	if page.status == 404 or url.path(page.url) == "/freeshare" then
		fail.offline()
	end
	errors.check(page)
end

-- The page of the shared link, opened with the password where it has one. Without `may_ask`
-- a protected link gives nil.
local function unlock(link, may_ask)
	local address = APP .. "/s/" .. shared_name(link)
	local page = get(address)
	local tries = 0
	while is_locked(page) do
		if not may_ask then
			return nil
		end
		if tries == PASSWORD_TRIES then
			fail.password_required()
		end
		page = http.request({
			url = address,
			method = "POST",
			headers = { ["Accept-Language"] = "en-gb, en;q=0.8" },
			form = { password = ask.password(address, { wrong = tries > 0 }) },
		})
		tries += 1
	end
	gone(page)
	return page
end

-- The data a page was drawn from.
local function stream_data(page)
	local raw = page:capture([[(?s)<script[^>]*>\s*Box\.postStreamData\s*=\s*(\{.*?\});\s*</script>]])
	local data = raw and json.decode(raw)
	if type(data) ~= "table" then
		fail.outdated("page data")
	end
	return data
end

local function api(id, fields, token, shared, client)
	return http.request({
		url = API .. id .. "?fields=" .. fields,
		headers = {
			Authorization = "Bearer " .. token,
			BoxApi = "shared_link=" .. APP .. "/s/" .. shared,
			["X-Box-Client-Name"] = client,
			Origin = APP,
		},
	})
end

-- The API's description of the file and the token that reads it; nil for a protected link
-- without `may_ask`.
local function file_info(link, may_ask)
	local shared = shared_name(link)
	local page = unlock(link, may_ask)
	if not page then
		return nil
	end
	local request_token = page:capture([[Box\.config\.requestToken\s*=\s*'([^']+)']])
		or page:capture([[requestToken"\s*:\s*"([^"]+)"]])
		or fail.outdated("request token")
	gone(get(APP .. "/s/" .. shared .. "/file/" .. link.file))
	local tokens = http.request({
		url = APP .. "/app-api/enduserapp/elements/tokens",
		method = "POST",
		headers = {
			["Request-Token"] = request_token,
			["X-Request-Token"] = request_token,
			["X-Box-EndUser-API"] = "sharedName=" .. shared,
			["X-Box-Client-Name"] = "box_preview_client",
			["X-Box-Client-Version"] = "development",
		},
		json = { fileIDs = { "file_" .. link.file } },
	}):json()
	local entry = type(tokens) == "table" and tokens["file_" .. link.file]
	local token = type(entry) == "table" and entry.read
	if not is_text(token) then
		fail.outdated("read token")
	end
	local answer = api(link.file, "permissions,sha1,name,size", token, shared, "ContentPreview")
	if answer.status == 404 then
		fail.offline()
	end
	local info = answer:json()
	if type(info) ~= "table" or not is_text(info.name) then
		fail.unexpected_status(answer.status)
	end
	return info, token
end

function check(link)
	if not link.file then
		return nil
	end
	local info = file_info(link, false)
	if not info then
		-- A protected link tells nothing before its password is typed.
		return {}
	end
	local sha1 = is_text(info.sha1) and text.matches(info.sha1, [[^[0-9a-fA-F]{40}$]]) and info.sha1
	return { name = info.name, size = tonumber(info.size), checksum = sha1 and ("sha1:" .. string.lower(sha1)) or nil }
end

function resolve(link)
	if not link.file then
		fail.outdated("a folder is not a file")
	end
	local info, token = file_info(link, true)
	local permissions = type(info.permissions) == "table" and info.permissions or {}
	if permissions.can_download ~= true then
		fail.unavailable("Box: the owner has turned off downloads of this file", 24 * 60)
	end
	local answer = api(link.file, "download_url", token, shared_name(link), "box-content-preview")
	if answer.status == 403 then
		fail.account_required()
	end
	local data = answer:json()
	local address = type(data) == "table" and data.download_url
	if not is_text(address) then
		fail.outdated("download address")
	end
	return { url = address, file_name = info.name }
end

function folder(link)
	if link.file then
		return nil
	end
	local shared = shared_name(link)
	local base = APP .. "/s/" .. shared
	local page = unlock(link, true)
	local address = base
	if link.folder then
		address = base .. "/folder/" .. link.folder
		page = get(address)
		gone(page)
	end
	local links, seen, package = {}, {}, nil
	for number = 1, MAX_PAGES do
		local data = stream_data(page)
		local item = data["/app-api/enduserapp/shared-item"]
		if type(item) == "table" and item.itemType == "file" then
			local id = id_text(item.itemID) or fail.outdated("file id")
			return { base .. "/file/" .. id }
		end
		local listing = data["/app-api/enduserapp/shared-folder"]
		if type(listing) ~= "table" or type(listing.items) ~= "table" then
			fail.outdated("folder listing")
		end
		package = package or (is_text(listing.currentFolderName) and listing.currentFolderName or nil)
		local new = 0
		for _, entry in listing.items do
			local id = type(entry) == "table" and id_text(entry.id)
			if id and not seen[id] then
				seen[id] = true
				new += 1
				table.insert(links, base .. (entry.type == "file" and "/file/" or "/folder/") .. id)
			end
		end
		local current = tonumber(listing.pageNumber) or number
		if new == 0 or current >= (tonumber(listing.pageCount) or 1) then
			break
		end
		page = get(address .. "?page=" .. string.format("%.0f", current + 1))
		gone(page)
	end
	return { links = links, package = package }
end
