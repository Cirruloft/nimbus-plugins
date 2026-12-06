-- miravd.com: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://miravd.com",
	name = "Miravd",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
