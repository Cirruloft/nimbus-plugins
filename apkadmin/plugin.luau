-- apkadmin.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://apkadmin.com",
	name = "Apkadmin",
})

check, resolve, login = site.check, site.resolve, site.login
