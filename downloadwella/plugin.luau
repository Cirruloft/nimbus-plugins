-- downloadwella.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://downloadwella.com",
	name = "Downloadwella",
})

check, resolve, login = site.check, site.resolve, site.login
