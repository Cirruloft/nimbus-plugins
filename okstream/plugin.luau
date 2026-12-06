-- okstream.im: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://okstream.im",
	name = "Okstream",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
