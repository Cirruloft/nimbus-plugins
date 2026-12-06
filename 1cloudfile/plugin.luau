-- 1cloudfile.com: the shared yetishare library, with what the site does its own way.

-- The page writes the next link as hex with every byte combined (XOR) with one value. A link
-- starts with "h", which tells that value.
local function hidden(body)
	for _, hex in ipairs(text.capture_all(body, [["([a-f0-9]{40,})"]])) do
		local bytes = text.hex_decode(hex)
		if bytes then
			local salt = bit32.bxor(string.byte(bytes, 1), 0x68)
			local letters = {}
			for i = 1, #bytes do
				letters[i] = string.char(bit32.bxor(string.byte(bytes, i), salt))
			end
			local link = table.concat(letters)
			if string.sub(link, 1, 4) == "http" then
				return link
			end
		end
	end
	return nil
end

local site = library("yetishare").site({
	domain = "1cloudfile.com",
	name = "1CloudFile",
	continue_read = hidden,
})

check, resolve, login = site.check, site.resolve, site.login
