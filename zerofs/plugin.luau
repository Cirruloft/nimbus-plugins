-- zerofs.link
--
-- The file page names the file and carries a CSRF token; the download request takes the token
-- and the answer of a Turnstile check and answers with the address of the file as plain text.

local function file_page(link)
	local page = http.get(link.url)
	if page.status == 404 then
		fail.offline()
	end
	return page
end

local function shown(page, pattern)
	local value = page:capture(pattern)
	value = value and string.match(text.decode_entities(value), "^%s*(.-)%s*$")
	return value ~= "" and value or nil
end

local function file_name(page)
	return shown(page, [[(?i)Name:\s*</b>\s*</span>([^<]+)<]])
end

function check(link)
	local page = file_page(link)
	local size = shown(page, [[(?i)Size:\s*</b>\s*</span>([^<]+)<]])
	return { name = file_name(page), size = size and text.size(size) }
end

function resolve(link)
	local page = file_page(link)
	local token = page:capture([[(?i)"X-CSRFToken":\s*"([^"]+)]]) or fail.outdated("CSRF token")
	local key = page:capture([=[(?i)data-sitekey\s*=\s*['"]?\s*(\d+x[A-Za-z0-9_-]{22})]=])
		or fail.outdated("Turnstile key")
	local answer = captcha.turnstile(key, page.url)
	local reply = http.request({
		url = page:join("download"),
		method = "POST",
		headers = { ["x-csrftoken"] = token },
		form = {
			csrfmiddlewaretoken = token,
			["cf-turnstile-response"] = answer,
			turnstile_token = answer,
		},
	})
	local file = string.match(reply.body, "^%s*(.-)%s*$")
	if not text.matches(file, [[(?i)^https?://\S+$]]) then
		fail.outdated("address of the file")
	end
	return { url = file, file_name = file_name(page), referer = page.url }
end
