-- cloudghost.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://cloudghost.net",
	name = "Cloudghost",
	size_from_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
