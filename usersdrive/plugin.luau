-- usersdrive.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://usersdrive.com",
	name = "Usersdrive",
})

check, resolve, login = site.check, site.resolve, site.login
