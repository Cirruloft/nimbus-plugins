-- loadstar.club: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://loadstar.club",
	name = "Loadstar",
	size_from_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
