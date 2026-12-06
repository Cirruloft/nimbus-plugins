-- filedot.sc: the shared XFileSharing library, plus text its pages hide in white, and the field
-- that says no ad blocker is used.

local site = library("xfilesharing").site({
	base = "https://filedot.sc",
	name = "Filedot",
	size_from_page = false,
	ignore_patterns = { [[<font color="white">[^<>]+</font>]] },
	download2_fields = function(_, fields)
		if fields.adblock_ok == "" or fields.adblock_ok == "0" then
			fields.adblock_ok = "1"
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
