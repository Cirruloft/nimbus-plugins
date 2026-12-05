-- theuser.cloud: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://theuser.cloud",
	name = "Theuser",
})

check, resolve, login = site.check, site.resolve, site.login
