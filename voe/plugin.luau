-- voe.sx and its mirror domains
--
-- The page of a video (`/<id>`, which a script may send on to the mirror in use) carries the
-- setup of its player as an encoded text: letters turned by 13 places, marker texts mixed in,
-- Base64, every character shifted by 3, reversed, Base64 again. Behind it is JSON with the
-- video file (`direct_access_url`) and the HLS stream (`source`). Older pages name the
-- streams as 'mp4' and 'hls' in a script.

local TITLE_END = [[(?i)\s*-\s*VOE\s*\|\s*Content\s*Delivery\s*Network\s*\(CDN\)\s*(?:&|&amp;)\s*Video\s*Cloud\s*$]]
local MARKERS = [=[=\s*(\[\s*(?:'[^']{2,}'\s*,?){5,8}\])\s*,]=]

local function video_page(link)
	local origin = text.capture(link.url, [[^(https?://[^/]+)]])
	local page = http.get(origin .. "/" .. link.id)
	-- The site moves between its domains with a script.
	for _ = 1, 3 do
		local target = page:capture([[else \{\s*window\.location\.href = '(https?://[^"']+)';]])
		if not target then
			break
		end
		page = http.get((string.gsub(target, "/download$", "")))
	end
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function title(page, link)
	local name = page:capture([[class="player-title"[^>]*>([^<]+)]])
		or page:capture([[name="og:title" content="([^"]+)]])
		or page:capture([[<title>([^<]+)</title>]])
	name = name and text.replace(text.decode_entities(name), TITLE_END, "")
	name = name and string.gsub(name, "^%s+", ""):gsub("%s+$", "") or ""
	if name == "" then
		name = link.id
	end
	if not text.matches(name, [[(?i)\.(?:mp4|mkv|avi|mov|webm|m4v)$]]) then
		name ..= ".mp4"
	end
	return name
end

local function without(value, marker)
	local parts, from = {}, 1
	while true do
		local first, last = string.find(value, marker, from, true)
		if not first then
			break
		end
		table.insert(parts, string.sub(value, from, first - 1))
		from = last + 1
	end
	table.insert(parts, string.sub(value, from))
	return table.concat(parts)
end

-- The player setup behind the encoded text of a page, or `nil`.
local function setup(page)
	local encoded = page:capture([[<script[^>]*type\s*=\s*"application/json\s*"[^>]*>\s*\[\s*"(.*?)"]])
		or page:capture([[MKGMa\s*=\s*"(.*?)"]])
	if not encoded then
		return nil
	end
	local markers = page:capture(MARKERS)
	if not markers then
		local loader = page:capture([[<script[^>]*src\s*=\s*"(/js/loader[^"]*)"]])
		markers = loader and http.get(page:join(loader)):capture(MARKERS)
	end
	local turned = string.gsub(encoded, "%a", function(letter)
		local code = string.byte(letter)
		local first = code >= 97 and 97 or 65
		return string.char((code - first + 13) % 26 + first)
	end)
	for _, marker in ipairs(text.capture_all(markers or "", [['([^']+)']])) do
		turned = without(turned, marker)
	end
	local shifted = text.base64_decode(without(turned, "_"))
	if not shifted then
		return nil
	end
	local reversed = string.reverse((string.gsub(shifted, ".", function(character)
		return string.char((string.byte(character) - 3) % 256)
	end)))
	local decoded = text.base64_decode(reversed)
	local result = decoded and json.decode(decoded)
	return type(result) == "table" and result or nil
end

-- The video of a page: its address and whether it is an HLS playlist.
local function video(page)
	local player = setup(page)
	if player then
		if type(player.direct_access_url) == "string" and player.direct_access_url ~= "" then
			return player.direct_access_url, false
		end
		local stream = player.file or player.source
		if type(stream) == "string" and stream ~= "" then
			return stream, text.matches(stream, [[(?i)\.m3u8]])
		end
	end
	local file = page:capture([=[(?i)["']mp4["']\s*:\s*["'](https?://[^"']+)]=])
	if file then
		return file, false
	end
	local stream = page:capture([=[(?i)["']hls["']\s*:\s*["'](https?://[^"']+)]=])
		or page:capture([[(?i)"(https?://[^/]+/engine/hls[^"]+)]])
	if not stream then
		local hidden = page:capture([=[(?i)["']hls["']\s*:\s*["'](aHR0[^"']+)]=])
		stream = hidden and text.base64_decode(hidden)
	end
	if stream then
		return stream, true
	end
	return nil
end

function check(link)
	return { name = title(video_page(link), link) }
end

function resolve(link, ctx)
	local page = video_page(link)
	local address, playlist = video(page)
	if not address then
		if page:matches([[>\s*This video can be watched as embed only]]) then
			fail.unavailable("VOE: this video can only be watched on other sites", 24 * 60)
		end
		fail.outdated("player setup")
	end
	return { url = address, file_name = title(page, link), referer = page.url, stream = playlist and "hls" or nil }
end
