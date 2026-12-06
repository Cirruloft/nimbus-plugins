-- yourfilestore.com
--
-- The page of a file names it and remembers the visit: the file is then at /get/file for
-- the same session. The page does not tell the size.

local SITE = "https://yourfilestore.com"

local function open(link)
	local page = http.get(SITE .. "/download/" .. link.id .. "/" .. link.name .. ".html")
	if
		page.status == 404
		or page:matches(
			[[>\s*I cannot find what you|<h1>\s*Sorry!\s*</h1>|>\s*It looks like you got something wrong]]
		)
	then
		fail.offline()
	end
	local name = page:capture([[have requested\s*<strong>([^<]+)</strong>]])
	if name then
		name = string.gsub(text.decode_entities(name), "\\", "")
		name = string.match(name, "^%s*(.-)%s*$")
	end
	return name ~= "" and name or url.decode(link.name)
end

function check(link)
	return { name = open(link) }
end

function resolve(link)
	return { url = SITE .. "/get/file", file_name = open(link), max_connections = 1 }
end
