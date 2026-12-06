-- florenfile.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://florenfile.com",
	name = "Florenfile",
	dead_domains = { "lafile.com" },
})

check, resolve, login = site.check, site.resolve, site.login
