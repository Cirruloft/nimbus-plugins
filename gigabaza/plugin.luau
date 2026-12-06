-- gigabaza.ru
--
-- The download page names the document; its form ("Скачать"), at times with an invisible
-- reCAPTCHA, is answered with the document as a ZIP archive. The page shows no size.

local BUTTON = "Скачать"

local function file_page(link)
	local page = http.get(link.url)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function name_of(link, page)
	local title = page:capture([[<h2>Страница скачивания ([^<]+)</h2>]])
	title = title and string.match(text.decode_entities(title), "^%s*(.-)%s*$")
	if title and title ~= "" then
		return link.id .. "_" .. title .. ".zip"
	end
	return link.id .. ".zip"
end

function check(link)
	return { name = name_of(link, file_page(link)) }
end

function resolve(link)
	local page = file_page(link)
	local download = form.with_field(page, "submit") or form.matching(page, "<form") or fail.outdated("download form")
	if not download:get("submit") then
		download:set("submit", BUTTON)
	end
	if not download:get("doc_type") and page:contains("doc_type") then
		download:set("doc_type", "docx")
	end
	if page:contains("g-recaptcha") then
		local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("reCAPTCHA key")
		download:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	end
	return { url = download.action, form = download:fields(), file_name = name_of(link, page) }
end
