-- dupload.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://dupload.net",
	name = "Dupload",
	dead_domains = { "dupload.org", "dupload.com" },
})

check, resolve, login = site.check, site.resolve, site.login
