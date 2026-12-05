-- upbolt.to: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://upbolt.to",
	name = "Upbolt",
})

check, resolve, login = site.check, site.resolve, site.login
