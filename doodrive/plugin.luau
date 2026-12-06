-- doodrive.com
--
-- The file page starts a chain of forms (the first one with a reCAPTCHA at times, then a data
-- form, up to two token forms and the form of the "direct downloader"); the last page has
-- the link to the file.

local function file_page(link)
	local page = http.get(link.url)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function shown(page, patterns)
	for _, pattern in ipairs(patterns) do
		local value = page:capture(pattern)
		value = value and string.match(text.decode_entities(value), "^%s*(.-)%s*$")
		if value and value ~= "" then
			return value
		end
	end
	return nil
end

local function file_name(page)
	return shown(page, {
		[[(?i)<h1 class="uk-h4 uk-margin-small uk-text-truncate"[^>]*>([^<>"]+)<]],
		[[(?i)>\s*Name:\s*</strong>\s*<span[^>]*>\s*([^<>"]+)<]],
	})
end

function check(link)
	local page = file_page(link)
	local size = shown(page, {
		[[(?i)Download\s*\((\d+(?:\.\d+)? [A-Za-z]+)\)]],
		[[(?i)File size:\s*</strong>\s*<span[^>]*>\s*([^<]+)<]],
	})
	return { name = file_name(page), size = size and text.size(size) }
end

function resolve(link)
	local page = file_page(link)
	local name = file_name(page)
	local step = form.with_field(page, "f") or fail.outdated("download form")
	if page:matches([[(?i)class="[^"]*(?:g-recaptcha|recaptcha-submit)]]) then
		local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("reCAPTCHA key")
		step:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	end
	page = http.submit(step)
	errors.check(page)
	step = form.with_field(page, "data") or fail.outdated("data form")
	page = http.submit(step)
	for _ = 1, 2 do
		step = form.with_field(page, "CSRFToken")
		if not step then
			break
		end
		page = http.submit(step)
	end
	step = form.matching(page, [[(?i)<form[^>]*action="[^"]*direct-downloader]])
	if step then
		page = http.submit(step)
	end
	errors.check(page)
	local file = page:capture([[(https://[^/"]+/d/[^"]+)"]]) or fail.outdated("link to the file")
	return { url = text.decode_entities(file), file_name = name, referer = page.url }
end
