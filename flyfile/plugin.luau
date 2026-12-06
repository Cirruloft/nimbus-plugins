-- flyfile.app
--
-- The API describes the file. A download is assigned to a file server after a Turnstile check;
-- videos whose uploader switched downloads off come as the HLS stream of the player.

local SITE = "https://flyfile.app"
local API = "https://api.flyfile.app/api"
-- The Turnstile widget of the download page.
local SITE_KEY = "0x4AAAAAADQoQ3fUclo7VmxF"

local function described(link)
	local answer = http.get(API .. "/public/file/" .. link.id)
	if answer.status == 404 then
		fail.offline()
	end
	local data = answer:json()
	if type(data) ~= "table" or type(data.name) ~= "string" then
		fail.outdated("file data")
	end
	return data
end

local function stream_only(data)
	return type(data.videoSettings) == "table" and data.videoSettings.disableDownload == true
end

-- The size of the best finished quality of a video.
local function stream_size(data)
	local qualities = type(data.videoAsset) == "table" and data.videoAsset.qualities
	local best
	for _, quality in ipairs(type(qualities) == "table" and qualities or {}) do
		local size = tonumber(quality.sizeBytes)
		if string.upper(tostring(quality.status)) == "READY" and size and (not best or size > best) then
			best = size
		end
	end
	return best
end

-- A server and a token for it, as both kinds of assignment answer.
local function assigned(answer)
	local data = answer:json()
	if type(data) ~= "table" or type(data.url) ~= "string" or type(data.token) ~= "string" then
		local message = type(data) == "table" and data.message
		fail.unavailable("Flyfile: " .. tostring(message or "no server was assigned"), 5)
	end
	return data.url, data.token
end

function check(link)
	local data = described(link)
	return { name = data.name, size = stream_only(data) and stream_size(data) or tonumber(data.size) }
end

function resolve(link)
	local data = described(link)
	local status = tostring(data.status)
	if string.upper(status) ~= "READY" then
		fail.unavailable("Flyfile: the file is " .. string.lower(status), 30)
	end
	local id = type(data.token) == "string" and data.token or link.id
	local page_url = SITE .. "/download/" .. id
	if stream_only(data) then
		local server, token = assigned(http.get(API .. "/streaming/assign/" .. id))
		return { url = server .. "/hls/" .. token .. "/master.m3u8", stream = "hls", file_name = data.name }
	end
	local headers = { Accept = "application/json, text/plain, */*", Origin = SITE, Referer = page_url }
	local started = http.request({ url = API .. "/download/nonce", method = "POST", headers = headers, body = "" })
	if started.status ~= 200 then
		local told = started:json()
		fail.unavailable("Flyfile: " .. tostring(type(told) == "table" and told.message or started.status), 5)
	end
	local server, token = assigned(http.request({
		url = API .. "/download/assign/" .. id,
		method = "POST",
		headers = headers,
		json = {
			hasAdblock = false,
			nonce = "",
			quality = "original",
			turnstileToken = captcha.turnstile(SITE_KEY, page_url),
		},
	}))
	return { url = server .. "/download/" .. token, file_name = data.name, referer = page_url }
end
