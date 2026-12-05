-- krakenfiles.com
--
-- File page (name, size, form dl-form with a token and a Turnstile widget) -> the user
-- solves the Turnstile check -> the form is posted like the page's script does it -> a JSON
-- answer with the file URL.

local SITE = "https://krakenfiles.com"

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9]+$]]) then
		fail.outdated(what)
	end
	return value
end

local function file_page(link)
	local page = http.get(SITE .. "/view/" .. token(link.id, "file id") .. "/file.html")
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[<meta property="og:title"\s+content="([^"]+)"]])
		or page:capture([[<span class="coin-name"><h5>([^<]+)</h5>]])
	return name and text.decode_entities(name)
end

function check(link)
	local page = file_page(link)
	local size = page:capture([[(?s)File size</div>\s*<div class="lead-text">\s*([\d.,]+\s*[KMGT]?B)\s*<]])
	return { name = file_name(page), size = size and text.size(size) }
end

function resolve(link, ctx)
	local page = file_page(link)
	local f = form.find(page, "dl-form") or fail.outdated("download form")
	local fields = f:fields()
	local key = page:capture([[class="cf-turnstile[^"]*"[^>]*?data-sitekey="([^"]+)"]])
	if key then
		fields["cf-turnstile-response"] = captcha.turnstile(key, page.url)
	end
	local answer = http.request({
		url = f.action,
		method = "POST",
		form = fields,
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Referer = page.url },
	})
	local result = answer:json()
	if type(result) ~= "table" then
		fail.unexpected_status(answer.status)
	end
	if result.status ~= "ok" or type(result.url) ~= "string" then
		fail.unavailable("Krakenfiles: " .. tostring(result.msg or "no file URL"), 15)
	end
	return { url = result.url, file_name = file_name(page), referer = page.url }
end
