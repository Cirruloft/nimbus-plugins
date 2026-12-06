-- upload42.com: the shared XFileSharing library, plus where its pages name the file.

local site = library("xfilesharing").site({
	base = "https://upload42.com",
	name = "Upload42",
	name_patterns = { [[<h2>File\s*:?\s*<font[^>]*>([^<>"]+)<]] },
})

check, resolve, login = site.check, site.resolve, site.login
