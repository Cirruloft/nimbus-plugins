-- cyberdrop.cr
--
-- The API describes a file and names the request that answers with its address.

local SITE = "https://cyberdrop.cr"
local API = "https://api.cyberdrop.cr/api"

local function described(link)
	local answer = http.request({
		url = API .. "/file/info/" .. link.id,
		headers = { Referer = SITE .. "/f/" .. link.id },
	})
	if answer.status == 404 then
		fail.offline()
	end
	local data = answer:json()
	if type(data) ~= "table" then
		-- The API answers with 403 or a page when it is asked too often.
		fail.unavailable("Cyberdrop: the API did not answer", 1)
	end
	return data
end

function check(link)
	local data = described(link)
	return { name = data.name, size = tonumber(data.size) }
end

function resolve(link)
	local data = described(link)
	if type(data.auth_url) ~= "string" then
		fail.outdated("request for the address of the file")
	end
	local referer = SITE .. "/f/" .. link.id
	local signed = http.request({ url = data.auth_url, headers = { Referer = referer } }):json()
	if type(signed) ~= "table" or type(signed.url) ~= "string" or signed.url == "" then
		fail.outdated("address of the file")
	end
	return { url = signed.url, file_name = data.name, referer = referer }
end
