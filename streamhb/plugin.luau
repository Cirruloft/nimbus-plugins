-- streamhb.net: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://streamhb.net",
	name = "Streamhb",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
