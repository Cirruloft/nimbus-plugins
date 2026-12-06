-- mountfile.net
--
-- Free:     "Slow download" on the file page -> countdown and a reCAPTCHA or hCaptcha ->
--           "Get download link" -> the page with the link to the file.
-- Premium:  the file's address redirects to the file, or the premium request names it.
-- Accounts: the site's login form (e-mail and password); a login that wants a picture code
--           cannot be done here.

local SITE = "https://mountfile.net"
local DEFAULT_COUNTDOWN = 60

local function file_page(link)
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 or page:matches([[(?i)>\s*File not found\s*<]]) then
		fail.offline()
	end
	if url.path(page.url) == "/" then
		-- Unknown files lead back to the start page.
		fail.offline()
	end
	errors.check(page)
	return page
end

-- Name and size as the file page shows them.
local function shown(page)
	local found = page:captures(
		[[(?i)<h2\s*style\s*=\s*"margin:0"\s*>\s*([^<>"]*?)\s*</h2>\s*<div\s*class\s*=\s*"comment"\s*>\s*([0-9.,\sTGKBM]+)]]
	)
	if not found then
		if not page:contains('class="downloadPageTableV2"') then
			fail.offline()
		end
		fail.outdated("file name")
	end
	return text.decode_entities(found[1]), text.size(found[2])
end

-- The captcha of the countdown page: its form field and the answer, or nothing.
local function solved(page)
	local key = page:capture([=[(?i)sitekey['"]?\s*[:=]\s*['"]([^'"]+)['"]]=])
	if not key then
		return nil
	end
	if page:matches([[(?i)hcaptcha]]) then
		local answer = captcha.hcaptcha(key, page.url)
		return { ["g-recaptcha-response"] = answer, ["h-captcha-response"] = answer }
	end
	if page:matches([[(?i)grecaptcha]]) then
		return { ["g-recaptcha-response"] = captcha.recaptcha_v2(key, page.url) }
	end
	return nil
end

local function link_in(page)
	return page:capture([[(?i)"(https?://d\d+\.mountfile\.net/[^<>"]*?)"]])
		or page:capture([[(?i)<div style="margin: 10px auto 20px" class="center">\s*<a href="(https?://[^<>"]*?)"]])
end

local function free_file(link, page)
	local slow = http.post(page.url, { free = "Slow download", hash = link.id })
	errors.check(slow)
	local fields = solved(slow)
	if fields then
		wait(tonumber(slow:capture([[var sec = (\d+)]])) or DEFAULT_COUNTDOWN)
		fields.free = "Get download link"
		fields.hash = link.id
		slow = http.post(slow.url, fields)
		errors.check(slow)
	end
	return link_in(slow) or fail.outdated("link to the file"), slow.url
end

-- The address of the file for a premium user, and its name where a page showed it. The first
-- request must not follow redirects: with direct downloads switched on it leads to the file.
local function premium_file(link)
	local first = http.request({ url = SITE .. "/" .. link.id, redirects = false })
	local target = first:header("location")
	if target and text.matches(target, [[(?i)^https?://d\d+\.]]) then
		return target, nil
	end
	local name = shown(file_page(link))
	local answer = http.request({
		url = SITE .. "/load/premium/",
		method = "POST",
		form = { js = "1", hash = link.id },
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Accept = "application/json, text/javascript, */*; q=0.01" },
	})
	errors.check(answer)
	local data = answer:json()
	local file = type(data) == "table" and data.ok
	if type(file) ~= "string" or file == "" then
		fail.outdated("address of the file")
	end
	return file, name
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link, ctx)
	if ctx.mode == "account" then
		local file, name = premium_file(link)
		return { url = file, file_name = name }
	end
	local page = file_page(link)
	local name = shown(page)
	local file, referer = free_file(link, page)
	return { url = file, file_name = name, referer = referer }
end

function login(credentials)
	local page = http.get(SITE .. "/account/login/")
	if page:matches([[/captcha/\?\d+]]) then
		-- The login wants a picture code.
		fail.captcha_required()
	end
	page = http.post(SITE .. "/account/login", {
		url = "http%3A%2F%2Fmountfile.net%2F",
		send = "sign in",
		email = credentials.username,
		password = credentials.password,
	})
	if not page:contains("account/logout/") then
		page = http.get(SITE .. "/")
		if not page:contains("account/logout/") then
			fail.invalid_credentials()
		end
	end
	local until_day = page:capture([[(?i)premium till (\d{2}/\d{2}/\d{2})]])
		or page:capture([[(?i)premium till ([A-Za-z]+ \d{1,2}, \d{4})]])
	if not until_day and not page:matches([[(?i)eternal premium]]) then
		return { kind = "free" }
	end
	local info = { kind = "premium", valid_until = until_day and text.date(until_day) or nil }
	local used = http.get(SITE .. "/stat/download"):captures([[(?i)Downloaded in last 24 hours: ([0-9.]+) of ([0-9.]+) GB\s*<]])
	if used then
		local max = text.size(used[2] .. " GB")
		local spent = text.size(used[1] .. " GB")
		if max and spent then
			info.traffic_max = max
			info.traffic_left = math.max(max - spent, 0)
		end
	end
	return info
end
