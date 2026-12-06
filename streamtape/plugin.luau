-- streamtape.com
--
-- Video page (title, size) -> the page holds the parameters of the video's address; a script
-- of the page replaces the token in them, and so does this plugin.

local SITE = "https://streamtape.com"

local function video_page(link)
	local page = http.get(SITE .. "/v/" .. link.id)
	if page.status == 404 or page.status == 500 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function file_name(page)
	local title = page:capture([[(?i)"showtitle":"([^"]+)]])
	if title then
		title = json.decode('"' .. title .. '"') or title
	else
		title = page:capture([[(?i)name="og:title" content="([^<>"]+)"]])
		title = title and text.decode_entities(title)
	end
	title = title and string.match(title, "^%s*(.-)%s*$")
	if not title or title == "" then
		return nil
	end
	return text.matches(title, [[(?i)\.(?:mp4|mkv|avi|webm|mov|wmv|flv|m4v)$]]) and title or title .. ".mp4"
end

function check(link)
	local page = video_page(link)
	local size = page:capture([[(?i)<p class="subheading">([^<>"]+)</p>]])
	return { name = file_name(page), size = size and text.size(size) or nil }
end

function resolve(link)
	local page = video_page(link)
	local query = page:capture([=[(?i)(id=[^"'&]*&expires=\d+&ip=[^"'&]*&token=[^"'&]*?)['"<]]=])
		or fail.outdated("address of the video")
	query = text.decode_entities(query)
	local token = page:capture([[(?i)document\.getElementById[^<]*&token=([A-Z0-9_-]+)]])
	if token then
		query = text.replace(query, [[token=[^&]*]], "token=" .. token)
	end
	return { url = SITE .. "/get_video?" .. query .. "&stream=1", file_name = file_name(page), referer = page.url }
end
