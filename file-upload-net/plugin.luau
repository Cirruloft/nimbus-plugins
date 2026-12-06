-- file-upload.net
--
-- Files:    the page loads its download button on its own; the button is a form to one of the
--           download servers, at times with an invisible reCAPTCHA, and its answer is the file.
-- Pictures: /view-... pages link the picture itself.

local function address(link)
	return text.replace(link.url, [[(?i)^https?://(?:www\.|en\.)?file-upload\.net]], "https://www.file-upload.net")
end

local function picture(link)
	return link.view ~= nil
end

local function file_page(link)
	local page = http.get(address(link))
	if page.status == 404 or page:matches([[(?i)>\s*Datei existiert nicht|Datei existiert nicht auf unserem Server]]) then
		fail.offline()
	end
	if picture(link) and not string.find(page.url, "view", 1, true) then
		-- Pictures that are gone lead to another page.
		fail.offline()
	end
	return page
end

local function shown(link, page)
	if picture(link) then
		local name = page:capture([[<h1>Bildeigenschaften von "(.*?)"</h1>]])
		local kilobytes = tonumber((page:capture([[e:</b>\s*([0-9.]+)\s*Kbyte]])))
		return name and text.decode_entities(name), kilobytes and math.floor(kilobytes + 0.5) * 1024
	end
	local name = page:capture([[(?i)<title>File-Upload\.net - ([^<>"]*?)</title>]])
		or page:capture([[(?i)<h1 class='dateiname'>([^<>"]*?)</h1>]])
	local size = page:capture([[(?i)label>Dateigröße:</label><span>([^<>"]+)]])
		or page:capture([[(?i)(\d+(?:\.\d+)? ?(?:B(?:ytes)?|KB|MB|GB))]])
	return name and text.decode_entities(name), size and text.size(size)
end

function check(link)
	local name, size = shown(link, file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = file_page(link)
	local name = shown(link, page)
	if picture(link) then
		local file = page:capture([[<center>\s*<a href="(.*?)" rel="lightbox"]]) or fail.outdated("link to the picture")
		return { url = page:join(text.decode_entities(file)), file_name = name }
	end
	local button = page:capture([=[['"](/downloadbutton\.php\?name=[^'"]*)['"]]=])
	local holder = button and http.ajax(page:join(text.decode_entities(button))) or page
	local download = form.matching(holder, [[(?i)action="https?://\w+\.file-upload\.net/download\d*\.php\?]])
		or fail.outdated("download form")
	local key = holder:capture([[(?i)data-sitekey="([^<>"]+)"]])
	if key and holder:contains("g-recaptcha") then
		download:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	end
	return { url = download.action, form = download:fields(), file_name = name, referer = page.url }
end
