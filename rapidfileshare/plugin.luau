-- rapidfileshare.net: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "http://rapidfileshare.net",
	name = "RapidFileShare",
})

check, resolve, login = site.check, site.resolve, site.login
