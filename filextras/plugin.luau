-- filextras.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://filextras.com",
	name = "Filextras",
	size_from_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
