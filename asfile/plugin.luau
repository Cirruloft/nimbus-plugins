-- asfile.al: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://asfile.al",
	name = "Asfile",
})

check, resolve, login = site.check, site.resolve, site.login
