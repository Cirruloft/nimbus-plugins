-- swiftuploads.com, uploadzap.com, akirabox.com, filearn.top, up4share.org
--
-- The file page shows name and size. Two forms follow, the second at times with a captcha
-- (the page's settings say so); then the site generates the link to the file for the
-- visitor that passed them (it reads that from cookies and the page's CSRF token).

local function host_of(link)
	return string.lower(text.capture(link.url, [[(?i)^https?://(?:www\.)?([^/:?#]+)]]) or "swiftuploads.com")
end

local function file_page(link)
	local page = http.get("https://" .. host_of(link) .. "/" .. link.id .. "/file")
	if page.status == 404 then
		fail.offline()
	end
	return page
end

local function shown(page)
	local name = page:capture([[span class="text-break h3"[^>]*>([^<]+)]])
	local size = page:capture([[>\s*Size\s*:\s*</span>([^<]+)</p>]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name, size and text.size(size)
end

local function send(step, headers)
	return http.request({ url = step.action, method = "POST", form = step:fields(), headers = headers })
end

function check(link)
	local name, size = shown(file_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local host = host_of(link)
	local site = "https://" .. host
	local headers = { Origin = "https://www." .. host }
	local page = file_page(link)
	local name = shown(page)
	local first = form.with_field(page, "method") or fail.outdated("download form")
	http.set_cookie(site, "adb=1; Path=/")
	page = send(first, headers)
	local second = form.find(page, "down_2Form") or form.matching(page, "<form") or fail.outdated("download form")
	local raw = page:capture([[(?s)const downloadConfig = (\{.*?\})\s]]) or fail.outdated("download settings")
	local config = json.decode(raw)
	if type(config) == "table" and tonumber(config.captcha) == 1 then
		local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("captcha key")
		if page:contains('class="h-captcha"') then
			local answer = captcha.hcaptcha(key, page.url)
			second:set("g-recaptcha-response", answer)
			second:set("h-captcha-response", answer)
		else
			second:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
		end
	end
	page = send(second, headers)
	local token = page:capture([[name="csrf-token" content="([^"]+)"]]) or fail.outdated("CSRF token")
	http.set_cookie(site, "rqf=" .. link.id .. "; Path=/")
	local data = http.request({
		url = site .. "/" .. link.id .. "/file/generate",
		method = "POST",
		body = "",
		headers = {
			Accept = "application/json, text/javascript, */*; q=0.01",
			["X-Requested-With"] = "XMLHttpRequest",
			["x-csrf-token"] = token,
			Origin = headers.Origin,
		},
	}):json()
	if type(data) ~= "table" then
		fail.outdated("link to the file")
	end
	if type(data.download_link) ~= "string" or data.download_link == "" then
		local message = data.message or data.error
		if type(message) == "string" and message ~= "" then
			fail.unavailable(host .. ": " .. message, 5)
		end
		fail.outdated("link to the file")
	end
	return { url = data.download_link, file_name = name, referer = page.url }
end
