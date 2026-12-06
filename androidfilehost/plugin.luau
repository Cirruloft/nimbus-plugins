-- androidfilehost.com
--
-- File page (name, size in bytes, MD5) -> the page's script asks for the waiting time and
-- then for the mirrors of the file; the first mirror is the download.

local SITE = "https://androidfilehost.com"

local function file_page(link)
	local page = http.get(SITE .. "/?fid=" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

local function file_name(page)
	local name = page:capture([[(?i)id="filename" value="([^<>"]*?)"]])
	return name and string.match(text.decode_entities(name), "^%s*(.-)%s*$") or nil
end

function check(link)
	local page = file_page(link)
	local name = file_name(page) or fail.outdated("file name")
	local size = page:capture([[(?i)name="file_size" id="file_size" value="(\d+)"]])
	local md5 = page:capture([[(?i)<h4>md5</h4>\s+<p><code>([a-f0-9]{32})</code>]])
	return { name = name, size = tonumber(size), checksum = md5 and "md5:" .. string.lower(md5) or nil }
end

local function ask(path, fields, referer)
	return http.request({
		url = SITE .. path,
		method = "POST",
		form = fields,
		headers = { Accept = "*/*", ["X-MOD-SBB-CTYPE"] = "xhr", ["X-Requested-With"] = "XMLHttpRequest", Referer = referer },
	})
end

function resolve(link)
	local page = file_page(link)
	ask("/libs/otf/checks.otf.php", { w = "waitingtime" }, page.url)
	local mirrors = ask("/libs/otf/mirrors.otf.php", { submit = "submit", action = "getdownloadmirrors", fid = link.id }, page.url)
	local mirror = mirrors:capture([[(?i)"url":"(http[^<>"]*?)"]])
	if not mirror then
		fail.unavailable("AndroidFileHost: no mirrors for this file", 5)
	end
	return { url = (string.gsub(mirror, "\\", "")), file_name = file_name(page), referer = page.url }
end
