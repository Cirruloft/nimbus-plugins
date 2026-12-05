-- datavaults.co: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://datavaults.co",
	name = "Datavaults",
})

check, resolve, login = site.check, site.resolve, site.login
