-- uploadgig.com
--
-- Check:    the file page -> name, size.
-- Free:     the file page -> the user (or a captcha service) answers the reCAPTCHA -> POST
--           /file/free_dl -> JSON with the countdown (cd), the server (sp), the query (q) and
--           an id from which the page subtracts a number it computes in a script
--           (window[...] = <arithmetic>) -> wait -> sp .. "id=" .. id .. "&" .. q.
-- Premium:  the logged-in file page redirects to the file.
-- Accounts: the login form (with its reCAPTCHA when shown) -> /user/my_account for the
--           package end and the daily traffic.

local SITE = "https://uploadgig.com"

local function file_url(link)
	return SITE .. "/file/download/" .. link.id .. (link.name and ("/" .. link.name) or "")
end

local function file_page(link)
	local page = http.get(file_url(link))
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function info(page, link)
	local name = page:capture([[class="filename">([^<>"]+)<]]) or page:capture([[id="pg_title">Download "([^<>"]+)"]])
	local size = page:capture([[class="filesize">\[([^<]+)\]<]])
	return {
		name = name and text.decode_entities(name) or (link.name and url.decode(link.name)),
		size = size and text.size(size),
	}
end

-- Short plain-text answers of /file/free_dl.
local FREE_ERRORS = {
	b = function()
		fail.unavailable("UploadGig blocks this connection (proxy or VPN)", 60)
	end,
	m = function()
		fail.wait(60)
	end,
	["0"] = function()
		fail.unavailable("UploadGig: server error", 10)
	end,
	fl = fail.premium_required,
	rfd = fail.premium_required,
}

local function free_file(link, page)
	local key = page:capture([[class="g-recaptcha"[^>]*data-sitekey="([^"]+)"]])
		or page:capture([[data-sitekey="([^"]+)"]])
		or fail.outdated("reCAPTCHA on the file page")
	local token = page:capture([[name="csrf_tester"\s*value="([^<>"]+)"]])
	if token then
		http.set_cookie(SITE, "firewall=" .. token .. "; Path=/")
	end
	http.set_cookie(SITE, "last_file_code=" .. link.id .. "; Path=/")
	local subtract = text.arithmetic(page:capture([[<script>\s*window\[[^<>]*\]\s*=\s*(.*?)\s*;\s*</script>]]) or "")
		or fail.outdated("the number the page computes")

	local answer = captcha.recaptcha_v2(key, page.url)
	local fields = { file_id = link.id, ["g-recaptcha-response"] = answer }
	if token then
		fields.csrf_tester = token
	end
	local result = http.request({
		url = SITE .. "/file/free_dl",
		method = "POST",
		form = fields,
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Accept = "*/*" },
	})
	local plain = string.match(result.body, "^%s*(.-)%s*$")
	if FREE_ERRORS[plain] then
		FREE_ERRORS[plain]()
	end
	errors.check(result)
	if result.status == 403 then
		fail.unavailable("UploadGig refused the free download", 10)
	end
	local data = result:json()
	if type(data) ~= "table" or not tonumber(data.id) or type(data.sp) ~= "string" or type(data.q) ~= "string" then
		fail.outdated("answer of /file/free_dl")
	end
	wait(tonumber(data.cd) or 0)
	return data.sp .. "id=" .. string.format("%.0f", tonumber(data.id) - subtract) .. "&" .. data.q
end

function check(link)
	return info(file_page(link), link)
end

function resolve(link, ctx)
	if ctx.mode == "account" then
		local answer = http.request({ url = file_url(link), redirects = false })
		local location = answer:header("location")
		if answer.status >= 300 and answer.status < 400 and location then
			return { url = answer:join(location) }
		end
		errors.check(answer)
		-- A free account downloads like a guest.
	end
	local page = file_page(link)
	local name = info(page, link).name
	return { url = free_file(link, page), file_name = name, referer = page.url }
end

function login(credentials)
	http.get(SITE)
	local page = http.get(SITE .. "/login/form")
	local f = form.with_field(page, "pass") or form.with_field(page, "email") or fail.outdated("login form")
	local fields = f:fields()
	fields.email = credentials.username
	fields.pass = credentials.password
	fields.rememberme = "1"
	local key = page:capture([[class="g-recaptcha"[^>]*data-sitekey="([^"]+)"]])
	if key and not page:contains([[class="row hideme"]]) then
		fields["g-recaptcha-response"] = captcha.recaptcha_v2(key, page.url)
	end
	local answer = http.request({
		url = page:join(f.action),
		method = "POST",
		form = fields,
		headers = { ["X-Requested-With"] = "XMLHttpRequest" },
	})
	errors.check(answer)

	local account = http.get(SITE .. "/user/my_account")
	if not account:matches([[(?i)logout]]) then
		fail.invalid_credentials()
	end
	local result = { kind = "free" }
	local ends = account:capture([[Package expire date:</dt>\s*<dd>\s*(\d{4}/\d{2}/\d{2})]])
	if ends then
		local year, month, day = string.match(ends, "(%d+)/(%d+)/(%d+)")
		result.kind = "premium"
		result.valid_until = text.date(year .. "-" .. month .. "-" .. day)
	end
	local used, max = table.unpack(account:captures([[<dt>Daily traffic usage:?</dt>\s*<dd>\s*([0-9,.]+)\s*/\s*([0-9,.]+)\s*MB]]) or {})
	if used then
		local total = text.size((string.gsub(max, ",", "")) .. " MB")
		local spent = text.size((string.gsub(used, ",", "")) .. " MB")
		if total and spent then
			result.traffic_max = total
			result.traffic_left = math.max(0, total - spent)
		end
	end
	return result
end
