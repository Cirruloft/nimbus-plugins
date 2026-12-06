-- transfernow.net
--
-- The site's API describes a transfer (metadata) and hands out the address of its download
-- (link). A transfer of one file downloads as that file, a transfer of several files as one
-- ZIP archive. Links sent to a recipient carry a secret, which both calls want back.

local API = "https://www.transfernow.net/api/transfer/downloads"
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function query(link)
	return "?transferId=" .. link.id .. "&userSecret=" .. (link.secret or "") .. "&preview=false"
end

-- What the download of the transfer is: its name and size, the id of the file if there is
-- only one, and whether a password is needed.
local function transfer(link)
	local page = http.get(API .. "/metadata" .. query(link))
	if page.status == 404 then
		fail.offline()
	end
	local data = page:json()
	if type(data) ~= "table" or type(data.files) ~= "table" then
		fail.unexpected_status(page.status)
	end
	if not is_text(data.status) or string.upper(data.status) ~= "ENABLED" or #data.files == 0 then
		fail.offline()
	end
	local size = 0
	for _, file in data.files do
		size += type(file) == "table" and tonumber(file.size) or 0
	end
	local found = { size = size, locked = data.needPassword == true }
	local first = data.files[1]
	if #data.files == 1 and type(first) == "table" and is_text(first.name) then
		found.name = first.name
		found.file = is_text(first.id) and first.id or nil
	else
		found.name = (is_text(data.transferName) and data.transferName or link.id) .. ".zip"
	end
	return found
end

function check(link)
	local found = transfer(link)
	return { name = found.name, size = found.size }
end

function resolve(link)
	local found = transfer(link)
	local address = API .. "/link" .. query(link) .. "&fileId=" .. url.encode(found.file or "")
	for try = 1, PASSWORD_TRIES do
		local asked = address
		if found.locked then
			asked ..= "&password=" .. url.encode(ask.password(link.url, { wrong = try > 1 }))
		end
		local page = http.get(asked)
		local answer = page:json()
		if type(answer) == "table" and is_text(answer.url) then
			return { url = answer.url, file_name = found.name }
		end
		if not (found.locked and page.status == 403) then
			fail.unexpected_status(page.status)
		end
	end
	fail.password_required()
end
