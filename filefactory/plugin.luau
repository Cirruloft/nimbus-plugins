-- filefactory.com
--
-- Check:    the file page (the current site embeds its data as escaped JSON; some files are
--           only on classic.filefactory.com, which the page redirects to) -> name, size.
-- Free:     the page's "Slow Download" or "Start Download" link after its countdown, or
--           POST /api/download/initiate with the page's request token.
-- Premium:  the file link answers with the file itself, or initiate with type "premium".
-- Accounts: POST /api/auth (password sign-in), then the account page for premium.

local SITE = "https://www.filefactory.com"
local DEFAULT_DELAY = 60

-- A value from the page's (possibly escaped) JSON data.
local function json_string(page, key)
	return page:capture([[\\?"]] .. key .. [[\\?"\s*:\s*\\?"(.*?)\\?"]])
end

local function json_number(page, key)
	return tonumber(page:capture([[\\?"]] .. key .. [[\\?"\s*:\s*(\d+)]]))
end

local function json_bool(page, key)
	local value = page:capture([[\\?"]] .. key .. [[\\?"\s*:\s*(true|false)]])
	if value == nil then
		return nil
	end
	return value == "true"
end

local function file_url(link)
	return SITE .. "/file/" .. link.id
end

-- The file page, after the redirect to the classic site if there is one; nil and the
-- address if the link answers with the file itself (a premium session).
local function file_page(link)
	local probe = http.probe(file_url(link))
	local attachment = text.matches(probe:header("content-disposition") or "", [[(?i)attachment]])
	if attachment or not text.matches(probe:header("content-type") or "text/html", [[(?i)text/html]]) then
		return nil, probe.url
	end
	local page = http.get(file_url(link))
	local classic = page:capture([[NEXT_REDIRECT;replace;(https://classic\.filefactory\.com/file/[a-z0-9]+)]])
	if classic then
		page = http.get(classic)
	end
	errors.check(page)
	local kind = url.query(page.url, "type")
	if kind == "rate_limit" then
		fail.wait(tonumber(url.query(page.url, "minutesLeft")) or 30)
	end
	if json_bool(page, "requiresPremium") and not json_bool(page, "userIsPremium") then
		fail.premium_required()
	end
	if json_bool(page, "requiresPassword") then
		fail.unavailable("FileFactory: password-protected files are not supported yet", 60)
	end
	return page
end

local function info(page)
	local name = json_string(page, "disp_filename")
		or page:capture([[class\s*=\s*"file-name"[^>]*>\s*(.+?)\s*</]])
		or page:capture([[id="file_name"[^>]*>\s*<h2>([^<]+)</h2>]])
	local size = json_number(page, "size")
	if not size then
		local shown = page:capture([[class\s*=\s*"file-meta"[^>]*id\s*=\s*"file_info"[^>]*>\s*([0-9. GMKB]+)]])
			or page:capture([[id="file_info"[^>]*>(\d+[^<]+) uploaded]])
		size = shown and text.size(text.capture(shown, [[([\d.,]+\s*[KMGT]?B)]]) or shown)
	end
	return { name = name and text.decode_entities(name), size = size }
end

local function initiate(link, page, kind)
	local answer = http.request({
		url = SITE .. "/api/download/initiate",
		method = "POST",
		json = { hash = link.id, token = json_string(page, "requestToken"), type = kind },
	})
	errors.check(answer)
	if answer.status == 400 or answer.status == 401 then
		fail.account_unavailable("FileFactory: the session ended", 1)
	end
	local data = answer:json()
	local file = type(data) == "table" and (data.url or data.downloadUrl)
	if type(file) ~= "string" or file == "" then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.outdated("download URL from /api/download/initiate")
	end
	return file, data.filename
end

function check(link)
	local page = file_page(link)
	if not page then
		return nil
	end
	return info(page)
end

function resolve(link, ctx)
	local page, direct = file_page(link)
	if not page then
		return { url = direct }
	end
	local name = info(page).name
	local premium = ctx.mode == "account" or json_bool(page, "userIsPremium") == true
	local file = page:capture([[data-href\s*=\s*"([^"]+)"\s*>\s*Slow Download]])
		or page:capture([[href="(https?://[^"]+)"[^>]*>\s*Start Download]])
		or page:capture([[id="download-premium"[^>]*>\s*<a href="(https?://[^"]+)"]])
	if file then
		if not premium then
			wait(tonumber(page:capture([[countdown_clock"\s*data-delay\s*=\s*"(\d+)"]])) or DEFAULT_DELAY)
		end
		return { url = page:join(text.decode_entities(file)), file_name = name, referer = page.url }
	end
	local initiated, file_name = initiate(link, page, premium and "premium" or "free")
	return { url = initiated, file_name = file_name or name, referer = page.url }
end

function login(credentials)
	http.get(SITE .. "/signin")
	http.set_cookie(SITE, "recaptcha-verified=true; Path=/")
	local answer = http.request({
		url = SITE .. "/api/auth",
		method = "POST",
		json = {
			action = "auth:signIn",
			args = {
				provider = "password",
				params = { email = credentials.username, password = credentials.password, flow = "signIn" },
			},
		},
	})
	if answer.status == 400 or answer.status == 401 or text.matches(answer.url, [[CredentialsSignin]]) then
		fail.invalid_credentials()
	end
	local data = answer:json()
	local token = type(data) == "table" and (data.token or (type(data.tokens) == "table" and data.tokens.token))
	if not token then
		if answer.status >= 400 then
			fail.unexpected_status(answer.status)
		end
		fail.invalid_credentials()
	end
	session.set("token", tostring(token))

	-- The account page shows the membership as data.
	local account = http.get(SITE .. "/account/")
	local member = account:capture([[member_type\\?"?\s*:\s*\\?"([^"\\]+)]]) or ""
	local ends = tonumber(account:capture([[premium_ends\\?"?\s*:\s*\\?"?(\d+)]]))
	local lifetime = text.matches(member, [[(?i)lifetime]]) or account:matches([[(?i)>\s*Lifetime Member\s*<]])
	if lifetime then
		return { kind = "premium" }
	end
	if text.matches(member, [[(?i)premium]]) or account:matches([[(?i)Premium valid until]]) or (ends and ends > os.time()) then
		return { kind = "premium", valid_until = ends }
	end
	return { kind = "free" }
end
