-- btafile.com: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://btafile.com",
	name = "Btafile",
})

check, resolve, login = site.check, site.resolve, site.login
