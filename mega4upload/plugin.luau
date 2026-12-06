-- mega4upload.net: the shared XFileSharing library, plus a form field that would ask for the
-- premium download.

local site = library("xfilesharing").site({
	base = "https://mega4upload.net",
	name = "Mega4upload",
	download1_edit = function(_, fields)
		fields.mega_premium = nil
	end,
})

check, resolve, login = site.check, site.resolve, site.login
