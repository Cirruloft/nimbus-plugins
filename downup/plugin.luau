-- downup.me: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://downup.me",
	name = "Downup",
	dead_domains = { "downup.space" },
})

check, resolve, login = site.check, site.resolve, site.login
