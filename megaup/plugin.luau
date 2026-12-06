-- megaup.net: the shared yetishare library, with what the site does its own way.

-- The page builds the address of the file's server from two strings: the first and the third
-- quarter of the first one, then the first half of the second one from its fourth character
-- on, each part read backwards.
local function hidden(body)
	local first, second = table.unpack(
		text.captures(body, [=[DeObfuscate_String_and_Create_Form_With_Mhoa_URL\(\s*["']([^"']*)["']\s*,\s*["']([^"']*)["']]=]) or {}
	)
	if not first then
		return text.capture(body, [["btn btn-default" href="(https?://[^"]+)]])
			or text.capture(body, [=[btn btn--?primary. href=.(https?://[^"']+)]=])
	end
	local key = string.reverse(string.sub(first, 1, #first // 4))
		.. string.reverse(string.sub(first, #first // 2 + 1, #first * 3 // 4))
		.. string.reverse(string.sub(second, 4, (#second + 3) // 2))
	return "https://download.megaup.net/?idurl=" .. url.encode(key)
end

local site = library("yetishare").site({
	domain = "megaup.net",
	name = "MegaUp",
	www = false,
	file_read = hidden,
})

check, resolve, login = site.check, site.resolve, site.login
