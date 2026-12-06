-- top4top.io
--
-- The page of a file (in Arabic) shows its title and size and a form that leads to a second
-- page with the address of the file. The id of a link ends in the file's extension
-- (downloadf-<name>-<ext>.html), which the title leaves out.

local SITE = "https://top4top.io"
-- "We could not find the file".
local NOT_FOUND = "لم نتمكن من إيجاد الملف"
-- The title ends in "| download"; the size is in the row "file size".
local TITLE = [[class="title_page">([^<>"]+?)\s*\|\s*تحميل\s*</h1>]]
local SIZE = [[>\s*حجم الملف\s*</td>\s*<td class="tddata">([^<>"]+)</td>]]

local function open(link)
	local page = http.get(SITE .. "/downloadf-" .. string.lower(link.id) .. ".html")
	if page.status == 404 or page:contains(NOT_FOUND) then
		fail.offline()
	end
	return page
end

function check(link)
	local page = open(link)
	local name = nil
	local title = page:capture(TITLE)
	if title then
		local extension = string.match(string.lower(link.id), "%-(%w+)$") or "zip"
		name = string.match(text.decode_entities(title), "^%s*(.-)%s*$") .. "." .. extension
	end
	local size = page:capture(SIZE)
	return { name = name, size = size and text.size(size) }
end

function resolve(link)
	local page = open(link)
	local continue = form.matching(page, [[(?i)action="[^"]*/process/]]) or fail.outdated("download form")
	local ready = http.submit(continue)
	local address = ready:capture([[(https?://[^/"'<>]+/f_[^<>"']+)]]) or fail.outdated("download address")
	return { url = text.decode_entities(address) }
end
