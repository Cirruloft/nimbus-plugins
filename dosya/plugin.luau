-- dosya.co: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://dosya.co",
	name = "Dosya",
})

check, resolve, login = site.check, site.resolve, site.login
