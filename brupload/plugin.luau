-- brupload.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://brupload.net",
	name = "BrUpload",
	size_from_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
