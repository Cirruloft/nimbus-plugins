-- 10gb.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://10gb.com",
	name = "10GB",
})

check, resolve, login = site.check, site.resolve, site.login
