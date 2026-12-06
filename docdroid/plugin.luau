-- docdroid.net
--
-- A document has an API entry (/api/document/<id>) with its file name and whether its owner
-- allows downloads. Its page carries the document's data as JSON, with the download address
-- among its links. A protected document redirects to a password page, which takes the
-- password as JSON with the page's CSRF token and the XSRF token of the site's cookie.

local SITE = "https://www.docdroid.net"
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function is_locked(page)
	return string.find(page.url, "/password", 1, true) ~= nil
end

-- What the API says about a document, or nil where it keeps quiet (protected documents).
local function about(link)
	local page = http.get(SITE .. "/api/document/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	if page.status == 403 then
		return nil
	end
	local answer = page:json()
	local data = type(answer) == "table" and answer.data
	if type(data) ~= "table" then
		fail.unexpected_status(page.status)
	end
	return data
end

local function open(link)
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	return page
end

-- The download address in the data of a document, or in the text of a page.
local function address_in(data, body)
	if type(data) == "table" and type(data.links) == "table" then
		for _, entry in data.links do
			if type(entry) == "table" and is_text(entry.rel) and string.lower(entry.rel) == "download" then
				if is_text(entry.uri) then
					return entry.uri
				end
			end
		end
	end
	local found = text.capture(body, [[(https?://[^/"]+/file/download/[^"'\\]+)]])
	return found and text.decode_entities(found)
end

-- The data a document page carries.
local function page_data(page)
	local raw = page:capture([[json='(\{.*?\})']])
	if not raw then
		return nil
	end
	local data = json.decode(raw) or json.decode(text.decode_entities(raw))
	return type(data) == "table" and data or nil
end

-- Types the password of a protected document and returns the download address.
local function unlock(link, page)
	for try = 1, PASSWORD_TRIES do
		local csrf = page:capture([["csrfToken"\s*:\s*"([^"]+)"]])
		local xsrf = http.cookie(SITE, "XSRF-TOKEN")
		if not csrf or not xsrf then
			fail.outdated("password page")
		end
		local answer = http.request({
			url = page.url,
			method = "POST",
			headers = {
				["Content-Type"] = "application/json;charset=UTF-8",
				["X-Requested-With"] = "XMLHttpRequest",
				["X-CSRF-TOKEN"] = csrf,
				["X-XSRF-TOKEN"] = url.decode(xsrf),
				Origin = SITE,
			},
			-- The form of the page, as its script sends it.
			body = '{"password":'
				.. json.encode(ask.password(SITE .. "/" .. link.id, { wrong = try > 1 }))
				.. ',"errors":{"errors":{}},"busy":true,"successful":false}',
		})
		local data = answer:json()
		local failed = type(data) == "table" and (is_text(data.error) or type(data.error) == "table")
		if not failed and answer.status < 400 then
			-- The right password is answered with the document: its data, or its page.
			local address = address_in(type(data) == "table" and (data.data or data), answer.body)
			if address then
				return address
			end
			if not is_locked(answer) then
				return address_in(page_data(open(link)), "")
			end
		end
	end
	fail.password_required()
end

function check(link)
	local data = about(link)
	if data then
		return { name = is_text(data.filename) and data.filename or nil }
	end
	local page = open(link)
	if is_locked(page) then
		-- A protected document tells nothing before its password is typed.
		return {}
	end
	local title = page:capture([[<h1 class="text-center">([^<>"]+)</h1>]])
		or page:capture([[title>([^<>"]+) - DocDroid</title>]])
	return { name = title and text.decode_entities(title) or nil }
end

function resolve(link)
	local data = about(link)
	local page = open(link)
	local address
	if is_locked(page) then
		address = unlock(link, page)
	else
		address = address_in(page_data(page), page.body)
	end
	if not address then
		if data and data.allow_download == false then
			fail.unavailable("DocDroid: the owner has turned off downloads of this document", 24 * 60)
		end
		fail.outdated("download address")
	end
	return { url = address, file_name = data and is_text(data.filename) and data.filename or nil }
end
