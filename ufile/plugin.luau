-- ufile.io
--
-- File page (name, size, a token against forged requests) -> the user solves the page's
-- reCAPTCHA -> the page's request for the download answers with the file's address.

local SITE = "https://ufile.io"

local function file_page(link)
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function file_name(page)
	local name = page:capture([[(?i)class="file-name">([^<>"]+)<]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

function check(link)
	local page = file_page(link)
	local name = file_name(page)
	local size = page:capture([[(?i)File Size\s*:([^<>"]+)]])
	if not name and not size and not page:contains('class="download"') then
		fail.offline()
	end
	return { name = name, size = size and text.size(size) or nil }
end

function resolve(link)
	local page = file_page(link)
	if page:matches([[(?i)>\s*Premium Access Only]]) then
		fail.premium_required()
	end
	local token = page:capture([[(?i)name="csrf_test_name" value="([a-f0-9]+)"]]) or fail.outdated("request token")
	local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("site key of the captcha")
	local answer = http.request({
		url = SITE .. "/ajax/generate_download/",
		method = "POST",
		form = { csrf_test_name = token, slug = link.id, token = captcha.recaptcha_v2(key, page.url) },
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Referer = page.url },
	})
	local file = text.capture(answer.body, [[^\s*"(http[^"]+)"]]) or fail.outdated("link to the file")
	return { url = (string.gsub(file, "\\/", "/")), file_name = file_name(page), referer = page.url, max_connections = 1 }
end
