-- sendvid.com
--
-- The status request tells whether the video exists; the video page has its title and the
-- source of the player.

local SITE = "https://sendvid.com"

local function video_page(link)
	local status = http.get(SITE .. "/api/v1/videos/" .. link.id .. "/status.json")
	if status.status == 404 then
		fail.offline()
	end
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	return page
end

local function file_name(page, link)
	local title = page:capture([[(?i)name="twitter:title" content="([^<>"]*?)"]])
		or page:capture([[(?i)name="og:title" content="([^<>"]*?)"]])
	title = title and string.match(text.decode_entities(title), "^%s*(.-)%s*$")
	return (title and title ~= "" and title or link.id) .. ".mp4"
end

function check(link)
	return { name = file_name(video_page(link), link) }
end

function resolve(link)
	local page = video_page(link)
	local source = page:capture([[(?i)<source src="([^<>"]*?)"]]) or fail.outdated("source of the video")
	source = text.decode_entities(source)
	if string.sub(source, 1, 2) == "//" then
		source = "https:" .. source
	end
	local stream = string.find(source, ".m3u8", 1, true) and "hls" or nil
	return { url = page:join(source), stream = stream, file_name = file_name(page, link), referer = page.url }
end
