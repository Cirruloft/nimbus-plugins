-- bigshare.io
--
-- Video page: the title names the file and the player's settings its address.

local SITE = "https://bigshare.io"

local function video_page(link)
	local page = http.get(SITE .. "/watch/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[(?i)<title>([^<]+\.mp4) watch on [^<]*</title>]])
		or page:capture([[(?i)"https?://[^/"]+/thumbnails/([^"]+\.mp4)\.jpg]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

function check(link)
	return { name = file_name(video_page(link)) }
end

function resolve(link)
	local page = video_page(link)
	local file = page:capture([=[(?i)url:\s*'(https?://[^"']+\.mp4)']=]) or fail.outdated("address of the video")
	return { url = file, file_name = file_name(page), referer = page.url }
end
