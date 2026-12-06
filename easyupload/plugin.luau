-- easyupload.us
--
-- File page (name, size, a token against forged requests) -> the link is in the page, or the
-- page's request creates it after a short wait.

local function file_page(link)
	local site = text.capture(link.url, [[^https?://([^/]+)]])
	local page = http.get("https://" .. site .. "/" .. link.id .. "/file")
	if page.status == 404 then
		fail.offline()
	end
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[(?i)class="filebox-title mb-1">\s*([^<]+?)\s*<]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

function check(link)
	local page = file_page(link)
	local size = page:capture([[(?i)File size\s*:?\s*</strong>\s*([^<]*?)\s*<]])
	return { name = file_name(page), size = size and size ~= "" and text.size(size) or nil }
end

function resolve(link)
	local page = file_page(link)
	local file = page:capture([[(?i)class="download-link"[^>]*href="(https?://[^"]+)"]])
	if not file then
		local token = page:capture([[(?i)csrf-token"\s*content\s*=\s*"(.*?)"]]) or fail.outdated("request token")
		wait(5)
		local answer = http.request({
			url = page:join("/" .. link.id .. "/download/create"),
			method = "POST",
			form = {},
			headers = { ["X-CSRF-TOKEN"] = token, ["X-Requested-With"] = "XMLHttpRequest", Referer = page.url },
		}):json()
		file = type(answer) == "table" and answer.download_link
		if type(file) ~= "string" or file == "" then
			fail.outdated("link to the file")
		end
	end
	return { url = file, file_name = file_name(page), referer = page.url }
end
