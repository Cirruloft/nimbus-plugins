-- flyfiles.net
--
-- The start page takes the request for a file's link (`getDownLink`) and answers with short
-- texts: `#downlink|<address>`, `#downlink|#` (too many connections) or `#downlinkCaptcha|0`.
-- Guests solve a reCAPTCHA or hCaptcha first; pages with a picture code cannot be done here.

local SITE = "http://flyfiles.net"

local function file_page(link)
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 or page:matches([[(?i)>\s*File not found!]]) then
		fail.offline()
	end
	return page
end

local function shown(page)
	local found = page:captures([[(?i)id="file_det"[^>]*>\s+(.+) - ([\d.]+ (?:KB|MB|GB|TB))<br>]])
	if not found then
		return nil, nil
	end
	return string.match(text.decode_entities(found[1]), "^%s*(.-)%s*$"), text.size(found[2])
end

-- Asks for the link of the file; the address, or nothing if the answer has none.
local function asked(fields)
	local answer = http.request({ url = SITE .. "/", method = "POST", form = fields, redirects = false })
	if answer:contains("#downlinkCaptcha|0") then
		fail.unavailable("FlyFiles did not accept the captcha", 5)
	end
	if answer:contains("#downlink|#") then
		fail.wait(10)
	end
	return answer:header("location")
		or answer:capture([[#downlink\|(https?://\w+\.flyfiles\.net/\w+/.+)]])
		or answer:capture([[(https?://\S+)]])
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link, ctx)
	local page = file_page(link)
	local name = shown(page)
	if ctx.mode == "account" then
		local file = asked({ getDownLink = link.id }) or fail.outdated("address of the file")
		return { url = file, file_name = name }
	end
	if page:contains("This file available for downloading only for premium users") then
		fail.premium_required()
	end
	local seconds = tonumber(page:capture([[var\s+timeWait\s+=\s+(\d+);]])) or 0
	if seconds > 0 then
		fail.wait(math.ceil(seconds / 60))
	end
	local fields = { getDownLink = link.id, human = "1" }
	local key = page:capture([[(?i)'sitekey'\s*:\s*'([^']+)']])
	if page:matches([["/captcha/[^<>"]*?"]]) then
		fail.captcha_required()
	elseif key and page:contains("ReCaptchaDownload") then
		fields["g-recaptcha-response"] = captcha.recaptcha_v2(key, page.url)
	elseif key and page:matches([[Hu?CaptchaDownload]]) then
		fields["h-captcha-response"] = captcha.hcaptcha(key, page.url)
	end
	-- Without a link the site wants a premium user for this file.
	local file = asked(fields) or fail.premium_required()
	return { url = file, file_name = name, referer = page.url }
end

function login(credentials)
	http.get(SITE .. "/")
	local answer = http.post(SITE .. "/login.html", { user = credentials.username, pass = credentials.password })
	if not answer:contains("#login|1") then
		fail.invalid_credentials()
	end
	local page = http.get(SITE .. "/")
	if not page:contains('"form_logout shadow round_corners"') then
		fail.invalid_credentials()
	end
	local until_time = page:capture([[id="premiumDate"[^>]*>(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})]])
	if not until_time then
		fail.expired()
	end
	return { kind = "premium", valid_until = text.date(until_time) }
end
