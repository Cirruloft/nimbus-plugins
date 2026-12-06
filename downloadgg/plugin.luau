-- download.gg
--
-- /file-<id> shows name and size (in French units: "Mo", "Go") and a form whose answer is the
-- file. A file that is still being checked shows the "analyz" page first.

local SITE = "https://download.gg"

local function file_page(link)
	local address = SITE .. "/file-" .. link.id
	local page = http.get(address)
	if page.status == 404 then
		fail.offline()
	end
	if string.find(page.url, "/analyz-", 1, true) then
		page = http.get(address)
		if page.status == 404 then
			fail.offline()
		end
	end
	return page
end

local function shown(page)
	local name = page:capture([[class="name">([^<>"]+)</div>]])
	local size = page:capture([[class="file-size">([^<>"]+)<]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	-- "12 Mo" is 12 MB.
	return name, size and text.size((string.gsub(size, "o", "b")))
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = file_page(link)
	local download = form.matching(page, [[(?i)action="[^"]*download/[^"]+"]]) or fail.outdated("download form")
	return { url = download.action, form = download:fields(), file_name = (shown(page)) }
end
