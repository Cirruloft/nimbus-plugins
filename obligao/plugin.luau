-- obligao.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://obligao.com",
	name = "Obligao",
})

check, resolve, login = site.check, site.resolve, site.login
