-- xdisk.site: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://xdisk.site",
	name = "Xdisk",
})

check, resolve, login = site.check, site.resolve, site.login
