-- pubg-file.si: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://pubg-file.si",
	name = "PubgFile",
})

check, resolve, login = site.check, site.resolve, site.login
