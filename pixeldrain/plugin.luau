-- pixeldrain.com
--
-- File:   /api/file/<id>/info (name, size, availability) -> /api/file/<id>?download
-- List:   /api/list/<id> -> one file link per entry
--
-- Uses the documented public API only.

local API = "https://pixeldrain.com/api"

-- Waits when pixeldrain limits free downloads of a file, in minutes.
local LIMIT_WAIT = 60

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[A-Za-z0-9]+$]]) then
		fail.outdated(what)
	end
	return value
end

-- The JSON answer of an API call; fails if the file or list is gone.
local function api(path)
	local page = http.get(API .. path)
	local answer = page:json()
	if type(answer) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if answer.success == false then
		if answer.value == "not_found" or page.status == 404 then
			fail.offline()
		end
		fail.unavailable("pixeldrain: " .. tostring(answer.message or answer.value), LIMIT_WAIT)
	end
	return answer
end

local function info(link)
	return api("/file/" .. token(link.id, "file id") .. "/info")
end

function check(link)
	if link.list then
		return nil
	end
	local file = info(link)
	return { name = file.name, size = file.size }
end

function resolve(link, ctx)
	local file = info(link)
	-- Pixeldrain asks for a captcha in its own player when a file was downloaded too much;
	-- that cannot be done here, so the download waits and tries again.
	if type(file.availability) == "string" and file.availability ~= "" then
		fail.unavailable("pixeldrain: " .. tostring(file.availability_message or file.availability), LIMIT_WAIT)
	end
	if file.can_download == false then
		fail.premium_required()
	end
	return { url = API .. "/file/" .. link.id .. "?download", file_name = file.name }
end

function folder(link)
	if not link.list then
		return nil
	end
	local list = api("/list/" .. token(link.list, "list id"))
	local links = {}
	for _, file in list.files or {} do
		if type(file) == "table" and type(file.id) == "string" then
			table.insert(links, "https://pixeldrain.com/u/" .. token(file.id, "file id in the list"))
		end
	end
	return links
end
