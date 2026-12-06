-- qtyfiles.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://qtyfiles.com",
	name = "QtyFiles",
})

check, resolve, login = site.check, site.resolve, site.login
