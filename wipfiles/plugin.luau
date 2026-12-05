-- wipfiles.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://wipfiles.net",
	name = "WipFiles",
})

check, resolve, login = site.check, site.resolve, site.login
