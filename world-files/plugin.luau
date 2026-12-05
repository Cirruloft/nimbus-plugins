-- world-files.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://world-files.com",
	name = "WorldFiles",
})

check, resolve, login = site.check, site.resolve, site.login
