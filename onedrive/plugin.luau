-- OneDrive (personal accounts)
--
-- A shared link names a drive (`cid`), an item (`resid` or `id`) and, for links that anyone
-- may open, an `authkey`. Short links (1drv.ms) redirect to such a link. The OneDrive API
-- describes the item: a file comes with its size, hashes and a download address, a folder
-- lists its children page by page. Files and folders inside a folder are linked the same
-- way as the folder itself, with their own item id.
--
-- Links of OneDrive for Business (SharePoint) are another service and are not supported.

local SITE = "https://onedrive.live.com"
local API = "https://api.onedrive.com/v1.0/drives/"
local MAX_PAGES = 100

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

-- The drive, item and key a link address names, or nil.
local function ids_in(address)
	local cid = url.query(address, "cid")
	local item = url.query(address, "resid") or url.query(address, "id")
	if not is_text(item) then
		item = text.capture(address, [[(?i)[?&]id=([A-Z0-9]+(?:!|%21)\d+)]])
	end
	if is_text(item) then
		item = string.upper(text.replace(item, "(?i)%21", "!"))
	end
	if not is_text(cid) and is_text(item) then
		-- An item id starts with the id of its drive.
		cid = string.match(item, "^([A-F0-9]+)!")
	end
	if not is_text(cid) or not is_text(item) then
		return nil
	end
	if not text.matches(cid, [[^[A-Fa-f0-9]+$]]) or not text.matches(item, [[^[A-Z0-9]+![0-9]+$]]) then
		return nil
	end
	local key = url.query(address, "authkey")
	return { cid = string.lower(cid), item = item, key = is_text(key) and key or nil }
end

-- The ids of the link; a short link is followed to the link it stands for.
local function ids_of(link)
	local ids = ids_in(link.url)
	if ids then
		return ids
	end
	local page = http.get(link.url)
	if page.status == 404 then
		fail.offline()
	end
	return ids_in(page.url) or fail.offline()
end

local function call(address)
	local page = http.request({ url = address, headers = { Origin = SITE, Referer = SITE .. "/" } })
	if page.status == 404 then
		fail.offline()
	end
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if type(answer.error) == "table" then
		-- Deleted, or not shared (any more).
		fail.offline()
	end
	return answer
end

local function key_query(ids, first)
	if not ids.key then
		return ""
	end
	return (first and "?" or "&") .. "authkey=" .. url.encode(ids.key)
end

local function item_of(ids)
	return call(API .. ids.cid .. "/items/" .. url.encode(ids.item) .. key_query(ids, true))
end

local function link_to(ids, item)
	local address = SITE .. "/?cid=" .. string.upper(ids.cid) .. "&id=" .. url.encode(item)
	if ids.key then
		address ..= "&authkey=" .. url.encode(ids.key)
	end
	return address
end

-- The hash of a file as Nimbus checks it: the API names SHA-256 and SHA-1 in Base16.
local function checksum_of(item)
	local hashes = type(item.file) == "table" and type(item.file.hashes) == "table" and item.file.hashes or {}
	if is_text(hashes.sha256Hash) and text.matches(hashes.sha256Hash, [[^[0-9A-Fa-f]{64}$]]) then
		return "sha256:" .. string.lower(hashes.sha256Hash)
	elseif is_text(hashes.sha1Hash) and text.matches(hashes.sha1Hash, [[^[0-9A-Fa-f]{40}$]]) then
		return "sha1:" .. string.lower(hashes.sha1Hash)
	end
	return nil
end

function check(link)
	local item = item_of(ids_of(link))
	if type(item.folder) == "table" then
		return nil
	end
	return { name = is_text(item.name) and item.name or nil, size = tonumber(item.size), checksum = checksum_of(item) }
end

function resolve(link)
	local item = item_of(ids_of(link))
	if type(item.folder) == "table" then
		fail.outdated("a folder is not a file")
	end
	local address = item["@content.downloadUrl"]
	if not is_text(address) then
		-- The owner shares the file with logged-in people only.
		fail.account_required()
	end
	return { url = address, file_name = is_text(item.name) and item.name or nil, checksum = checksum_of(item) }
end

function folder(link)
	local ids = ids_of(link)
	local item = item_of(ids)
	if type(item.folder) ~= "table" then
		return nil
	end
	local links, seen = {}, {}
	local address = API .. ids.cid .. "/items/" .. url.encode(ids.item) .. "/children?%24top=100" .. key_query(ids, false)
	for _ = 1, MAX_PAGES do
		local answer = call(address)
		local new = 0
		for _, child in type(answer.value) == "table" and answer.value or {} do
			local id = type(child) == "table" and child.id
			if is_text(id) and not seen[id] then
				seen[id] = true
				new += 1
				table.insert(links, link_to(ids, string.upper(id)))
			end
		end
		address = answer["@odata.nextLink"]
		if new == 0 or not is_text(address) then
			break
		end
	end
	return { links = links, package = is_text(item.name) and item.name or nil }
end
