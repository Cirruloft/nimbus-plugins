-- filesmonster.com
--
-- Premium: download page -> /get/... -> get_link(...) answer with the file URL.
-- Free:    download page -> post to /dl/... -> list of parts (/dl/rft/...) -> ticket page of
--          one part -> reCAPTCHA solved by the user -> (older layouts: reserve a ticket) ->
--          countdown -> get_link(...) answer with the file URL. Each part is its own download.
--
-- The flow follows what a browser does on the site. Only the observed site behavior (URLs,
-- page texts) is used, never code of other download managers.

local SITE = "https://filesmonster.com"

-- The parser expects the English pages.
local LANGUAGE_COOKIE = "yab_ulanguage=en; Path=/"

-- Waits the site asks for, in minutes.
local LIMIT_WAIT = 30
local LOCATION_WAIT = 60
local OUTAGE_WAIT = 120

-- Extra time on top of the free countdown, so the request never comes too early.
local COUNTDOWN_MARGIN = 1.1
local DEFAULT_COUNTDOWN = 45

-- A file id or download code, checked to be safe inside a URL.
local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9_-]+$]]) then
		fail.outdated(what)
	end
	return value
end

local function file_id(link)
	return token(url.query(link.url, "id"), "file id in the link")
end

-- The download page of the link; fails if the file is offline.
local function download_page(link)
	http.set_cookie(SITE .. "/", LANGUAGE_COOKIE)
	local page = http.get(SITE .. "/download.php?id=" .. file_id(link))
	if page.status == 404 or string.find(page.url, "DL_FileNotFound", 1, true) then
		fail.offline()
	end
	errors.check(page)
	if page.status >= 500 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[<span class="filename">\s*([^<>"]+?)\s*</]])
		or page:capture([[(?i)>\s*File\s*name\s*:\s*</td>\s*<td[^>]*>\s*([^<>"]+?)\s*</]])
	return name and text.decode_entities(name)
end

local function file_size(page)
	local size = page:capture([[<span class="size">\s*([^<>"]+?)\s*</span>]])
		or page:capture([[(?i)>\s*File\s*size\s*:\s*</td>\s*<td[^>]*>\s*([^<>"]+?)\s*</]])
	return size and text.size(size)
end

-- The file URL in the JSON answer of a get_link(...) request, or nil.
local function file_url(answer)
	local found = answer:json()
	local file = type(found) == "table" and found.url
	if type(file) == "string" and string.match(file, "^https?:") then
		return file
	end
	return nil
end

local function link_request(page)
	return page:capture([[get_link\(\s*["']([^"']+)["']\s*\)]])
end

-- Premium -------------------------------------------------------------------------------------

local function traffic_used_up(page)
	return page:matches(
		[[(?:">|<div id="error">)\s*Today you have already downloaded |">\s*You have not enough traffic in your account|You have reached your download limit]]
	)
end

local function check_premium_page(page)
	local time = page:captures([[Please try again in <b>(\d+)</b> hours and <b>(\d+)</b> minutes]])
	if time then
		local minutes = (tonumber(time[1]) or 0) * 60 + (tonumber(time[2]) or 0)
		fail.unavailable("the file is not available right now", math.max(minutes, 1))
	end
	if page:contains("You are using your account from an unusual location") then
		fail.account_unavailable("the account was used from an unusual location", LOCATION_WAIT)
	end
	if traffic_used_up(page) then
		fail.account_unavailable("the daily traffic is used up", LIMIT_WAIT)
	end
end

local function premium_file(page)
	check_premium_page(page)
	local get = page:capture([["((?:https?://(?:www\.)?filesmonster\.com)?/get/[^"]+)"]])
	if not get then
		if page:matches([[You have reached max \d+ downloads per]]) then
			fail.account_unavailable("the maximum number of downloads is reached", LIMIT_WAIT)
		end
		fail.outdated("premium download link")
	end
	local step = http.get(page:join(get))
	if traffic_used_up(step) then
		fail.account_unavailable("the daily traffic is used up", LIMIT_WAIT)
	end
	local request = link_request(step) or fail.outdated("link request on the download step")
	local answer = http.ajax(step:join(request))
	return file_url(answer) or fail.outdated("file URL in the link answer")
end

-- Free ----------------------------------------------------------------------------------------

-- The parts free users get for the file on the download page, or nil if it has no free
-- download. Each part has a name and a download code.
local function free_parts(page)
	local entry = page:capture([["[^"]*?(/dl/[^"]+)"]])
	if not entry then
		return nil
	end
	local listing = http.post(page:join(entry))
	errors.check(listing)
	local request = listing:capture([['(/dl/rft/[^']+)']]) or fail.outdated("list of free parts")
	local list = http.get(listing:join(request)):json()
	local parts = {}
	if type(list) == "table" then
		for _, entry in list do
			if type(entry) == "table" and type(entry.name) == "string" and type(entry.dlcode) == "string" then
				table.insert(parts, { name = entry.name, code = entry.dlcode })
			end
		end
	end
	if #parts == 0 then
		fail.outdated("names of the free parts")
	end
	return parts
end

-- The part the link names, or the only part.
local function choose(parts, wanted)
	if wanted then
		for _, part in parts do
			if part.name == wanted then
				return part
			end
		end
		fail.offline()
	end
	if #parts ~= 1 then
		fail.parts(#parts)
	end
	return parts[1]
end

local function ticket(link, code)
	local page = http.get(SITE .. "/dl/" .. file_id(link) .. "/free/2/" .. token(code, "download code") .. "/")
	errors.check(page)
	return page
end

local function free_file(link, page)
	local parts = free_parts(page) or fail.premium_required()
	local part = choose(parts, link.part)
	log.debug("free download of one part")
	local step = ticket(link, part.code)

	local site_key = step:contains("g-recaptcha") and step:capture([=[data-sitekey\s*=\s*["']([^"']+)["']]=])
	if site_key then
		local f = form.with_field(step, "submitbtn") or fail.outdated("captcha form")
		f:set("g-recaptcha-response", captcha.recaptcha_v2(site_key, step.url))
		step = http.submit(f)
		errors.check(step)
	end

	local reserve = step:capture([[reserve_ticket\(\s*['"](/dl/[^'"]+)['"]\s*\)]])
	if reserve then
		local reserved = http.get(step:join(reserve))
		local code = reserved:capture([["dlcode"\s*:\s*"([^"]+)"]]) or fail.outdated("code of the reserved ticket")
		step = ticket(link, code)
	end

	local request = link_request(step) or fail.outdated("link request on the free download page")
	local countdown = tonumber(step:capture([[id=['"]sec['"]\s*>\s*(\d+)\s*<]])) or DEFAULT_COUNTDOWN
	wait(countdown * COUNTDOWN_MARGIN)
	local answer = http.ajax(step:join(request))
	local file = file_url(answer)
	if not file then
		errors.check(answer)
		fail.outdated("file URL in the free link answer")
	end
	return file, part.name
end

-- Plugin functions ----------------------------------------------------------------------------

function check(link)
	-- A part link already names its file; the size is only known once it downloads.
	if link.part then
		return { name = link.part }
	end
	local page = download_page(link)
	return { name = file_name(page), size = file_size(page) }
end

function resolve(link, ctx)
	local page = download_page(link)
	local file, name
	if ctx.mode == "account" then
		file, name = premium_file(page), file_name(page)
	else
		file, name = free_file(link, page)
	end
	return { url = file, file_name = name, referer = page.url }
end

function parts(link)
	local parts = free_parts(download_page(link))
	if not parts then
		-- Files without free download stay one (premium) download.
		return {}
	end
	local names = {}
	for _, part in parts do
		table.insert(names, part.name)
	end
	return names
end

-- Accounts ------------------------------------------------------------------------------------

local function premium_until(home)
	local patterns = {
		[[(?i)Valid until\s*:\s*<span class=['"][^'"<>]+['"]>\s*([^<>"]+?)\s*</span>]],
		[[(?i)Premium till\s*<\s*span\s+class="expire-date\s*"\s*>\s*([^<>"]+?)\s*</span>]],
		[[(?i)(?:<span[^>]*>\s*Expire[sd]:|<span class="expire-date\s*">)\s*(\d{2}/\d{2}/\d{2})\s*</span>]],
		[[(?i)Premium expired:\s*(\d{2}/\d{2}/\d{2})\s*</span>]],
	}
	for _, pattern in patterns do
		local found = home:capture(pattern)
		if found then
			return text.date(found)
		end
	end
	return nil
end

local function traffic(page)
	local quota = page:captures(
		[[(?i)Today you have already downloaded\s*<span[^>]*>\s*([\d.,]+\s*[KMGT]?B)\s*</span>\s*\.\s*Daily download limit\s*<span[^>]*>\s*([\d.,]+\s*[KMGT]?B)]]
	)
	local used = quota and text.size(quota[1])
	local max = quota and text.size(quota[2])
	if used and max then
		return math.max(max - used, 0), max
	end
	return nil, nil
end

function login(credentials)
	http.set_cookie(SITE .. "/", LANGUAGE_COOKIE)
	local login_page = http.get(SITE .. "/login.php")
	local f = form.find(login_page, "login") or fail.outdated("login form")
	f:set("user", credentials.username)
	f:set("pass", credentials.password)
	local after = http.submit(f)

	if not after:contains("logout=1") then
		if after:matches([[(?i)confirm that you are not a robot|api\.recaptcha\.net|google\.com/recaptcha]]) then
			fail.captcha_required()
		end
		fail.invalid_credentials()
	end
	if after:matches([[(?i)>\s*Your account is suspended]]) then
		fail.suspended()
	end
	local home = after
	if url.path(after.url) ~= "/" then
		home = http.get(SITE .. "/")
	end

	local membership = home:capture([[(?i)Your membership type\s*:\s*<[^<>]+>\s*(Regular|Premium)\s*<]])
	if not membership then
		fail.unsupported_account()
	end
	if string.lower(membership) ~= "premium" then
		return { kind = "free" }
	end
	local valid_until = premium_until(home)
	if not valid_until or valid_until <= os.time() then
		fail.expired()
	end
	local left, max = traffic(http.get(SITE .. "/today_downloads/"))
	return { kind = "premium", valid_until = valid_until, traffic_left = left, traffic_max = max }
end
