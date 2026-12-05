-- dashfile.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://dashfile.net",
	name = "Dashfile",
})

check, resolve, login = site.check, site.resolve, site.login
