-- getshared.com
--
-- An upload is one or more files, which the site hands out as a single ZIP archive: the
-- answer to the page's download form. Uploads with a password show the password form first.

local PASSWORD_TRIES = 3

local function upload_page(link)
	local page = http.get(link.url)
	if page.status == 404 or page:matches([[>\s*Upload not found]]) then
		fail.offline()
	end
	return page
end

local function password_form(page)
	return form.matching(page, [[(?i)action="[^"]*handler/password]])
end

-- Name and size of the archive: an upload of one file is named after it.
local function shown(link, page)
	local name = "file-" .. link.id .. ".zip"
	if page:capture([[id="stats-total"[^>]*>(\d+)<]]) == "1" then
		local first = page:capture([[class="name"[^>]*>([^<]+)<]])
		first = first and string.match(text.decode_entities(first), "^%s*(.-)%s*$")
		if first and first ~= "" then
			name = (string.match(first, "^(.+)%.[^.]+$") or first) .. ".zip"
		end
	end
	local size = page:capture([[>([^<]+)</b>\s*<br>\s*Total size]])
	return name, size and text.size(size)
end

function check(link)
	local name, size = shown(link, upload_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = upload_page(link)
	local tries = 0
	local entry = password_form(page)
	while entry do
		if tries == PASSWORD_TRIES then
			fail.password_required()
		end
		entry:set("password", ask.password(link.url, { wrong = tries > 0 }))
		tries += 1
		page = http.submit(entry)
		entry = password_form(page)
		if not entry and page:contains('"Invalid password') then
			page = upload_page(link)
			entry = password_form(page) or fail.outdated("password form")
		end
	end
	local download = form.matching(page, [[(?i)action="[^"]*handler/download]]) or fail.outdated("download form")
	return { url = download.action, form = download:fields(), file_name = (shown(link, page)) }
end
