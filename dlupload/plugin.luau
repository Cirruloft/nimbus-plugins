-- dlupload.com
--
-- The file page shows name and size. The download sits behind a second page, which the site
-- opens only with a cookie that says where the visitor comes from; its form, with a
-- reCAPTCHA, is answered with the file.

-- The site of the link; its old domain khabarbabal.online is gone.
local function origin(link)
	local host = string.lower(text.capture(link.url, [[(?i)^https?://(?:www\.)?([^/:?#]+)]]) or "")
	if host == "" or host == "khabarbabal.online" then
		host = "dlupload.com"
	end
	return "https://" .. host
end

local function file_page(link)
	local page = http.get(origin(link) .. "/file/" .. link.id)
	if page.status == 404 or page:matches([[(?i)>\s*Sorry, there's nothing at this address]]) then
		fail.offline()
	end
	return page
end

local function shown(page)
	local name = page:capture([[(?is)<title>\s*DLUpload -(.*?)</title>]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	if (not name or name == "") and page:matches([[(?i)<h4[^>]*>File Information</h4>]]) then
		-- The page of a file that is gone still shows its empty table.
		fail.offline()
	end
	local size = page:capture([[(?i)>File Size\s*</td>\s*<td[^>]*>([^<>"]+)</td>]])
	return name ~= "" and name or nil, size and text.size(size)
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local site = origin(link)
	local name = shown(file_page(link))
	http.set_cookie(site, "RedirectCookies=FilePage2; Path=/")
	local page = http.get(site .. "/FilePage2/" .. link.id)
	local download = form.matching(page, [[(?i)action="[^"]*/Download/]]) or fail.outdated("download form")
	local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("reCAPTCHA key")
	download:set("ContinentName", "")
	download:set("CountryName", "")
	download:set("CityName", "")
	download:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	http.set_cookie(site, "RedirectCookies=FilePage3; Path=/")
	return { url = download.action, form = download:fields(), file_name = name }
end
