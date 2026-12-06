-- wetransfer.com
--
-- A transfer holds one or more files; its link is a folder, and a file inside it is linked as
-- <transfer link>?file=<file id>. Short links (we.tl/...) redirect to the transfer link.
--
-- The site's own API tells what a transfer holds (prepare-download) and hands out the
-- address of a file (download). Both want the security hash of the link, the recipient where
-- the link names one, and the password of a protected transfer.
--
-- Boards (boards.wetransfer.com) are only open to the mobile apps and are not supported.

local SITE = "https://wetransfer.com"
local PASSWORD_TRIES = 3

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

-- The ids of a transfer link: the transfer, the recipient (or nil) and the security hash.
local function ids_of(address)
	local found = text.captures(address, [[(?i)/downloads/([a-f0-9]{46})/(?:([a-f0-9]{46})/)?([a-f0-9]{4,12})]])
	if not found then
		return nil
	end
	return { transfer = found[1], recipient = is_text(found[2]) and found[2] or nil, hash = found[3] }
end

-- Opens the transfer page like a visitor who has accepted the terms, and returns the ids
-- of the link and what the page tells the API calls.
local function open(link)
	http.set_cookie(SITE, "wt_tandc=20240117%3A1; Path=/")
	http.set_cookie(SITE, "wt_lang=en; Path=/")
	local page = http.get(link.url)
	if page.status == 404 or page.status == 410 or page.status == 503 then
		fail.offline()
	end
	local ids
	if link.short then
		-- A short link that leads anywhere but to a transfer is dead.
		ids = ids_of(page.url) or fail.offline()
	else
		ids = { transfer = string.lower(link.transfer), recipient = link.recipient, hash = string.lower(link.hash) }
	end
	ids.csrf = page:capture([[name\s*=\s*"csrf-token"\s*content\s*=\s*"([^"]*)"]])
	ids.user = page:capture([[user\s*:\s*\{\s*"key"\s*:\s*"([^"]*)"]])
	return ids
end

local function call(ids, action, body)
	local headers = {
		Accept = "application/json",
		Origin = SITE,
		["X-Requested-With"] = "XMLHttpRequest",
	}
	if is_text(ids.csrf) then
		headers["X-CSRF-Token"] = ids.csrf
	end
	body.security_hash = ids.hash
	body.recipient_id = ids.recipient
	local page = http.request({
		url = SITE .. "/api/v4/transfers/" .. ids.transfer .. "/" .. action,
		method = "POST",
		headers = headers,
		json = body,
	})
	if page.status == 404 then
		fail.offline()
	end
	local answer = page:json()
	return page, type(answer) == "table" and answer or {}
end

-- What the transfer holds, and the password that opened it. Without `may_ask` a protected
-- transfer gives nil.
local function contents(link, ids, may_ask)
	local password = nil
	local protected = false
	for try = 0, PASSWORD_TRIES do
		local page, answer = call(ids, "prepare-download", { password = password })
		protected = protected or answer.password_protected == true
		-- The site answers a wrong password with an error.
		local locked = protected and (password == nil or page.status ~= 200)
		if not locked then
			if page.status ~= 200 then
				fail.unexpected_status(page.status)
			end
			if answer.state ~= "downloadable" or type(answer.items) ~= "table" then
				fail.offline()
			end
			return answer, password
		end
		if not may_ask then
			return nil
		end
		if try < PASSWORD_TRIES then
			password = ask.password(SITE .. "/downloads/" .. ids.transfer, { wrong = try > 0 })
		end
	end
	fail.password_required()
end

local function file_in(transfer, id)
	for _, item in transfer.items do
		if type(item) == "table" and item.id == id then
			-- A name may carry the folders the sender uploaded it in.
			local name = is_text(item.name) and string.match(item.name, "([^/]+)$") or nil
			return { name = name, size = tonumber(item.size) }
		end
	end
	fail.offline()
end

function check(link)
	if not link.file then
		return nil
	end
	local transfer = contents(link, open(link), false)
	-- A protected transfer tells nothing before its password is typed.
	return transfer and file_in(transfer, string.lower(link.file)) or {}
end

function resolve(link)
	if not link.file then
		fail.outdated("a transfer is not a file")
	end
	local ids = open(link)
	local id = string.lower(link.file)
	local transfer, password = contents(link, ids, true)
	file_in(transfer, id)
	local page, answer = call(ids, "download", {
		intent = "single_file",
		file_ids = { id },
		domain_user_id = ids.user,
		password = password,
	})
	local message = is_text(answer.message) and answer.message or answer.error
	if page.status == 403 then
		if message == "invalid_transfer_password" then
			fail.password_required()
		elseif is_text(message) and string.find(string.lower(message), "no download access", 1, true) then
			-- The sender wants to know who downloads: only logged-in users get the file.
			fail.account_required()
		end
		fail.unavailable("WeTransfer: " .. (is_text(message) and message or "access denied"), 30)
	end
	if answer.error == "invalid_transfer" then
		fail.offline()
	end
	if not is_text(answer.direct_link) then
		fail.unavailable("WeTransfer: " .. (is_text(message) and message or "no download address"), 10)
	end
	-- No file name: the server names the file, at times as an archive around it.
	return { url = answer.direct_link, max_connections = 1 }
end

function folder(link)
	if link.file then
		return nil
	end
	local ids = open(link)
	local transfer = contents(link, ids, true)
	local base = SITE .. "/downloads/" .. ids.transfer .. "/"
	if ids.recipient then
		base ..= ids.recipient .. "/"
	end
	base ..= ids.hash .. "?file="
	local links = {}
	for _, item in transfer.items do
		if type(item) == "table" and is_text(item.id) and text.matches(item.id, [[^[a-f0-9]+$]]) then
			table.insert(links, base .. item.id)
		end
	end
	local name = is_text(transfer.display_name) and transfer.display_name or nil
	return { links = links, package = name }
end
