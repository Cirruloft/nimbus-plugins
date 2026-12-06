-- fileland.io: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://fileland.io",
	name = "Fileland",
	size_from_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
