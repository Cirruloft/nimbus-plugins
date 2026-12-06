-- toplik.pl
--
-- The file page shows name, size and MD5. Videos have a player whose source is the file;
-- other files are the answer to the page's form, behind a Cloudflare Turnstile check.

local function file_page(link)
	local page = http.get(link.url)
	if page.status == 404 or page:matches([[>\s*Plik nie istnieje]]) then
		fail.offline()
	end
	return page
end

local function shown(page)
	local name = page:capture([[<h4[^>]*>\s*([^<]+?)\s*</h4>]])
	local size = page:capture([[Rozmiar</span>\s*<span[^>]*>([^<]+)</span>]])
	local md5 = page:capture([[MD5\s*</div>\s*<div[^>]*>\s*([A-Fa-f0-9]{32})\s*<]])
	return name and text.decode_entities(name), size and text.size((string.gsub(size, ",", "."))), md5 and "md5:" .. string.lower(md5)
end

function check(link)
	local name, size, checksum = shown(file_page(link))
	return { name = name, size = size, checksum = checksum }
end

function resolve(link)
	local page = file_page(link)
	local name, _, checksum = shown(page)
	local video = page:capture([[<source src="(https?://[^"]+)" type="video/mp4"]])
	if video then
		video = text.replace(text.decode_entities(video), [[[?&]preview=1]], "")
		return { url = video, file_name = name, checksum = checksum }
	end
	local download = form.with_field(page, "csrf_token") or fail.outdated("download form")
	local key = page:capture([[class="cf-turnstile"\s+data-sitekey="([^"]+)"]]) or fail.outdated("Turnstile key")
	download:set("cf-turnstile-response", captcha.turnstile(key, page.url))
	return { url = download.action, form = download:fields(), file_name = name, checksum = checksum }
end
