-- anonfile.de: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://anonfile.de",
	name = "Anonfile",
})

check, resolve, login = site.check, site.resolve, site.login
