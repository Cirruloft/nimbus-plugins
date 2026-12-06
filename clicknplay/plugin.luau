-- clicknplay.to: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://clicknplay.to",
	name = "Clicknplay",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
