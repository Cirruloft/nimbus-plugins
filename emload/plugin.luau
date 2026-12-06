-- emload.com
--
-- Free:     the file page carries a download server and a token; together they are the
--           address of the file.
-- Premium:  the file's address redirects to the file, or its page links it.
-- Accounts: the site's login API (e-mail and password, a reCAPTCHA where the login page shows
--           one). It wants the access token of the site's own script and answers with the
--           user data the site keeps in a cookie.

local SITE = "https://www.emload.com"
-- The key of the login page's reCAPTCHA, for when the page does not name it.
local LOGIN_CAPTCHA = "6Lc0vNIUAAAAAPs7i05tOzupSGG2ikUHobmDoZJa"
local BANDWIDTH = [[>\s*You have reached your maximum Bandwidth Limit|>\s*Your bandwidth quota exceeded\s*<]]

local function address(link)
	return text.replace(link.url, [[(?i)^https?://[^/]+]], SITE)
end

local function refused(page, account)
	errors.check(page)
	if page:matches(BANDWIDTH) then
		if account then
			fail.account_unavailable("Emload: the bandwidth limit is reached", 60)
		end
		fail.wait(60)
	end
end

local function file_page(link)
	local page = http.get(address(link))
	if page.status == 404
		or page:matches(
			[[>\s*The file you are trying to download is no longer available|>\s*The file has been removed because]]
		)
	then
		fail.offline()
	end
	return page
end

local function shown(page)
	local name = page:capture([[filename wordwrap"[^>]*>([^<]+)<]])
	local size = page:capture([[filesize"[^>]*>([^<]+)<]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil, size and text.size(size)
end

local function free_file(page)
	if page:matches([["premium_only_files"\s*:\s*(?:"[^"]+"|\d|true)]]) then
		fail.premium_required()
	end
	refused(page, false)
	local server = page:capture([[freeaccess="(http[^"]+)]]) or page:capture([[data-srv="(http[^"]+)]])
	local token = page:capture([[freetoken="([^"]+)]]) or page:capture([[data-dl="([^"]+)]])
	if not server or not token then
		fail.outdated("download token")
	end
	return text.decode_entities(server) .. "download.php?accesstoken=" .. text.decode_entities(token)
end

-- The address of the file for a premium user. The first request must not follow redirects:
-- with direct downloads switched on it leads to the file.
local function premium_file(link)
	local page = http.request({ url = address(link), redirects = false })
	local target = page:header("location")
	if target then
		target = page:join(target)
		if not text.matches(target, [[(?i)^https?://(?:www\.)?(?:emload\.com|emload\.al|wdupload\.com)/(?:v2/)?file/]]) then
			return target
		end
		page = http.get(target)
	end
	local file = page:capture([["(https?://[^/"]+/v2/dl[^"]+)"]])
		or page:capture([[href="(https?://[^"]+)"[^>]*>\s*Download Now]])
	if not file then
		refused(page, true)
		if not page:matches([[/user/logout/?]]) then
			fail.account_unavailable("Emload: the session has expired", 1)
		end
		fail.outdated("link to the file")
	end
	return text.decode_entities(file)
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name or (link.name and url.decode(link.name)), size = size }
end

function resolve(link, ctx)
	if ctx.mode == "account" then
		return { url = premium_file(link) }
	end
	local page = file_page(link)
	return { url = free_file(page), file_name = (shown(page)) }
end

function login(credentials)
	local page = http.get(SITE .. "/v2/user/login")
	local app = http.get(SITE .. "/java/mycloud.js"):capture([=[app:\s*'([^<>"']+)']=]) or fail.outdated("access token")
	local fields = {
		email = credentials.username,
		password = credentials.password,
		keep = "1",
		useraccess = "",
		access_token = app,
	}
	if page:contains("g-recaptcha") then
		local key = page:capture([[class="g-recaptcha" data-sitekey="([^"]+)"]]) or LOGIN_CAPTCHA
		fields.captcha = captcha.recaptcha_v2(key, page.url)
	end
	local answer = http.request({
		url = SITE .. "/api/0/signmein",
		method = "POST",
		form = fields,
		headers = { Origin = SITE, ["X-Requested-With"] = "XMLHttpRequest" },
	})
	local data = answer:json()
	if type(data) ~= "table" or data.result ~= "ok" or type(data.doz) ~= "string" or data.doz == "" then
		fail.invalid_credentials()
	end
	http.set_cookie(SITE, "userdata=" .. url.encode(data.doz) .. "; Path=/")
	local raw = http.get(SITE .. "/v2/me/"):capture([[(?s)ume = (\{.*?\}), ]]) or fail.outdated("account data")
	local user = json.decode(raw)
	if type(user) ~= "table" then
		fail.outdated("account data")
	end
	local info = { kind = "free" }
	local bandwidth = type(user.bw) == "table" and user.bw or {}
	local max, spent = tonumber(bandwidth.avl), tonumber(bandwidth.cons)
	if max and spent then
		info.traffic_max = max
		info.traffic_left = math.max(max - spent, 0)
	end
	if type(user.pro) == "table" then
		info.kind = "premium"
		info.valid_until = tonumber(user.pro.expiry)
	end
	return info
end
