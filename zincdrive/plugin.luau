-- zincdrive.com
--
-- The link's page shows the name (without its ending) and the size. A gateway form and a
-- "proceed" request open the file page; two forms and three countdowns later the site
-- generates the link to the file. Folder links are not files.

local FORM_WAIT = 10
local LAST_WAIT = 27

local function origin(link)
	return "https://" .. string.lower(text.capture(link.url, [[(?i)^https?://(?:www\.)?([^/:?#]+)]]) or "zincdrive.com")
end

local function first_page(link)
	local page = http.get(origin(link) .. "/" .. link.id)
	if page.status == 404 or page:matches([[<title>\s*Download Folder:]]) then
		fail.offline()
	end
	return page
end

local function trimmed(value)
	value = value and string.match(text.decode_entities(value), "^%s*(.-)%s*$")
	return value ~= "" and value or nil
end

local function shown(page)
	local name = page:capture([[<title>\s*Download File:\s*([^<]+?)\s*—\s*ZincDrive\s*</title>]])
		or page:capture([=["name":\s*'([^"']+)']=])
	local size = page:capture([=["contentSize":\s*'(\d+[^"']+)']=])
	return trimmed(name), size and text.size(size)
end

-- The countdown the page shows, or `default` seconds.
local function countdown(page, default)
	return tonumber((page:capture([[(?i)Please wait <span[^>]*>(\d{1,3})</span>]]))) or default
end

-- The link the site generated, or the reason it gives for having none.
local function generated(answer, site)
	local data = answer:json()
	if type(data) ~= "table" then
		fail.outdated("link to the file")
	end
	if type(data.download_link) == "string" and data.download_link ~= "" then
		return data.download_link
	end
	local message = data.message or data.error
	if type(message) == "string" and message ~= "" then
		fail.unavailable(site .. ": " .. message, 5)
	end
	fail.outdated("link to the file")
end

function check(link)
	local name, size = shown(first_page(link))
	return { name = name, size = size }
end

function resolve(link)
	local site = origin(link)
	local page = first_page(link)
	local name = shown(page)
	local token = page:capture([[name="csrf-token" content="([^"]+)"]]) or fail.outdated("CSRF token")
	local gate = form.find(page, "zdForm") or fail.outdated("gateway form")
	gate:set("blocked", "1")
	gate:set("_token", token)
	http.submit(gate)
	local way = http.request({
		url = site .. "/" .. link.id .. "/gateway/proceed",
		method = "POST",
		body = "",
		headers = { ["Content-Type"] = "application/json", Accept = "*/*", Origin = site, ["X-CSRF-TOKEN"] = token },
	}):json()
	if type(way) ~= "table" or way.redirect_url ~= "/" .. link.id .. "/file" then
		fail.outdated("gateway")
	end
	page = http.get(site .. "/" .. link.id .. "/file")
	-- This page shows the name with its ending.
	name = trimmed(page:capture([[>\s*Download File\s*</span><[^>]*>\s*([^<]+)\s*</span>]])) or name
	local one = form.find(page, "down_1Form") or fail.outdated("download form")
	wait(countdown(page, FORM_WAIT))
	page = http.submit(one)
	local two = form.find(page, "down_2Form") or fail.outdated("download form")
	local ticket = two:get("_dlt") or fail.outdated("download ticket")
	wait(countdown(page, FORM_WAIT))
	page = http.submit(two)
	wait(countdown(page, LAST_WAIT))
	local answer = http.request({
		url = site .. "/" .. link.id .. "/file/generate",
		method = "POST",
		form = { _dlt = ticket },
		headers = { ["X-Requested-With"] = "XMLHttpRequest", ["X-CSRF-TOKEN"] = token },
	})
	return { url = generated(answer, string.sub(site, 9)), file_name = name, referer = page.url }
end
