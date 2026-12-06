-- megawrzuta.pl
--
-- An upload ("wrzuta") holds one or more files. The page lists them; its form is answered
-- with the file, or with all files as one ZIP archive.

local function upload_page(link)
	local page = http.get(link.url)
	if page.status == 404
		or page:contains('class="title-download-bold wow fadeIn"')
		or page:matches([[>\s*Wrzuta, której szukasz, wygasła lub została usunięta]])
	then
		fail.offline()
	end
	return page
end

local function trimmed(value)
	value = value and string.match(text.decode_entities(value), "^%s*(.-)%s*$")
	return value ~= "" and value or nil
end

local function shown(link, page)
	local count = tonumber((page:capture([[<span>(\d+)</span>\s*pliki]]))) or 1
	if count == 0 then
		-- An upload without files.
		fail.offline()
	end
	local title = trimmed(page:capture([[<h1 class="h3">Pobierz - ([^<]+)</h1>]]))
	local name
	if count == 1 then
		name = trimmed(page:capture([[<span class="ml-2"[^>]*>([^<]+)</span>]])) or title
	elseif title then
		name = text.matches(title, [[(?i)\.zip$]]) and title or title .. ".zip"
	else
		name = link.id .. ".zip"
	end
	local size = page:capture([[<span class="text-muted"[^>]*>(\d+[^<]+)</span>]])
	return name, size and text.size(size)
end

function check(link)
	local name, size = shown(link, upload_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = upload_page(link)
	local download = form.matching(page, "<form") or fail.outdated("download form")
	return { url = download.action, form = download:fields(), file_name = (shown(link, page)) }
end
