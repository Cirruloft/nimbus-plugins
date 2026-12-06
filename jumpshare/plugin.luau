-- jumpshare.com
--
-- Share page: the entry of the file names it and its size, and the page has the link.

local function share_page(link)
	local page = http.get(link.url)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

-- An attribute of the file's entry in the page.
local function shown(page, link, attribute)
	return page:capture([[(?i)<li[^>]*data-id="]] .. link.id .. [["[^>]*data-]] .. attribute .. [[="([^"]+)"]])
end

local function file_name(page, link)
	local name = shown(page, link, "gridname")
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

function check(link)
	local page = share_page(link)
	return { name = file_name(page, link), size = tonumber(shown(page, link, "size")) }
end

function resolve(link)
	local page = share_page(link)
	local file = page:capture([[(?i)"(https?://[^/"]+\.jumpshare\.com/download/[^"]+)"]]) or fail.outdated("link to the file")
	return { url = text.decode_entities(file), file_name = file_name(page, link), referer = page.url }
end
