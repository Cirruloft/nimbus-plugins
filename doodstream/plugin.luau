-- doodstream.com and its mirror domains
--
-- Download pages (`/d/<id>`) hold the player (`/e/<id>`) in a frame. The player page names a
-- request (`/pass_md5/...`) that answers with the start of the file's address; the page's
-- script ends it with ten random characters, the token of that request and the time. Some
-- videos ask for a reCAPTCHA first, which is answered through `?op=validate&gc_response=`.

local CAPTCHA = [[\$\.get\("(/[^"]+op=validate&gc_response=)]]
local LETTERS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"

local function load(address)
	local page = http.get(address)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function first_page(link)
	local origin = text.capture(link.url, [[^(https?://[^/]+)]])
	return load(origin .. "/" .. link.kind .. "/" .. link.id)
end

local function title(page, link)
	local name = page:capture([[<meta name\s*=\s*"og:title"[^>]*content\s*=\s*"([^<>"]+)"]])
		or page:capture([[videoInfo\s*:\s*\{\s*title\s*:\s*"(.*?)"]])
		or page:capture([[<title>\s*([^<>"]*?)</title>]])
	name = name and text.decode_entities(name) or ""
	name = text.replace(name, [[(?i)\s*-\s*(?:DoodStream(?:\.com)?|PoopHD)\s*$]], "")
	name = string.gsub(name, "^%s+", ""):gsub("%s+$", "")
	if name == "" then
		name = link.id
	end
	if not text.matches(name, [[(?i)\.mp4$]]) then
		name ..= ".mp4"
	end
	return name
end

function check(link)
	local page = first_page(link)
	local size = page:capture([[(?s)class\s*=\s*"size">.*?</i>\s*([^<>"]+?)\s*<]])
	return { name = title(page, link), size = size and text.size(size) }
end

function resolve(link, ctx)
	local page = first_page(link)
	local name = title(page, link)
	if link.kind == "d" then
		local player = page:capture([[<iframe[^>]*src="(/e/[a-z0-9]+)"]])
		if not player and page:contains("#poopiframe") then
			player = "/playr.php?id=" .. link.id
		end
		if not player then
			fail.outdated("player frame")
		end
		page = load(page:join(player))
	end
	local validate = page:capture(CAPTCHA)
	if validate then
		local key = page:capture([=[data-sitekey=["']([^"']+)["']]=]) or page:capture([=[sitekey["']?\s*:\s*["']([^"']+)["']]=])
		if not key or page:matches([[(?i)cf-turnstile]]) then
			fail.captcha_required()
		end
		local token = captcha.recaptcha_v2(key, page.url)
		http.ajax(page:join(validate .. url.encode(token)))
		wait(1)
		page = load(page.url)
		if page:capture(CAPTCHA) then
			fail.captcha_required()
		end
	end
	local pass = page:capture([=['(/pass_md5/[^<>"']+)']=])
	local token = page:capture([[[?&]token=([a-z0-9]+)]])
	if not pass or not token then
		fail.outdated("file request")
	end
	local start = http.request({
		url = page:join(pass),
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Referer = page.url },
	})
	local address = text.capture(start.body, [[^\s*(https?://\S+)]])
	if start.status ~= 200 or not address then
		fail.unavailable("DoodStream did not hand out the file", 10)
	end
	local ending = {}
	for _ = 1, 10 do
		local at = math.random(1, #LETTERS)
		table.insert(ending, string.sub(LETTERS, at, at))
	end
	return {
		url = address .. table.concat(ending) .. "?token=" .. token .. "&expiry=" .. tostring(os.time() * 1000),
		file_name = name,
		referer = page.url,
	}
end
