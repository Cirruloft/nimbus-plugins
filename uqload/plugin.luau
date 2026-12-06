-- uqload.vc: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://uqload.vc",
	name = "Uqload",
	video = true,
	dead_domains = { "uqload.bz" },
	size_from_page = false,
})

check, resolve = site.check, site.resolve
