-- loadme.cc
--
-- File page (name, size) -> the link to the file is in the page, unless the uploader sells
-- the file.

local SITE = "https://loadme.cc"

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

local function shown(page, label)
	local value = page:capture([[(?i)]] .. label .. [[:?\s*</strong>([^<]+)</p>]])
	value = value and string.match(text.decode_entities(value), "^%s*(.-)%s*$")
	return value ~= "" and value or nil
end

function check(link)
	local page = file_page(link)
	local size = shown(page, "Size")
	return { name = shown(page, "File name"), size = size and text.size(size) or nil }
end

function resolve(link)
	local page = file_page(link)
	local path = page:capture([[(/download/[a-f0-9]{20})]])
	if not path then
		local sold = page:matches([[(?i)File price:\s*<b>\d+ USD</b>|Get access to this file for only\s*<b>\d+ USD|Price:\s*</strong>\s*\d+ USD]])
			or page:matches([[(?i)>\s*This file is available only for|>[^<]*This file is a part of a bundle]])
		if sold then
			fail.premium_required()
		end
		fail.outdated("link to the file")
	end
	return { url = SITE .. path, file_name = shown(page, "File name"), referer = page.url }
end
