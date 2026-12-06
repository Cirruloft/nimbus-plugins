-- fuckingfast.co
--
-- File page (name, size) -> the link is in a script of the page, or the page's "go" request
-- answers with it in a header, after a Turnstile check where the page asks for one.

local SITE = "https://fuckingfast.co"
-- The site key of the page's check, where the page does not name it.
local SITE_KEY = "0x4AAAAAABg7-KFH60E_65uI"

local function file_page(link)
	local page = http.request({
		url = SITE .. "/" .. link.id,
		headers = { ["Sec-Fetch-Mode"] = "navigate", ["Sec-Fetch-User"] = "?1", ["Upgrade-Insecure-Requests"] = "1" },
	})
	if page.status == 404 then
		fail.offline()
	end
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[(?i)<meta\s+name="title"\s+content="([^"]+)"]])
		or page:capture([[(?i)<meta\s+content="([^"]+)"\s+name="title"]])
	name = name and string.match(text.decode_entities(name), "^%s*(.-)%s*$")
	return name ~= "" and name or nil
end

function check(link)
	local page = file_page(link)
	local size = page:capture([[(?i)>\s*Size\s*[:-]\s*([^<|]+?)\s*\|]])
	return { name = file_name(page), size = size and text.size(size) or nil }
end

function resolve(link)
	local page = file_page(link)
	local file = page:capture([[(?i)window\.open\("(https?://[^"]+)]])
	local go = "/f/" .. link.id .. "/go"
	if not file and page:contains(go) then
		local fields = {}
		if page:contains("challenges.cloudflare.com/turnstile/") and page:matches([[turnstileSuccess:\s*false]]) then
			local key = page:capture([[(?i)data-sitekey="([^"]+)"]]) or page:capture([=[(?i)sitekey\s*:\s*["']([^"']+)["']]=]) or SITE_KEY
			fields["cf-turnstile-response"] = captcha.turnstile(key, page.url)
		end
		local answer = http.request({ url = SITE .. go, method = "POST", form = fields, headers = { Referer = page.url } })
		file = answer:header("hx-redirect")
	end
	if not file or file == "" then
		fail.outdated("link to the file")
	end
	return { url = file, file_name = file_name(page), referer = page.url }
end
