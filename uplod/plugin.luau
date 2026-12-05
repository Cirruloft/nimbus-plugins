-- uplod.ir: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://uplod.ir",
	name = "Uplod",
})

check, resolve, login = site.check, site.resolve, site.login
