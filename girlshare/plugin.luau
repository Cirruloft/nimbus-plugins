-- girlshare.ro
--
-- The file page has one of two forms: a newer one that carries the address of the file in
-- Base64, or an image button whose answer is the file (it wants the click position).

local function file_page(link)
	local page = http.get(link.url)
	if page.status == 404
		or page:matches([[<b>Acest fisier nu exista\.</b>|<title>GirlShare - Acest fisier nu exista\.</title>]])
	then
		fail.offline()
	end
	return page
end

local function shown(page)
	local name = page:capture([[title = "(.*?)";]]) or page:capture([[<title>GirlShare - Download (.*?)</title>]])
	local size = page:capture([[(?i)</H3>\s*<br>(.*?) , ]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name, size and text.size(size)
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = file_page(link)
	local name = shown(page)
	local newer = form.matching(page, [[(?i)action="[^"]*fpa/]])
	if newer then
		local file = text.base64_decode(newer:get("url") or "")
		if not file or not text.matches(file, [[^https?://]]) then
			fail.outdated("address of the file")
		end
		return { url = file, file_name = name }
	end
	local download = form.matching(page, "<form") or fail.outdated("download form")
	download:set("x", tostring(math.random(1, 100)))
	download:set("y", tostring(math.random(1, 25)))
	return { url = download.action, form = download:fields(), file_name = name }
end
