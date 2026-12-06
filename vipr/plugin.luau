-- vipr.im: the shared XFileSharing library with its steps for image sites.

local site = library("xfilesharing").site({
	base = "https://vipr.im",
	name = "Vipr",
	image = true,
})

check, resolve, login = site.check, site.resolve, site.login
