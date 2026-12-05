-- x.com (Twitter)
--
-- Embedded posts load cdn.syndication.twimg.com/tweet-result?id=<id>: text, author and
-- mediaDetails. Videos and GIFs list MP4 variants by bitrate; photos have media_url_https.
-- A post with several media is a folder of links .../status/<id>/video/<n>.

local function post(link)
	if not text.matches(link.id, [[^\d+$]]) then
		fail.outdated("post id")
	end
	local page = http.get("https://cdn.syndication.twimg.com/tweet-result?id=" .. link.id .. "&token=0")
	if page.status == 404 then
		fail.offline()
	end
	local result = page:json()
	if type(result) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if result.__typename == "TweetTombstone" or result.__typename == "TweetUnavailable" then
		fail.offline()
	end
	return result
end

local function media_of(result)
	local media = result.mediaDetails
	if type(media) ~= "table" or #media == 0 then
		fail.offline()
	end
	return media
end

-- The URL of one media item: the MP4 with the highest bitrate, or the original photo.
local function file_of(item)
	if item.type == "photo" and type(item.media_url_https) == "string" then
		return item.media_url_https .. "?name=orig", "jpg"
	end
	local best, rate = nil, -1
	local variants = type(item.video_info) == "table" and item.video_info.variants or {}
	for _, variant in ipairs(variants) do
		local bitrate = tonumber(variant.bitrate) or 0
		if variant.content_type == "video/mp4" and bitrate > rate then
			best, rate = variant.url, bitrate
		end
	end
	if not best then
		fail.outdated("MP4 variant of the video")
	end
	return best, "mp4"
end

local function chosen(link, media)
	local index = tonumber(link.index) or 1
	return media[index] or fail.offline(), index
end

function check(link)
	local result = post(link)
	local _, index = chosen(link, media_of(result))
	local user = type(result.user) == "table" and result.user.screen_name or link.user
	local media = media_of(result)
	local _, extension = file_of(media[index])
	local suffix = #media > 1 and (" " .. index) or ""
	return { name = user .. " " .. link.id .. suffix .. "." .. extension }
end

function resolve(link, ctx)
	local result = post(link)
	local media = media_of(result)
	local item, index = chosen(link, media)
	local file, extension = file_of(item)
	local user = type(result.user) == "table" and result.user.screen_name or link.user
	local suffix = #media > 1 and (" " .. index) or ""
	return { url = file, file_name = user .. " " .. link.id .. suffix .. "." .. extension }
end

function folder(link)
	if link.index then
		return nil
	end
	local media = media_of(post(link))
	if #media < 2 then
		return nil
	end
	local links = {}
	for index = 1, #media do
		table.insert(links, "https://x.com/" .. link.user .. "/status/" .. link.id .. "/video/" .. index)
	end
	return links
end
