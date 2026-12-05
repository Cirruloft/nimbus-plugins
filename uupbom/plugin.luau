-- uupbom.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "http://uupbom.com",
	name = "Uupbom",
})

check, resolve, login = site.check, site.resolve, site.login
