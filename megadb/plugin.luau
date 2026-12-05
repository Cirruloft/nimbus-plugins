-- megadb.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://megadb.net",
	name = "Megadb",
})

check, resolve, login = site.check, site.resolve, site.login
