-- workupload.com
--
-- File page (name, size, SHA-256; a protected file shows a password form instead) -> the
-- start page -> the API names the server that has the file.

local SITE = "https://workupload.com"

local function file_page(link)
	local page = http.get(SITE .. "/file/" .. link.id)
	if page.status == 404 or page.status == 410 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function protected(page)
	return page:contains('id="passwordprotected_file_password"')
end

local function clean(value)
	if not value then
		return nil
	end
	local cleaned = string.match(text.decode_entities(value), "^%s*(.-)%s*$")
	return cleaned ~= "" and cleaned or nil
end

function check(link)
	local page = file_page(link)
	local sha = page:capture([[(?i)([a-f0-9]{64})\s*\(SHA256\)]])
	local checksum = sha and "sha256:" .. string.lower(sha) or nil
	if protected(page) then
		-- Only the page for reporting a file names a protected one.
		local report = http.get(SITE .. "/report/" .. link.id)
		return { name = clean(report:capture([[(?i)<b>\s*(?:Datei|File)\s*: ([^<]+)</b>]])), checksum = checksum }
	end
	local intro_name, intro_size =
		table.unpack(page:captures([[(?is)<p class="intro">\s*<b>(.*?)</b>[^<>"]*?(\d+(?:\.\d+)? ?(?:KB|MB|GB))]]) or {})
	local name = page:capture([[(?i)<td>\s*(?:Dateiname|Filename)\s*:\s*(?:&nbsp;)?\s*</td><td[^>]*>\s*([^<>"]*?)\s*<]])
		or page:capture([[(?i)class="intro">\s*<b>([^<>"]+)</b>]])
		or intro_name
		or page:capture([[(?is)<title>(.*?)</title>]])
	local size = page:capture([[(?i)<td>\s*(?:Dateigr[^:<]{1,3}e|Filesize|File size)\s*:\s*(?:&nbsp;)?\s*</td><td[^>]*>\s*([^<>"]*?)\s*<]])
		or intro_size
		or page:capture([[(?i)(\d+(?:\.\d+)? ?(?:KB|MB|GB))]])
		or page:capture([[(?i)(\d+(?:\.\d+)? ?B(?:ytes?)?)\b]])
	return { name = clean(name), size = size and text.size(size) or nil, checksum = checksum }
end

function resolve(link)
	local page = file_page(link)
	for round = 1, 3 do
		if not protected(page) then
			break
		end
		page = http.request({
			url = page.url,
			method = "POST",
			form = {
				["passwordprotected_file[password]"] = ask.password(page.url, { wrong = round > 1 }),
				["passwordprotected_file[submit]"] = "",
				["passwordprotected_file[key]"] = link.id,
			},
		})
	end
	if protected(page) then
		fail.password_required()
	end
	http.get(SITE .. "/start/" .. link.id)
	local answer = http.request({
		url = SITE .. "/api/file/getDownloadServer/" .. link.id,
		headers = { ["X-Requested-With"] = "XMLHttpRequest", Accept = "application/json, text/javascript, */*; q=0.01" },
	}):json()
	if type(answer) ~= "table" then
		fail.outdated("download server")
	end
	if answer.success == false then
		fail.unavailable("Workupload: the download is not available right now", 30)
	end
	local address = type(answer.data) == "table" and answer.data.url
	if type(address) ~= "string" or address == "" then
		fail.unavailable("Workupload: no download server", 10)
	end
	return { url = address, referer = SITE .. "/file/" .. link.id, max_connections = 1 }
end
