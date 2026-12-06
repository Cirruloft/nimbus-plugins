-- filebin.net
--
-- A bin holds a set of files. Its page tells their size; the site packs them into one zip
-- archive, which is what gets downloaded.

local SITE = "https://filebin.net"

local function bin_page(link)
	local page = http.get(SITE .. "/" .. link.id)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

function check(link)
	local page = bin_page(link)
	local size = page:capture([[(?i)Total size\s*</dt>\s*<dd class="col-sm-9">[^(]+\((\d+) bytes\)]])
	return { name = link.id .. ".zip", size = tonumber(size) }
end

function resolve(link)
	local page = bin_page(link)
	local archive = SITE .. "/archive/" .. link.id .. "/zip"
	-- The first request for the archive shows a notice and sets the cookie that confirms it.
	http.request({ url = archive, redirects = false, headers = { Range = "bytes=0-0" } })
	return { url = archive, file_name = link.id .. ".zip", referer = page.url }
end
