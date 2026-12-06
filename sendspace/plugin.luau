-- sendspace.com
--
-- /file/<id> is a page with the link to the file, at times behind a reCAPTCHA ("Please
-- complete the form below") or a password. /pro/dl/<id> is the file itself.

local SITE = "https://www.sendspace.com"
local PASSWORD_TRIES = 3

local function address(link)
	return SITE .. "/" .. link.kind .. "/" .. link.id
end

local function direct(link)
	return link.kind ~= "file"
end

local function guarded(page)
	return page:matches([[>\s*Please complete the form below]]) and form.matching(page, [[class="g-recaptcha"]])
end

local function file_page(link)
	local page = http.get(address(link))
	if page.status == 404
		or page:matches([[The page you are looking for is\s+not available\. It has either been moved]])
		or page:contains("the file you requested is not available")
	then
		fail.offline()
	end
	return page
end

local function trimmed(value)
	value = value and string.match(text.decode_entities(value), "^%s*(.-)%s*$")
	return value ~= "" and value or nil
end

-- Name and size as the page shows them; sizes come with a decimal comma at times.
local function shown(page)
	local found = page:captures([[(?s)<b>Name:</b>(.*?)<br><b>Size:</b>(.*?)<br>]])
		or page:captures([[(?s)Download: <strong>(.*?)<.*?strong> \((.*?)\)<]])
		or page:captures([[(?s)Download <b>(.*?)<.*?File Size: (.*?)<]])
	local name, size = nil, nil
	if found then
		name, size = found[1], found[2]
	else
		name = page:capture([[<title>Download ([^<>/"]*?) from Sendspace\.com]])
			or page:capture([[<h2 class="bgray"><b>(.*?)</b></h2>]])
			or page:capture([[title="download (.*?)">Click here to start]])
		size = page:capture([[<b>File Size:</b> (.*?)</div>]])
	end
	size = trimmed(size)
	return trimmed(name), size and text.size((string.gsub(size, ",", ".")))
end

-- The message of the page's error box mapped to an error; nothing without a box.
local function refused(page)
	local message = page:capture([[(?s)<div class="errorbox-bad".*?>(.*?)</div>]])
	if not message then
		return
	end
	if string.find(message, "You cannot download more than one file at a time", 1, true) then
		fail.wait(10)
	end
	if string.find(message, "full capacity", 1, true) then
		fail.unavailable("Sendspace: the free service is at full capacity", 5)
	end
	if string.find(message, "this connection has reached the", 1, true) then
		fail.wait(60)
	end
	if text.matches(message, [[reached (?:your )?daily download]]) then
		local left = page:captures([[again in\s*(\d+)h.*?(\d+)m]])
		fail.wait(left and (tonumber(left[1]) * 60 + tonumber(left[2]) + 1) or 60)
	end
	if page:matches([[>The file is not currently available|Our support staff have been notified]]) then
		fail.unavailable("Sendspace: the file is not available at the moment", 30)
	end
end

local function unlocked(page)
	local tries = 0
	while page:contains('name="filepassword"') do
		if tries == PASSWORD_TRIES then
			fail.password_required()
		end
		local entry = form.with_field(page, "filepassword") or fail.outdated("password form")
		entry:set("filepassword", ask.password(page.url, { wrong = tries > 0 }))
		tries += 1
		page = http.submit(entry)
	end
	return page
end

function check(link)
	if direct(link) then
		local answer = http.probe(address(link))
		if answer.status >= 400 or string.find(answer:header("content-type") or "", "text/html", 1, true) then
			fail.offline()
		end
		return { name = answer:file_name(), size = answer:file_size() }
	end
	local page = file_page(link)
	if guarded(page) then
		-- Name and size show only after the captcha.
		return nil
	end
	local name, size = shown(page)
	return { name = name, size = size }
end

function resolve(link)
	if direct(link) then
		return { url = address(link) }
	end
	local page = file_page(link)
	local guard = guarded(page)
	if guard then
		local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or fail.outdated("reCAPTCHA key")
		guard:set("g-recaptcha-response", captcha.recaptcha_v2(key, page.url))
		page = http.submit(guard)
		if guarded(page) then
			fail.unavailable("Sendspace did not accept the captcha", 1)
		end
	end
	local name = shown(page)
	if page:contains("You have reached your daily download limit") then
		local left = page:captures([[again in\s*(\d+)h.*?(\d+)m]])
		fail.wait(left and (tonumber(left[1]) * 60 + tonumber(left[2]) + 1) or 60)
	end
	page = unlocked(page)
	refused(page)
	local file = page:capture([[<a id="download_button" href="(https?://.*?)"]])
		or page:capture([[(?i)"(https?://fs\d+n\d+\.sendspace\.com/dl/[a-z0-9]+/[a-z0-9]+/[a-z0-9]+/.*?)"]])
	if not file then
		if page:contains("has reached the 300MB hourly download") then
			fail.wait(60)
		end
		fail.outdated("link to the file")
	end
	return { url = text.decode_entities(file), file_name = name, referer = page.url }
end
