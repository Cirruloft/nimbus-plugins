-- hostuje.net
--
-- The file page shows name and size and a form that redirects to the file. The site only
-- answers visitors that loaded what its scripts load: small PHP addresses, named in the
-- page's scripts (plain or packed).

local SITE = "https://hostuje.net"

local function file_page(link)
	local page = http.get(SITE .. "/file.php?id=" .. link.id)
	if page.status == 404
		or page:matches(
			[[(?i)>\s*Podany plik nie został odnaleziony|>Podany plik został skasowany z powodu naruszania praw autorskich|404 Nie odnaleziono pliku]]
		)
	then
		fail.offline()
	end
	return page
end

local function shown(page)
	local name = page:capture([[name="name" value="([^<>"]*?)"]])
	local size = page:capture([[<b>\s*Rozmiar\s*:\s*</b>\s*([^<>"]*?)\s*<br>]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name, size and text.size(text.decode_entities(size))
end

-- Loads the addresses that `pattern` finds in `source`.
local function touch(page, source, pattern)
	for _, address in ipairs(text.capture_all(source, pattern)) do
		http.get(page:join("/" .. address))
	end
end

-- Loads what a browser would load from the page's scripts.
local function visit(page)
	local unpacked = text.unpack(page.body)
	if unpacked then
		unpacked = text.replace(unpacked, [=[\s*['"]\s*\+\s*['"]]=], "")
		local script = text.capture(unpacked, [[(swfobject[^"]+)]])
		if script then
			touch(page, http.get(page:join(script)).body, [=[preload\(['"](\w+\.php)['"]\);]=])
		end
		return
	end
	local seen = {}
	for _, source in ipairs(page:capture_all([=[<script[^>]+src=["']([^"']+)["']]=])) do
		local own = not text.matches(source, [[(?i)^(?:https?:)?//]])
			or text.matches(source, [[(?i)^(?:https?:)?//(?:[\w.]+\.)?hostuje\.net/]])
		if own and not seen[source] then
			seen[source] = true
			touch(page, http.get(page:join(source)).body, [=[(?:preload\()?['"](\w+\.php[^"']*)['"]\);]=])
		end
	end
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = file_page(link)
	local name = shown(page)
	visit(page)
	local download = form.matching(page, [[(?i)action="[^"]*file\.php]]) or fail.outdated("download form")
	if form.matching(page, [[(?is)action="[^"]*file\.php.*recaptcha]]) then
		local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("reCAPTCHA key")
		download:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	end
	local answer = http.request({
		url = download.action,
		method = "POST",
		form = download:fields(),
		redirects = false,
	})
	local file = answer:header("location") or fail.outdated("address of the file")
	return { url = answer:join(file), file_name = name, referer = page.url }
end
