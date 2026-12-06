-- f2h.io (File2Host)
--
-- The page of a file names it and its size; a form ("thanks") leads to a page with the
-- address of the file. Older links (f2h.co.il) are the same files on the new domain.

local SITE = "https://f2h.io"

local function open(link)
	local page = http.get(SITE .. "/" .. string.lower(link.id))
	-- A file that is gone sends the visitor to the front page.
	if page.status == 404 or page:matches([[(?i)HTTP-EQUIV="Refresh"]]) or not page:contains('class="fa fa-download"') then
		fail.offline()
	end
	return page
end

function check(link)
	local page = open(link)
	local found = page:captures(
		[[<div itemprop="name">\s*([^<>"]*?)\s*</div>\s*<font dir="ltr"><br>\s*\(([^<>"]*?)\)\s*</font>]]
	)
	local name = found and found[1] or page:capture([[itemprop="name">\s*([^<>"]+?)\s*<]])
	local size = found and found[2]
		or page:capture([[itemprop="contentSize" content="([^<>"]+)"]])
		or page:capture([[</strong></h4>\s*<span>\( ([^<>"']+) \)</span>]])
	return { name = name and text.decode_entities(name) or nil, size = size and text.size(size) }
end

function resolve(link)
	local page = open(link)
	local thanks = form.matching(page, [[(?i)action="[^"]*/thanks/]]) or form.matching(page, "<form")
	if thanks then
		page = http.submit(thanks)
	end
	local address = page:capture([['((?:(?:https?:)?//[^/'"]+)?/files/[a-z0-9]+\|[^<>"']+)']])
		or page:capture([["((?:(?:https?:)?//[^/'"]+)?/files/[a-z0-9]+\|[^<>"']+)"]])
		or fail.outdated("download address")
	return { url = page:join(address) or fail.outdated("download address") }
end
