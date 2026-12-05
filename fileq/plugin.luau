-- fileq.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://fileq.net",
	name = "Fileq",
})

check, resolve, login = site.check, site.resolve, site.login
