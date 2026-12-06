-- flexy.stream: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://flexy.stream",
	name = "Flexy",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
