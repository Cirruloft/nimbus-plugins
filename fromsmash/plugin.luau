-- fromsmash.com (Smash)
--
-- A transfer holds one or more files; its link is a folder, and a file inside it is linked as
-- <transfer link>?file=<file id>.
--
-- The site's API (under fromsmash.co) works with the token of a visitor account it creates on
-- request. It first tells in which region a transfer lives, then lists the files there nine at
-- a time and hands out the address of a file. The password of a protected transfer travels
-- Base64-coded in a header.

local IAM = "https://iam.eu-central-1.fromsmash.co/account"
local LINKS = "https://link.fromsmash.co/target/"
local VERSION = "version=07-2020"
local PAGE_SIZE = 9
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

-- The site a link is on: transfers of a team have their own subdomain.
local function site_of(link)
	local host = string.match(link.url, "^%a+://([^/?#:]+)")
	return "https://" .. string.lower(host or "fromsmash.com")
end

local function headers_for(site, token, password)
	local headers = {
		Accept = "application/json, text/plain, */*",
		Origin = site,
		Referer = site,
	}
	if token then
		headers.Authorization = "Bearer " .. token
	end
	if password then
		headers["Smash-Authorization"] = text.base64_encode(password)
	end
	return headers
end

-- The token of a new visitor account.
local function visitor_token(site)
	local headers = headers_for(site)
	headers["Content-Type"] = "application/json"
	local page = http.request({ url = IAM, method = "POST", headers = headers, body = "{}" })
	local answer = page:json()
	local account = type(answer) == "table" and answer.account
	local token = type(account) == "table" and type(account.token) == "table" and account.token.token
	if not is_text(token) then
		fail.unavailable("Smash gave no visitor token", 10)
	end
	return token
end

-- Where a transfer lives: its id and the API of its region.
local function target_of(link, site, token)
	local name = url.decode(link.id)
	local host = string.match(site, "^https://(.+)$")
	local page = http.request({
		url = LINKS .. host .. "%2F" .. url.encode(name) .. "?version=10-2019",
		headers = headers_for(site, token),
	})
	local answer = page:json()
	local target = type(answer) == "table" and answer.target
	if type(target) ~= "table" or not is_text(target.url) then
		if page.status == 404 or page.status == 200 then
			fail.offline()
		end
		fail.unexpected_status(page.status)
	end
	local region = string.match(string.lower(target.url), "^https://([a-z0-9.-]+%.fromsmash%.co)")
		or fail.outdated("transfer region")
	return { id = is_text(target.target) and target.target or name, api = "https://" .. region }
end

-- Opens a transfer: what the API calls need, and the transfer's title. Without `may_ask` a
-- protected transfer gives nil.
local function open(link, may_ask)
	local site = site_of(link)
	local token = visitor_token(site)
	local target = target_of(link, site, token)
	local base = target.api .. "/transfer/" .. url.encode(target.id)
	local password = nil
	for try = 0, PASSWORD_TRIES do
		local page = http.request({ url = base .. "/preview?" .. VERSION, headers = headers_for(site, token, password) })
		if page.status == 404 then
			fail.offline()
		end
		if page.status ~= 403 then
			local answer = page:json()
			local transfer = type(answer) == "table" and answer.transfer
			if type(transfer) ~= "table" then
				fail.unexpected_status(page.status)
			end
			if not is_text(transfer.status) or string.lower(transfer.status) ~= "uploaded" then
				fail.offline()
			end
			return {
				site = site,
				base = base,
				headers = headers_for(site, token, password),
				title = is_text(transfer.title) and transfer.title or nil,
			}
		end
		if not may_ask then
			return nil
		end
		if try < PASSWORD_TRIES then
			password = ask.password(site .. "/" .. link.id, { wrong = try > 0 })
		end
	end
	fail.password_required()
end

-- Calls `visit` with every file of the transfer until it returns true.
local function each_file(transfer, visit)
	local start = nil
	-- A bound for a list that never ends.
	for _ = 1, 2000 do
		local address = transfer.base .. "/files/preview?" .. VERSION .. "&limit=" .. PAGE_SIZE
		if start then
			address ..= "&start=" .. url.encode(start)
		end
		local page = http.request({ url = address, headers = transfer.headers })
		local answer = page:json()
		local files = type(answer) == "table" and answer.files
		if type(files) ~= "table" then
			fail.outdated("file list")
		end
		for _, file in files do
			if type(file) == "table" and visit(file) then
				return
			end
		end
		start = answer.next
		if not is_text(start) or #files < PAGE_SIZE then
			return
		end
	end
end

-- A name may carry the folders the sender uploaded the file in.
local function name_of(file)
	return is_text(file.name) and string.match(file.name, "([^/]+)$") or nil
end

-- The address of the file a link names, with what the API says about the file.
local function download_of(link, transfer)
	local headers = table.clone(transfer.headers)
	headers["Content-Type"] = "application/json"
	local page = http.request({
		url = transfer.base .. "/urls?" .. VERSION,
		method = "PUT",
		headers = headers,
		json = { files = { { id = link.file } } },
	})
	if page.status == 404 then
		fail.offline()
	end
	local answer = page:json()
	local listed = type(answer) == "table" and type(answer.transfer) == "table" and answer.transfer.files
	local file = type(listed) == "table" and listed[1]
	if type(file) ~= "table" or not is_text(file.url) then
		fail.unavailable("Smash gave no download address", 10)
	end
	return file
end

function check(link)
	if not link.file then
		return nil
	end
	local transfer = open(link, false)
	if not transfer then
		-- A protected transfer tells nothing before its password is typed.
		return {}
	end
	local file = download_of(link, transfer)
	local name, size = name_of(file), tonumber(file.size)
	if not name then
		-- The address came without the file's details: they are in the list.
		each_file(transfer, function(listed)
			if listed.id ~= link.file then
				return false
			end
			name, size = name_of(listed), tonumber(listed.size)
			return true
		end)
	end
	return { name = name, size = size }
end

function resolve(link)
	if not link.file then
		fail.outdated("a transfer is not a file")
	end
	local file = download_of(link, open(link, true))
	return { url = file.url, file_name = name_of(file) }
end

function folder(link)
	if link.file then
		return nil
	end
	local transfer = open(link, true)
	local base = transfer.site .. "/" .. link.id .. "?file="
	local links = {}
	each_file(transfer, function(file)
		if is_text(file.id) and text.matches(file.id, [[^[A-Za-z0-9_-]+$]]) then
			table.insert(links, base .. file.id)
		end
		return false
	end)
	return { links = links, package = transfer.title }
end
