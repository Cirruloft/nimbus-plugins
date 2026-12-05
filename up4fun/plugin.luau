-- up4fun.top: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://up4fun.top",
	name = "Up4fun",
})

check, resolve, login = site.check, site.resolve, site.login
