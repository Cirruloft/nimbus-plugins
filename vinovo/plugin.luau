-- vinovo.to
--
-- The page of a video has a token and the address of its file server. The file API
-- (`/api/file/url/<id>`) takes the token; pages with a Cloudflare Turnstile check hand out
-- the download through `/api/file/urldown/<id>` once it is solved, the others the stream of
-- the player.

local function video_page(link)
	local origin = text.capture(link.url, [[^(https?://[^/]+)]])
	local page = http.get(origin .. "/d/" .. link.id)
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
	local name = page:capture([[<h3>([^<]+)</h3>]])
		or page:capture([[<meta[^>]+(?:name|property)="og:title"[^>]+content="([^"]+)"]])
	name = name and text.decode_entities(name) or link.id
	if not text.matches(name, [[(?i)\.(?:mp4|mkv|avi|mov|webm|m4v)$]]) then
		name ..= ".mp4"
	end
	return name
end

local function ask(page, id, path, fields)
	local origin = text.capture(page.url, [[^(https?://[^/]+)]])
	local answer = http.request({
		url = page:join(path),
		method = "POST",
		form = fields,
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Origin = origin, Referer = origin .. "/e/" .. id },
	})
	local result = answer:json()
	if type(result) ~= "table" then
		fail.unexpected_status(answer.status)
	end
	if string.lower(tostring(result.status)) ~= "ok" then
		fail.unavailable("Vinovo: " .. tostring(result.message or "no link for this video"), 15)
	end
	return result
end

function check(link)
	return { name = title(video_page(link), link) }
end

function resolve(link, ctx)
	local page = video_page(link)
	local token = page:capture([[name="token" content="([a-f0-9]{32})]]) or fail.outdated("page token")
	local server = page:capture([[data-base="(http[^"]+)]])
	local key = page:capture([[data-sitekey="(0x[^"]+)]])
	local first = ask(page, link.id, "/api/file/url/" .. link.id, { recaptcha = "", token = token })
	local file
	if key then
		if not server then
			fail.outdated("file server")
		end
		local second = ask(page, link.id, "/api/file/urldown/" .. link.id, { captcha = captcha.turnstile(key, page.url), token = token })
		if type(second.url) ~= "string" then
			fail.outdated("download address")
		end
		file = server .. "/download/" .. second.url
		if not string.find(file, "?", 1, true) then
			file ..= "?a=0&r="
		end
	else
		if type(first.token) ~= "string" or first.token == "" then
			fail.outdated("stream token")
		end
		if not server then
			local player = http.get(page:join("/e/" .. link.id))
			server = player:capture([[data-base="(http[^"]+)]]) or fail.outdated("file server")
		end
		file = server .. "/stream/" .. first.token
	end
	return { url = file, file_name = title(page, link), referer = page.url }
end
