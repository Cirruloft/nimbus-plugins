-- uploadg.com
--
-- The page of a shared link carries its data as JSON (`window.bootstrapData`): the file, the
-- Turnstile key and the countdown. Once the site has checked the captcha answer, the file is
-- at an API address. The check wants the XSRF token the site hands out as a cookie.

local SITE = "https://uploadg.com"

local function part(value, name)
	local found = type(value) == "table" and value[name]
	return type(found) == "table" and found or nil
end

-- The page of the link, its data, the shared link and its file.
local function shared(link)
	local page = http.get(SITE .. "/drive/s/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	local raw = page:capture([[(?s)window\.bootstrapData = (\{.*?\});]]) or fail.outdated("page data")
	local data = json.decode(raw)
	local share = part(part(part(data, "loaders"), "shareableLinkPage"), "link") or fail.outdated("page data")
	local entry = part(share, "entry") or fail.offline()
	if type(entry.deleted_at) == "string" or type(entry.deleted_at) == "number" then
		fail.offline()
	end
	return page, data, share, entry
end

local function name_of(entry)
	return type(entry.name) == "string" and entry.name or nil
end

function check(link)
	local _, _, _, entry = shared(link)
	return { name = name_of(entry), size = tonumber(entry.file_size) }
end

function resolve(link)
	local page, data, share, entry = shared(link)
	local ads = part(part(data, "settings"), "ads") or {}
	local key = type(ads.turnstile_site_key) == "string" and ads.turnstile_site_key ~= "" and ads.turnstile_site_key
		or fail.outdated("Turnstile key")
	local xsrf = http.cookie(SITE, "XSRF-TOKEN") or fail.outdated("XSRF token")
	if type(entry.hash) ~= "string" or share.id == nil then
		fail.outdated("file id")
	end
	local started = os.time()
	local answer = captcha.turnstile(key, page.url)
	-- The countdown runs while the captcha is being answered.
	local left = (tonumber(ads.download_countdown_seconds) or 0) - (os.time() - started)
	if left > 0 then
		wait(left)
	end
	local verdict = http.request({
		url = SITE .. "/api/v1/turnstile/verify",
		method = "POST",
		headers = { Accept = "application/json", ["x-xsrf-token"] = url.decode(xsrf) },
		json = { token = answer },
	}):json()
	if type(verdict) ~= "table" or verdict.success ~= true then
		fail.unavailable("UploadG did not accept the captcha", 1)
	end
	local file = SITE
		.. "/api/v1/file-entries/download/"
		.. entry.hash
		.. "?shareable_link="
		.. url.encode(tostring(share.id))
		.. "&password=null"
	return { url = file, file_name = name_of(entry), referer = SITE .. "/" }
end
