-- uploadao.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://uploadao.com",
	name = "Uploadao",
})

check, resolve, login = site.check, site.resolve, site.login
