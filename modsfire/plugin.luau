-- modsfire.com
--
-- The file page names the file; the file itself is at /d/<id>. Premium users log in with the
-- site's form and download from the same address without the limits.

local SITE = "https://modsfire.com"

local function file_page(link)
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 or not page:contains("/download/" .. link.id) then
		fail.offline()
	end
	return page
end

-- Name and size as the page shows them.
local function shown(page)
	local name, size = nil, nil
	local found = page:captures([[(?i)class="name-file">([^<>"]+) - (\d+(?:\.\d{1,2})? [A-Za-z]+)</div>]])
	if found then
		name, size = found[1], found[2]
	end
	name = page:capture([[(?i)<title>Download file ([^<>"]+) - First Step - ModsFire\.com</title>]]) or name
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name, size and text.size(size)
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local page = file_page(link)
	local name = shown(page)
	return { url = SITE .. "/d/" .. link.id, file_name = name, referer = page.url }
end

function login(credentials)
	local page = http.get(SITE .. "/login")
	local entry = form.with_field(page, "email") or fail.outdated("login form")
	if page:matches([[(?i)class="[^"]*g-recaptcha]]) then
		local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("reCAPTCHA key")
		entry:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
	end
	entry:set("email", credentials.username)
	entry:set("password", credentials.password)
	entry:set("remember", "on")
	page = http.submit(entry)
	if string.find(page.url, "/protected/2fa", 1, true) then
		-- Accounts with two-factor codes cannot log in here.
		fail.unsupported_account()
	end
	if not page:contains('/logout"') then
		fail.invalid_credentials()
	end
	local premium = http.get(SITE .. "/premium")
	local until_day = premium:capture([[(\d{4}-\d{2}-\d{2})]])
	if not until_day then
		-- The site has nothing for free accounts that a guest does not get.
		fail.unsupported_account()
	end
	return { kind = "premium", valid_until = text.date(until_day) }
end
