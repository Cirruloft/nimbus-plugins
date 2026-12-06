-- dropmefiles.com.ua
--
-- The page of an upload names the file and its size and carries the address of the download
-- in a hidden link. Uploads behind a password are not supported.

local function open(link)
	local site = "https://" .. string.lower(link.host)
	http.set_cookie(site, "language=en; Path=/")
	local page = http.get(site .. "/en/" .. link.id)
	if page.status == 404 or page:matches([[assets/images/404\.png]]) then
		fail.offline()
	end
	return page
end

function check(link)
	local page = open(link)
	local name = page:capture([["Download file ([^"]+)";]]) or page:capture([[document\.title = "([^"]+)]])
	if name then
		name = string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	end
	local size = page:capture([[/div></td><td style="font-size:70%;">([^<>"]+)</td>]])
	return { name = name, size = size and text.size(size) }
end

function resolve(link)
	local page = open(link)
	if form.with_field(page, "pass") then
		fail.unavailable("DropMeFiles: uploads behind a password are not supported", 24 * 60)
	end
	local address = page:capture([[class="hidden-link"[^>]*data-link="(https?://[^"]+)]])
		or fail.outdated("download address")
	return { url = text.decode_entities(address) }
end
