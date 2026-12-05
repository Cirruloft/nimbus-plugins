-- bezsms.org: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "http://bezsms.org",
	name = "Bezsms",
})

check, resolve, login = site.check, site.resolve, site.login
