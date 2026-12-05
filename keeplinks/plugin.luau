-- keeplinks.org: a link protector (a link crawler: this script only defines `folder`).
--
-- Protected page -> form "frmprotect" with a reCAPTCHA or hCaptcha -> the user solves it ->
-- the answer page lists the links in "Live Link" and "Direct Link" blocks (elements with the
-- class "numlive nodisplay" or "numdirect nodisplay"). A page protected by a password has a
-- "link-password" field in the same form: the user types it (`ask.password`), up to
-- `PASSWORD_TRIES` times.

local SITE = "https://www.keeplinks.org"

-- How often the user may type a wrong password before the page fails.
local PASSWORD_TRIES = 3

local OWN = { "keeplinks.org", "keeplinks.me", "keeplinks.eu", "keeplinks.co", "kprotector.com" }

local function is_own(url)
	local host = string.lower(text.capture(url, [[^https?://([^/:?#]+)]]) or "")
	for _, domain in OWN do
		if host == domain or string.sub(host, -(#domain + 1)) == "." .. domain then
			return true
		end
	end
	return false
end

-- The answer to the captcha of `page`, or nil if it shows none.
local function solve(page)
	local key = page:capture([[class="h-captcha"[^>]*?data-sitekey="([^"]+)"]])
	if key then
		return "h-captcha-response", captcha.hcaptcha(key, page.url)
	end
	key = page:capture([[data-sitekey="([^"]+)"]])
	if key then
		return "g-recaptcha-response", captcha.recaptcha_v2(key, page.url)
	end
	return nil, nil
end

-- The links of the blocks that list them, else every foreign link of the page.
local function links_of(page)
	local found = {}
	local seen = {}
	local function add(url)
		if not seen[url] then
			seen[url] = true
			table.insert(found, url)
		end
	end
	local blocks = page:capture_all([[(?s)<[a-z]+[^>]+class="num(?:live|direct) nodisplay"[^>]*>(.*?)</[a-z]+>]])
	for _, block in blocks do
		for _, url in text.capture_all(block, [[(https?://[^"'<>\s]+)]]) do
			add(text.decode_entities(url))
		end
	end
	if #found == 0 then
		for _, url in page:links() do
			if not is_own(url) then
				add(url)
			end
		end
	end
	return found
end

function folder(link)
	local page = http.get(SITE .. "/" .. link.kind .. "/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	local tries = 0
	local protect = form.find(page, "frmprotect")
	while protect do
		local locked = protect:get("link-password") ~= nil or page:contains('name="link-password"')
		if locked then
			if tries >= PASSWORD_TRIES then
				fail.password_required()
			end
			protect:set("link-password", ask.password(page.url, { wrong = tries > 0 }))
			tries += 1
		end
		local field, answer = solve(page)
		if field then
			protect:set(field, answer)
		end
		page = http.submit(protect)
		errors.check(page)
		protect = form.find(page, "frmprotect")
		if protect and not locked then
			fail.captcha_cancelled()
		end
	end
	local title = page:capture([[<title>\s*([^<]+?)\s*(?:[-|]\s*Keeplinks[^<]*)?</title>]])
	if title and text.matches(title, [[(?i)^keeplinks]]) then
		title = nil
	end
	return { links = links_of(page), package = title and text.decode_entities(title) }
end
