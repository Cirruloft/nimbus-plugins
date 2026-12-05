-- easybytez.org: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://easybytez.org",
	name = "Easybytez",
})

check, resolve, login = site.check, site.resolve, site.login
