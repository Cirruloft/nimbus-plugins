-- qiwi.gg
--
-- File page (name, size) -> a script of the page names the server; the file's address is the
-- server, the file's id and the extension of its name.

local SITE = "https://qiwi.gg"
-- The server the files have been on, where the script does not name one.
local SERVER = "https://spyderrock.com/"

local function file_page(link)
	local page = http.get(SITE .. "/file/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[(?i)<h1 class="page_TextHeading[^"]*"[^>]*>([^<]+)</h1>]])
		or page:capture([[(?i)<meta property="og:title" content="([^"]+)"]])
	if not name then
		return nil
	end
	name = string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	name = text.replace(name, [[(?i) \x{2022} Download$]], "")
	return name ~= "" and name or nil
end

function check(link)
	local page = file_page(link)
	local size = page:capture([[(?i)>\s*Download (?:\([^0-9]*)?(\d+\.[0-9]{1,2} [A-Za-z]{2,5})]])
	return { name = file_name(page), size = size and text.size(size) or nil }
end

function resolve(link)
	local page = file_page(link)
	local name = file_name(page) or fail.outdated("file name")
	local server
	local script = page:capture([[(/page-[a-f0-9]{16}\.js)]])
	if script then
		local code = http.get(SITE .. "/_next/static/chunks/app/file/%5Bslug%5D" .. script)
		server = code:capture([[(?i)"(https?://[^/"]+/)"\.concat\([^)]*?,"\."\)]])
	end
	local extension = string.match(name, "%.([%w]+)$")
	local file = (server or SERVER) .. link.id .. "." .. (extension or url.encode(name))
	return { url = file, file_name = name, referer = page.url }
end
