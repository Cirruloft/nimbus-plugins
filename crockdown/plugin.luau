-- crockdown.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://crockdown.com",
	name = "CrockDown",
})

check, resolve, login = site.check, site.resolve, site.login
