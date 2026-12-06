-- upload.ee
--
-- File page in English (name, size) -> the link to the file is in the page.

local SITE = "https://www.upload.ee"

local function file_page(link)
	local page = http.request({
		url = SITE .. "/files/" .. link.id .. "/" .. link.name .. ".html",
		headers = { Cookie = "lng=eng" },
	})
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function file_name(page, link)
	local name = page:capture([[(?i)File: <b>(.*?)</b>]])
		or page:capture([[(?i)<title>UPLOAD\.EE\s+-\s+(?:Download)?\s*(.*?)\s*-\s*Download\s*</title>]])
	return name and text.decode_entities(name) or url.decode(link.name)
end

function check(link)
	local page = file_page(link)
	local size = page:capture([[(?i)Size: (.*?)<br />]])
	return { name = file_name(page, link), size = size and text.size((string.gsub(size, ",", ""))) or nil }
end

function resolve(link)
	local page = file_page(link)
	local file = page:capture([[(?i)"(https?://[\w.-]+upload\.ee/download/]] .. link.id .. [[/\w+/[^"> ]+)"]])
		or fail.outdated("link to the file")
	return { url = file, file_name = file_name(page, link) }
end
