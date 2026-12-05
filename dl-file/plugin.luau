-- dl-file.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://dl-file.com",
	name = "DlFile",
})

check, resolve, login = site.check, site.resolve, site.login
