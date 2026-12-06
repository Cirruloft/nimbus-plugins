-- vikingfile.com
--
-- File page (name, size, the site key of its Turnstile check) -> the answer of the check is
-- posted to the page -> a JSON answer with the link to the file.

local SITE = "https://vikingfile.com"

local function file_page(link)
	local page = http.get(SITE .. "/f/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function shown(page, id)
	local value = page:capture([[(?i)id="]] .. id .. [["[^>]*>([^<]+)<]])
	value = value and string.match(text.decode_entities(value), "^%s*(.-)%s*$")
	return value ~= "" and value or nil
end

function check(link)
	local page = file_page(link)
	local size = shown(page, "size")
	return { name = shown(page, "filename"), size = size and text.size(size) or nil }
end

function resolve(link)
	local page = file_page(link)
	local key = page:capture([[(?i)sitekey\s*:\s*'([^']+)']]) or fail.outdated("site key of the check")
	local answer = http.request({
		url = page.url,
		method = "POST",
		form = { ["cf-turnstile-response"] = captcha.turnstile(key, page.url) },
	}):json()
	local file = type(answer) == "table" and answer.link
	if type(file) ~= "string" or file == "" then
		fail.outdated("link to the file")
	end
	return { url = file, file_name = shown(page, "filename"), referer = page.url }
end
