-- datoid.cz
--
-- Check:    API get-file-details.
-- Free:     the file page links the download request; it answers with the address of the file
--           or sends the browser on to the request of the "popup" download.
-- Accounts: API login gives a token; files are paid with the account's credit (megabytes).

local API = "https://api.datoid.cz/v1"

-- An API call. `query` is the encoded query; the answer is returned as it is when `lenient`.
local function api(method, query, lenient)
	local data = http.get(API .. "/" .. method .. "?" .. query):json()
	if type(data) ~= "table" then
		fail.unavailable("Datoid: the API did not answer", 3)
	end
	if type(data.error) == "string" and not lenient then
		local problem = string.lower(data.error)
		if problem == "file not found" or problem == "file was blocked" or problem == "file was deleted" then
			fail.offline()
		end
		if problem == "file is password protected" then
			fail.password_required()
		end
		fail.unavailable("Datoid: " .. data.error, 3)
	end
	return data
end

-- The link as the API knows it: always on datoid.cz.
local function api_link(link)
	return url.encode("http://datoid.cz/" .. link.id .. (link.slug and "/" .. link.slug or ""))
end

local function described(link)
	local files = api("get-file-details", "url=" .. api_link(link)).files
	local file = type(files) == "table" and files[1]
	if type(file) ~= "table" then
		fail.offline()
	end
	return file
end

local function free_file(link)
	local page = http.get(link.url)
	if page:contains('<div class="bPopup free-popup file-on-page big-file">') then
		fail.premium_required()
	end
	if page:matches([[>\s*Soubor byl zablokován\.]]) then
		fail.unavailable("Datoid: the file is blocked", 30)
	end
	local request = page:capture([[class="[^"]*?btn btn-large btn-download detail-download" href="(/f/[^<>"]+)"]])
		or fail.outdated("download button")
	request = page:join(text.decode_entities(request))
	http.get(request)
	local headers = { ["X-Requested-With"] = "XMLHttpRequest", Accept = "application/json, text/javascript, */*; q=0.01" }
	local stamp = tostring(os.time() * 1000)
	local answer = http.request({ url = request .. "?request=1&_=" .. stamp, headers = headers })
	local data = answer:json()
	local file = type(data) == "table" and data.download_link
	if type(file) ~= "string" or file == "" then
		answer = http.request({ url = page:join("/detail/popup-download?code=" .. link.id .. "&_=" .. stamp), headers = headers })
		if answer:contains('"error":"IP in use"') then
			fail.wait(10)
		end
		if answer:contains('"No anonymous free slots"') or answer:contains('class="hidden free-slots-in-use"') then
			fail.unavailable("Datoid: no free download slots", 5)
		end
		if answer:contains('class="hidden big-file"') then
			fail.premium_required()
		end
		data = answer:json()
		file = type(data) == "table" and data.download_link
	end
	if type(file) ~= "string" or file == "" then
		fail.outdated("address of the file")
	end
	return file, page.url
end

function check(link)
	local file = described(link)
	return { name = file.filename, size = tonumber(file.filesize_bytes) }
end

function resolve(link, ctx)
	local info = described(link)
	local token = session.get("token")
	if ctx.mode == "account" and token then
		local file = api("get-download-link", "token=" .. url.encode(token) .. "&url=" .. api_link(link)).download_link
		if type(file) ~= "string" or file == "" then
			fail.outdated("address of the file")
		end
		return { url = text.decode_entities(file), file_name = info.filename, max_connections = 3 }
	end
	local file, referer = free_file(link)
	return { url = file, file_name = info.filename, referer = referer }
end

function login(credentials)
	local query = "email=" .. url.encode(credentials.username) .. "&password=" .. url.encode(credentials.password)
	local answer = api("login", query, true)
	if answer.success ~= true or type(answer.token) ~= "string" or answer.token == "" then
		fail.invalid_credentials()
	end
	session.set("token", answer.token)
	local credits = tonumber(api("get-user-details", "token=" .. url.encode(answer.token)).credits) or 0
	local left = credits * 1024 * 1024
	return { kind = left > 0 and "premium" or "free", traffic_left = left, traffic_max = left }
end
