-- mediafire.com
--
-- File:    API file/get_info (name, size) -> download page -> link of the download button
-- Folder:  API folder/get_content, files and sub folders, page by page

local SITE = "https://www.mediafire.com"
local API = SITE .. "/api/1.5"

-- Sub folders deeper than this are left out.
local MAX_DEPTH = 5

-- API error codes for keys that do not exist (any more).
local UNKNOWN_KEY = { [110] = true, [111] = true, [112] = true, [113] = true }

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9]+$]]) then
		fail.outdated(what)
	end
	return value
end

-- The `response` object of an API call.
local function api(path)
	local page = http.get(API .. path .. "&response_format=json")
	local answer = page:json()
	local response = type(answer) == "table" and answer.response
	if type(response) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if response.result ~= "Success" then
		if UNKNOWN_KEY[tonumber(response.error) or 0] then
			fail.offline()
		end
		fail.unavailable("MediaFire: " .. tostring(response.message or "API error"), 30)
	end
	return response
end

local function info(link)
	local response = api("/file/get_info.php?quick_key=" .. token(link.key, "file key"))
	return response.file_info or fail.outdated("file info")
end

function check(link)
	if link.folder then
		return nil
	end
	local file = info(link)
	return { name = file.filename, size = tonumber(file.size) }
end

-- The file URL on the download page: the link of the download button, which newer pages
-- write base64-encoded into `data-scrambled-url`.
local function file_url(page)
	local scrambled = page:capture([[data-scrambled-url="([A-Za-z0-9+/=]+)"]])
	local decoded = scrambled and text.base64_decode(scrambled)
	if decoded and string.match(decoded, "^https?://") then
		return decoded
	end
	return page:capture([[href="(https?://download[0-9]*\.mediafire\.com/[^"]+)"]])
end

function resolve(link, ctx)
	local file = info(link)
	if file.password_protected == "yes" then
		fail.unavailable("the file is protected with a password", 24 * 60)
	end
	local page = http.get(SITE .. "/file/" .. link.key .. "/file")
	if string.find(page.url, "error.php", 1, true) then
		fail.offline()
	end
	errors.check(page)
	local url = file_url(page) or fail.outdated("link of the download button")
	return { url = url, file_name = file.filename }
end

function folder(link)
	if not link.folder then
		return nil
	end
	local links = {}
	local function walk(key, depth)
		for _, kind in { "files", "folders" } do
			local chunk = 1
			while true do
				local response = api(
					"/folder/get_content.php?folder_key="
						.. token(key, "folder key")
						.. "&content_type="
						.. kind
						.. "&chunk="
						.. chunk
						.. "&chunk_size=1000"
				)
				local content = response.folder_content or fail.outdated("folder content")
				for _, entry in content[kind] or {} do
					if kind == "files" and type(entry.quickkey) == "string" then
						table.insert(links, SITE .. "/file/" .. token(entry.quickkey, "file key") .. "/file")
					elseif kind == "folders" and depth < MAX_DEPTH and type(entry.folderkey) == "string" then
						walk(entry.folderkey, depth + 1)
					end
				end
				if content.more_chunks ~= "yes" then
					break
				end
				chunk += 1
			end
		end
	end
	walk(link.folder, 1)
	return links
end
