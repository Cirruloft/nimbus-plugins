-- anonfilesnew.com and filefa.st (anonymfile.com, anonfiles.me)
--
-- Two sites of the same kind: an API tells the name and size of a file, the page of the file
-- carries the address of the download. The id of a file has upper-case letters, which tells
-- it from the sites' own pages.

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function api_of(link)
	if string.lower(link.host) == "anonfilesnew.com" then
		return "https://api.anonfilesnew.com/v3"
	end
	return "https://filefa.st/api/v1"
end

local function known(link)
	-- A page of the site, not a file.
	if string.lower(link.id) == link.id then
		fail.offline()
	end
end

-- A text of a script inside a script: quotes and slashes are escaped.
local function unescaped(raw)
	local plain = string.gsub(raw, "\\+([\"/])", "%1")
	return json.decode('"' .. string.gsub(plain, '"', '\\"') .. '"') or plain
end

function check(link)
	known(link)
	local page = http.get(api_of(link) .. "/file/" .. link.id .. "/info")
	if page.status == 404 then
		fail.offline()
	end
	local answer = page:json()
	local data = type(answer) == "table" and answer.data
	local file = type(data) == "table" and data.file
	local metadata = type(file) == "table" and file.metadata
	if type(metadata) ~= "table" then
		fail.unexpected_status(page.status)
	end
	local size = type(metadata.size) == "table" and tonumber(metadata.size.bytes)
	return { name = is_text(metadata.name) and metadata.name or nil, size = size or nil }
end

function resolve(link)
	known(link)
	local page = http.get(link.url)
	if
		page.status == 404
		or page.status == 410
		or page:matches(
			[[<title>\s*File Not Found|>\s*Sorry, File does not exist on this server|>\s*Requested file might be deleted]]
		)
	then
		fail.offline()
	end
	local address = page:capture([["(https[^"]+)"\s*download\s*=\s*]])
	if address then
		address = text.decode_entities(address)
	else
		address = page:capture([[(/f/[a-f0-9-]+)]])
		address = address and page:join(address)
	end
	if not address then
		local raw = page:capture([[fileUrl\\?"\s*:\s*\\?"(.*?)\\?"\s*,]])
		address = raw and unescaped(raw)
	end
	if not is_text(address) then
		fail.outdated("download address")
	end
	return { url = address, max_connections = 1 }
end
