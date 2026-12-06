-- upstore.net
--
-- Free:     "Slow download" on the file page (the site wants its terms accepted first, which
--           takes two short waits) -> countdown and hCaptcha -> "Get download link" -> the
--           page with the link to the file.
-- Premium:  the file's address redirects to the file, or the premium request names it.
-- Accounts: the site's login form (e-mail and password); a login that wants a picture code
--           cannot be done here.

local SITE = "https://upstore.net"
local TERMS_WAIT = 6
local DEFAULT_COUNTDOWN = 60

local function file_page(link)
	http.set_cookie(SITE, "lang=en; Path=/")
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404
		or page:matches(
			[[>\s*File not found<|>File was deleted by owner or due to a violation of service rules\.|>SmartErrors powered by]]
		)
	then
		fail.offline()
	end
	if not page:contains('value="' .. link.id) and not page:matches([[class="features (?:minus|plus)"]]) then
		-- Not a file page: unknown files lead elsewhere.
		fail.offline()
	end
	return page
end

-- Name and size as the file page shows them.
local function shown(page)
	local found = page:captures([[<h2 style="margin:0">([^<]+)</h2>\s*<div class="comment">([^<]+)<]])
	local name = found and found[1]
		or page:capture([[<title>Download file ([^<>"]*?) &mdash; Upload, store & share your files on]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name, found and text.size(found[2])
end

-- Fails with what the page says against a download: a rule of the manifest, or its error line.
local function refused(page)
	errors.check(page)
	local message = page:capture([[(?s)<span class="error"[^>]*>(.*?)</span>]])
	if not message then
		return
	end
	if text.matches(message, [[(?i)No slots for free users in your area at the moment]]) then
		fail.unavailable("Upstore: no slots for free users at the moment", 10)
	end
	if text.matches(message, [[(?is)Under maintenance.*Free downloads are not available at the moment]]) then
		fail.unavailable("Upstore is under maintenance", 30)
	end
	message = string.match(text.decode_entities(text.replace(message, [[<[^>]*>]], " ")), "^%s*(.-)%s*$")
	fail.unavailable("Upstore: " .. message, 5)
end

local function free_file(page)
	refused(page)
	local slow = form.matching(page, [[(?i)value="Slow download"]])
	if slow then
		wait(TERMS_WAIT)
		local terms = http.get(SITE .. "/main/acceptterms/?s=" .. url.encode(slow:get("s") or "") .. "&ajax=1")
		local stamp = terms:capture([[name=t\]'\)\.val\('(\d+)]]) or fail.outdated("download token")
		local ending = terms:capture([[\+'(.*?)']]) or fail.outdated("download token")
		slow:set("t", stamp)
		slow:set("h", string.sub(slow:get("h") or "", 1, 10) .. ending)
		wait(TERMS_WAIT)
		page = http.submit(slow)
		refused(page)
	end
	local last = form.matching(page, [[(?i)value="Get download link"]])
	if last then
		local key = page:matches([[(?i)hcaptcha]]) and page:capture([=[(?i)sitekey['"]?\s*[:=]\s*['"]([^'"]+)['"]]=])
		if key then
			local started = os.time()
			local answer = captcha.hcaptcha(key, page.url)
			-- The countdown runs while the captcha is being answered.
			local countdown = (tonumber(page:capture([[var sec = (\d+)]])) or DEFAULT_COUNTDOWN) + 1
			local left = countdown - (os.time() - started)
			if left > 0 then
				wait(left)
			end
			last:set("kpw", "spam")
			last:set("antispam", "spam")
			last:set("g-recaptcha-response", answer)
			last:set("h-captcha-response", answer)
		end
		page = http.submit(last)
	end
	local file = page:capture([[<div style="margin: 10px auto 20px" class="center">\s*<a href="(https?://[^<>"]*?)"]])
		or page:capture([[(?i)"(https?://d\d+\.[^/"]+/l/[^<>"]*?)"]])
	if not file then
		refused(page)
		fail.outdated("link to the file")
	end
	return file, page.url
end

-- The address of the file for a premium user. The first request must not follow redirects:
-- with direct downloads switched on it leads to the file.
local function premium_file(link)
	http.set_cookie(SITE, "lang=en; Path=/")
	local first = http.request({ url = SITE .. "/" .. link.id, redirects = false })
	local target = first:header("location")
	if target and text.matches(target, [[(?i)^https?://d\d+\.]]) then
		return target
	end
	local answer = http.request({
		url = SITE .. "/load/premium/",
		method = "POST",
		form = { js = "1", hash = link.id },
		headers = { ["X-Requested-With"] = "XMLHttpRequest" },
	})
	errors.check(answer)
	local data = answer:json()
	local file = type(data) == "table" and data.ok
	if type(file) ~= "string" or file == "" then
		fail.outdated("address of the file")
	end
	return file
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
	local name = shown(page)
	local file, referer = free_file(page)
	return { url = file, file_name = name, referer = referer }
end

-- The end of the premium time on the statistics page, a day later as the day itself counts.
local function premium_end(page)
	local day = page:capture([[premium till\s*(\d{1,2}/\d{1,2}/\d{2})]])
		or page:capture([[premium till\s*([a-zA-Z.]+\s*\d{1,2}\s*,\s*\d{4})]])
	if not day then
		return nil
	end
	day = string.gsub(string.gsub(day, "%.", ""), "%s*,%s*", ", ")
	local seconds = text.date(day)
	return seconds and seconds + 86400
end

function login(credentials)
	http.set_cookie(SITE, "lang=en; Path=/")
	local page = http.get(SITE .. "/account/login/")
	local entry = form.matching(page, [[(?i)action="[^"]*/login]]) or fail.outdated("login form")
	if page:matches([[/captcha/\?\d+]]) then
		-- The login wants a picture code.
		fail.captcha_required()
	end
	entry:set("email", credentials.username)
	entry:set("password", credentials.password)
	page = http.submit(entry)
	if page:matches([[>\s*Wrong email or password\.\s*<]]) then
		fail.invalid_credentials()
	end
	if page:matches([[/captcha/\?\d+]]) then
		fail.captcha_required()
	end
	if not page:matches([[account/logout/?"]]) then
		fail.invalid_credentials()
	end
	local stats = http.get(SITE .. "/stat/download/?lang=en")
	local info = { kind = "premium" }
	if not stats:contains("eternal premium") then
		info.valid_until = premium_end(stats)
		if not info.valid_until and not stats:contains("unlimited premium") then
			return { kind = "free" }
		end
	end
	local used = stats:captures([[Downloaded in last \d+ hours: ([0-9.]+) of ([0-9.]+) GB]])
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
