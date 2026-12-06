-- rootz.so
--
-- File page (a token for the API) -> the API tells name, size and the file's number -> the
-- download is a request to the API with the same token.

local function file(link)
	local site = "https://" .. text.capture(link.url, [[^https?://([^/]+)]])
	local page = http.get(site .. "/d/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	local token = page:capture([[pageToken\\"\s*:\s*\\"([^\\]+)]]) or fail.outdated("page token")
	local answer = http.request({
		url = site .. "/api/files/download-by-short/" .. link.id,
		headers = { ["X-Page-Token"] = token, Referer = page.url },
	})
	if answer.status == 404 then
		fail.offline()
	end
	local decoded = answer:json()
	local data = type(decoded) == "table" and decoded.data
	if type(data) ~= "table" then
		fail.outdated("file data")
	end
	if data.status == "deleted" then
		fail.offline()
	end
	return data, token, site
end

function check(link)
	local data = file(link)
	return { name = data.fileName, size = tonumber(data.size) }
end

function resolve(link)
	local data, token, site = file(link)
	if data.fileId == nil or data.fileId == "" then
		fail.outdated("number of the file")
	end
	return {
		url = site .. "/api/files/proxy-download/" .. tostring(data.fileId),
		file_name = data.fileName,
		referer = site .. "/d/" .. link.id,
		headers = { ["X-Page-Token"] = token },
	}
end
