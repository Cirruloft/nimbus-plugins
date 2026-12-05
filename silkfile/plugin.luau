-- silkfile.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://silkfile.com",
	name = "Silkfile",
	dead_domains = { "silkfiles.com" },
})

check, resolve, login = site.check, site.resolve, site.login
