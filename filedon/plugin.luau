-- filedon.co
--
-- The view page carries its data as JSON (`data-page`): the kind of page (`component`) and the
-- file. A download is asked for with the page's CSRF token; the address of the file then
-- shows up in the data of the page's next load.

local SITE = "https://filedon.co"
local PASSWORD_TRIES = 3

local function view(link)
	local page = http.get(SITE .. "/view/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	local raw = page:capture([[data-page="([^"]+)"]]) or fail.outdated("page data")
	local data = json.decode(text.decode_entities(raw))
	if type(data) ~= "table" then
		fail.outdated("page data")
	end
	data.props = type(data.props) == "table" and data.props or {}
	return page, data
end

local function locked(data)
	return string.lower(tostring(data.component)) == "public/view-password"
end

-- The file of an open page; pages that say the file is gone or blocked fail.
local function file_of(data)
	local component = string.lower(tostring(data.component))
	if component == "public/maintenance" then
		fail.unavailable("Filedon is under maintenance", 30)
	end
	if component ~= "public/view" then
		fail.offline()
	end
	local props = data.props
	local file = type(props.sharing) == "table" and props.sharing.files or props.files
	if type(file) ~= "table" then
		fail.offline()
	end
	if file.status ~= nil and string.lower(tostring(file.status)) ~= "active" then
		fail.offline()
	end
	local meta = props.sharing_meta
	if type(meta) == "table" and (meta.is_expired == true or meta.limit_reached == true) then
		fail.offline()
	end
	return file
end

local function send(page, path, body)
	local token = page:capture([[name="csrf-token" content="([^"]+)"]]) or fail.outdated("CSRF token")
	return http.request({
		url = SITE .. path,
		method = "POST",
		headers = {
			["X-Requested-With"] = "XMLHttpRequest",
			["X-CSRF-TOKEN"] = token,
			["Content-Type"] = "application/json",
			Accept = "text/html, application/xhtml+xml",
			Origin = SITE,
		},
		body = body,
		redirects = false,
	})
end

function check(link)
	local _, data = view(link)
	if locked(data) then
		local name = data.props.file_name
		return { name = type(name) == "string" and name ~= "" and name or nil }
	end
	local file = file_of(data)
	return { name = file.name, size = tonumber(file.size) }
end

function resolve(link)
	local page, data = view(link)
	local tries = 0
	while locked(data) do
		if tries == PASSWORD_TRIES then
			fail.password_required()
		end
		local password = ask.password(page.url, { wrong = tries > 0 })
		tries += 1
		send(page, "/view/" .. link.id, json.encode({ password = password }))
		page, data = view(link)
	end
	local file = file_of(data)
	local meta = data.props.sharing_meta
	if type(meta) == "table" and meta.allow_download == false then
		fail.unavailable("Filedon: the uploader has switched downloads off for this file", 360)
	end
	local asked = send(page, "/download/" .. link.id, "{}")
	if asked.status == 429 then
		fail.wait(1)
	end
	if asked.status == 419 then
		fail.unavailable("Filedon: the page's token was not accepted", 1)
	end
	page, data = view(link)
	local flash = type(data.props.flash) == "table" and data.props.flash or {}
	if type(flash.download_url) ~= "string" or flash.download_url == "" then
		local refused = flash.error
		for _, message in pairs(type(data.props.errors) == "table" and data.props.errors or {}) do
			refused = message
			break
		end
		if refused then
			fail.unavailable("Filedon: " .. tostring(refused), 5)
		end
		fail.outdated("address of the file")
	end
	return { url = flash.download_url, file_name = file.name, referer = page.url }
end
