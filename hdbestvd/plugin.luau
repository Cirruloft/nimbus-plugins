-- hdbestvd.online: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://hdbestvd.online",
	name = "HDvid",
	video = true,
	dead_domains = { "hdvid.fun", "hdthevid.online" },
})

check, resolve, login = site.check, site.resolve, site.login
