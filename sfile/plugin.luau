-- sfile.mobi
--
-- The page of a file names it and its size and links a second page, which carries the
-- address of the file and a key to add to it.

local SITE = "https://sfile.mobi"

local function open(link)
	local page = http.get(SITE .. "/" .. link.id)
	-- Any other page of the site has no download of this id.
	if page.status == 404 or not page:contains("/download/" .. link.id) then
		fail.offline()
	end
	return page
end

function check(link)
	local page = open(link)
	local name = page:capture([[title\s*:\s*'Download ([^<>"']+)']])
		or page:capture([[property="og:title" content="([^<>"]+)"]])
	if name then
		name = string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	end
	local size = page:capture([[>\s*Download File\s*\(([^<>"]+)\)<]])
	return { name = name, size = size and text.size(size) }
end

function resolve(link)
	local page = open(link)
	local before = page:capture("(/download/" .. link.id .. [=[[^"]+)]=]) or fail.outdated("download page")
	local ready = http.get(page:join(text.decode_entities(before)))
	local address = ready:capture([[(/download/\d+/[^"]+)]]) or fail.outdated("download address")
	address = text.decode_entities(address)
	local key = ready:capture([['&k='\+'([a-f0-9]+)']])
	if key then
		address ..= "&k=" .. key
	end
	return { url = ready:join(address) or fail.outdated("download address") }
end
