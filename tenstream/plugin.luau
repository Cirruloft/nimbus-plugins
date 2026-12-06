-- tenstream.net: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://tenstream.net",
	name = "WaveHD",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
