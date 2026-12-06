-- goodstream.one: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://goodstream.one",
	name = "Goodstream",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
