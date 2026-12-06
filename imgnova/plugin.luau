-- imgnova.cc: the shared XFileSharing library with its steps for image sites.

local site = library("xfilesharing").site({
	base = "https://imgnova.cc",
	name = "ImgNova",
	image = true,
})

check, resolve, login = site.check, site.resolve, site.login
