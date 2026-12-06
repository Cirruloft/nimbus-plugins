-- sendgb.com
--
-- A transfer holds one or more files; its link is a folder, and a file inside it is linked as
-- https://www.sendgb.com/download/<id>?file=<selection id> (`file=0` is the only file of a
-- transfer that names none). The site's API lists the files and signs the address of each
-- one; a protected transfer wants its password with every call.

local SITE = "https://www.sendgb.com"
local API = "https://api.sendgb.com/api/download/"
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function listing(link, password)
	local address = API .. link.id
	if password then
		address ..= "?password=" .. url.encode(password)
	end
	local page = http.get(address)
	if page.status == 404 then
		fail.offline()
	end
	local answer = page:json()
	if type(answer) ~= "table" or answer.ok ~= true then
		fail.offline()
	end
	return answer
end

local function is_locked(answer)
	return answer.is_protected == true and answer.is_unlocked ~= true
end

-- The transfer with its files, and the password that opened it. Without `may_ask` a
-- protected transfer gives nil.
local function transfer(link, may_ask)
	local answer = listing(link)
	local password = nil
	if is_locked(answer) then
		if not may_ask then
			return nil
		end
		for try = 1, PASSWORD_TRIES do
			local typed = ask.password(SITE .. "/download/" .. link.id, { wrong = try > 1 })
			local verdict = http.request({
				url = API .. link.id .. "/verify-password",
				method = "POST",
				json = { password = typed },
			}):json()
			if type(verdict) == "table" and verdict.ok == true then
				password = typed
				break
			end
		end
		if not password then
			fail.password_required()
		end
		answer = listing(link, password)
	end
	if type(answer.files) ~= "table" or #answer.files == 0 then
		fail.offline()
	end
	return answer, password
end

-- The file of the transfer that the link names.
local function file_in(link, answer)
	local found
	if link.file == "0" then
		found = #answer.files == 1 and answer.files[1] or nil
	else
		for _, file in answer.files do
			if type(file) == "table" and file.selection_id == link.file then
				found = file
				break
			end
		end
	end
	if type(found) ~= "table" then
		fail.offline()
	end
	local unlocked = found.is_unlocked
	if unlocked == nil then
		unlocked = answer.is_unlocked
	end
	if unlocked ~= true then
		fail.offline()
	end
	return found
end

function check(link)
	if not link.file then
		return nil
	end
	local answer = transfer(link, false)
	if not answer then
		-- A protected transfer tells nothing before its password is typed.
		return {}
	end
	local file = file_in(link, answer)
	return { name = is_text(file.name) and file.name or nil, size = tonumber(file.size) }
end

function resolve(link)
	if not link.file then
		fail.outdated("a transfer is not a file")
	end
	local answer, password = transfer(link, true)
	local file = file_in(link, answer)
	if not is_text(file.key) then
		fail.outdated("file key")
	end
	local address = API .. link.id .. "/presign?key=" .. url.encode(file.key)
	if password then
		address ..= "&password=" .. url.encode(password)
	end
	local signed = http.get(address):json()
	if type(signed) ~= "table" or signed.ok ~= true or not is_text(signed.url) then
		fail.outdated("signed address")
	end
	return { url = signed.url, file_name = is_text(file.name) and file.name or nil }
end

function folder(link)
	if link.file then
		return nil
	end
	local answer = transfer(link, true)
	local base = SITE .. "/download/" .. link.id .. "?file="
	local links = {}
	for _, file in answer.files do
		local id = type(file) == "table" and file.selection_id
		if is_text(id) and text.matches(id, [[^[A-Za-z0-9_-]+$]]) then
			table.insert(links, base .. id)
		end
	end
	if #links == 0 and #answer.files == 1 then
		table.insert(links, base .. "0")
	end
	local name = is_text(answer.transfer_name) and answer.transfer_name or nil
	return { links = links, package = name }
end
