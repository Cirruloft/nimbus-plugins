-- uploadhaven.com
--
-- File page (name, size, a countdown and the download form) -> the form is sent when the
-- countdown is over -> the next page names the file's address. Pages that only open from the
-- site that links them ("hotlink protection") cannot be downloaded: Nimbus does not know
-- that site.

local SITE = "https://uploadhaven.com"

local function file_page(link)
	local page = http.get(SITE .. "/download/" .. link.id)
	if page.status == 404 or not string.find(page.url, link.id, 1, true) then
		fail.offline()
	end
	return page
end

local function locked(page)
	return page:matches([[(?i)>\s*Hotlink protection active]])
end

local function file_name(page)
	local name = page:capture([[(?i)File\s*:\s*([^<>"]+)<br>]]) or page:capture([[(?i)>\s*Download file - ([^<>"]+?)\s*<]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

function check(link)
	local page = file_page(link)
	if locked(page) then
		return {}
	end
	local size = page:capture([[(?i)Size\s*:\s+(.*?) +\s+]])
	return { name = file_name(page), size = size and text.size(size) or nil }
end

function resolve(link)
	local page = file_page(link)
	if locked(page) then
		fail.unavailable("UploadHaven: this link only opens from the site that links it", 60)
	end
	local f = form.find(page, "form-join") or form.find(page, "form-download") or fail.outdated("download form")
	local seconds = page:capture([[(?i)var\s*seconds\s*=\s*(\d+)\s*;]])
		or page:capture([[(?is)class\s*=\s*"download-timer-seconds.*?"\s*>\s*(\d+)]])
	wait((tonumber(seconds) or 5) + 1)
	local action = f.action ~= "" and page:join(f.action) or page.url
	local answer = http.request({ url = action, method = "POST", form = f:fields(), headers = { Referer = page.url } })
	local file = answer:capture([[(?i)downloadFile"\)\.attr\("src",\s*"(https?[^">]+)]])
		or answer:capture([[(?i)(https?://[A-Za-z0-9-]+\.uploadhaven\.com/[^"]+key=[^"]+)]])
		or fail.outdated("link to the file")
	return { url = file, file_name = file_name(page), referer = page.url }
end
