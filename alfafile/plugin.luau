-- alfafile.net
--
-- Free:     start_timer answers with the countdown and the next page; that page has a form
--           with a reCAPTCHA or Turnstile check, and the page after it the link to the file.
-- Accounts: API user/login gives a token; file/download answers with the address of the file.

local SITE = "https://alfafile.net"
local API = SITE .. "/api/v1"

-- The `response` of an API call; errors are mapped. `account` says whose request it is.
local function api(path, account)
	local answer = http.get(API .. path)
	local data = json.decode(answer:capture([[(?s)(\{.+)]]) or "")
	if type(data) ~= "table" then
		fail.unavailable("Alfafile: the API did not answer", 1)
	end
	local status = tonumber(data.status)
	local details = type(data.details) == "string" and data.details or ""
	if status == 200 then
		return type(data.response) == "table" and data.response or {}
	end
	if status == 401 then
		if account then
			fail.invalid_credentials()
		end
		fail.unavailable("Alfafile: " .. details, 5)
	end
	if status == 404 then
		fail.offline()
	end
	if status == 409 then
		if text.matches(details, [[(?i)File temporarily unavailable]]) then
			fail.unavailable("Alfafile: " .. details, 30)
		end
		fail.wait(tonumber(text.capture(details, [[(?i)again in (\d+) minutes?]])) or 60)
	end
	fail.unavailable("Alfafile: error " .. tostring(status) .. " " .. details, 3)
end

local function file_page(link)
	local page = http.get(SITE .. "/file/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	return page
end

local function file_name(page)
	local name = page:capture([[id="st_file_name" title="([^<>"]*?)"]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

-- What the timer request says in its HTML snippet.
local function refused(html)
	if text.matches(html, [[>\s*This file can be downloaded by premium users only|>You can download files up to]]) then
		fail.premium_required()
	end
	local minutes = tonumber(text.capture(html, [[Try again in (\d+) minutes]]))
	if minutes then
		fail.wait(minutes)
	end
	if text.matches(html, [[You can't download not more than \d+ file at a time]]) then
		fail.wait(20)
	end
	if string.find(html, "You have reached your daily downloads limit", 1, true) then
		fail.wait(180)
	end
end

local function free_file(link)
	local started = http.request({
		url = SITE .. "/download/start_timer/" .. link.id,
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Accept = "application/json, text/javascript, */*; q=0.01" },
	}):json()
	if type(started) ~= "table" then
		fail.outdated("answer of the timer")
	end
	refused(type(started.html) == "string" and started.html or "")
	if type(started.redirect_url) ~= "string" or started.redirect_url == "" then
		fail.outdated("page after the timer")
	end
	wait(tonumber(started.timer) or 0)
	local page = http.get(SITE .. started.redirect_url)
	if page.status == 404 then
		fail.unavailable("Alfafile: the download page is gone", 5)
	end
	local send = form.matching(page, [=[(?i)type=["']?submit["']?[^>]*value=["']?send]=])
		or form.matching(page, [[(?i)g-recaptcha|cf-turnstile]])
		or fail.outdated("captcha form")
	local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("captcha key")
	if page:matches([[(?i)class="[^"]*cf-turnstile]]) then
		send:set("cf-turnstile-response", captcha.turnstile(key, page.url))
	else
		send:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	end
	page = http.submit(send)
	local file = page:capture([[href="(https://[^<>"]*?)" class="big_button"><span>\s*Download</span>]])
		or page:capture([[(?i)"(https?://[a-z0-9-]+\.alfafile\.net/dl/[^<>"]*?)"]])
		or page:capture([[(?i)"(https?://[a-z0-9-]+\.alfafile\.[a-z]+/download/[^<>"]*?)"]])
	if not file then
		if page:matches([[(?i)class="[^"]*(?:g-recaptcha|cf-turnstile)]]) then
			fail.unavailable("Alfafile did not accept the captcha", 1)
		end
		fail.outdated("link to the file")
	end
	return text.decode_entities(file), page.url
end

function check(link)
	local page = file_page(link)
	local size = page:capture([[<span class="size">([^<>"]*?)</span>]])
	if size and string.find(size, ".", 1, true) and string.find(size, ",", 1, true) then
		size = string.gsub(size, ",", "")
	end
	return { name = file_name(page), size = size and text.size(size) }
end

function resolve(link, ctx)
	local token = session.get("token")
	if ctx.mode == "account" and token then
		local file = api("/file/download?file_id=" .. link.id .. "&token=" .. url.encode(token)).download_url
		if type(file) ~= "string" or file == "" then
			fail.outdated("address of the file")
		end
		return { url = file, max_connections = 5 }
	end
	local name = file_name(file_page(link))
	local file, referer = free_file(link)
	return { url = file, file_name = name, referer = referer }
end

function login(credentials)
	local query = "login=" .. url.encode(credentials.username) .. "&password=" .. url.encode(credentials.password)
	local answer = api("/user/login?" .. query, true)
	if type(answer.token) ~= "string" or answer.token == "" then
		fail.invalid_credentials()
	end
	session.set("token", answer.token)
	local user = type(answer.user) == "table" and answer.user or {}
	local traffic = type(user.traffic) == "table" and user.traffic or {}
	local info = { kind = "free", traffic_left = tonumber(traffic.left), traffic_max = tonumber(traffic.total) }
	if user.is_premium == true then
		info.kind = "premium"
		info.valid_until = tonumber(user.premium_end_time)
	end
	return info
end
