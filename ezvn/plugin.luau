-- ezvn.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://ezvn.net",
	name = "Ezvn",
})

check, resolve, login = site.check, site.resolve, site.login
