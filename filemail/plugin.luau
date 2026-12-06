-- filemail.com
--
-- A transfer holds one or more files. The API tells them; one file is downloaded as it is,
-- several as the zip archive the site packs. Short links (fil.email) redirect to the transfer.

local SITE = "https://www.filemail.com"

local function transfer_id(link)
	if link.id then
		return link.id
	end
	local answer = http.request({ url = "https://fil.email/" .. link.short, redirects = false })
	local target = answer:header("location") or ""
	return text.capture(target, [[/d/([A-Za-z0-9]+)/?$]]) or fail.offline()
end

-- Name, size, checksum and address of what the transfer downloads as.
local function transfer(link)
	local id = transfer_id(link)
	local answer = http.request({
		url = SITE .. "/api/transfer/get?filesLimit=100&skipreg=false&transferid=" .. id,
		headers = { Accept = "application/json, text/plain, */*" },
	})
	if answer.status == 404 or answer.status == 500 then
		fail.offline()
	end
	local decoded = answer:json()
	local data = type(decoded) == "table" and decoded.transfer
	if type(data) ~= "table" then
		fail.outdated("transfer data")
	end
	if data.isexpired == true then
		fail.offline()
	end
	local files = type(data.files) == "table" and data.files or {}
	if #files == 1 then
		local file = files[1]
		local md5 = type(file.md5) == "string" and text.matches(file.md5, [[^[0-9a-fA-F]{32}$]]) and file.md5
		return {
			name = file.filename,
			size = tonumber(file.filesize),
			checksum = md5 and "md5:" .. string.lower(md5) or nil,
			url = file.downloadurl,
		}
	end
	local message = type(data.message) == "string" and data.message ~= "" and "_" .. data.message or ""
	return { name = id .. message .. ".zip", size = tonumber(data.size), url = data.compressedfileurl }
end

function check(link)
	local found = transfer(link)
	return { name = found.name, size = found.size, checksum = found.checksum }
end

function resolve(link)
	local found = transfer(link)
	if type(found.url) ~= "string" or found.url == "" then
		fail.outdated("link to the file")
	end
	return { url = found.url, file_name = found.name, checksum = found.checksum }
end
