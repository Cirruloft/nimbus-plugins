-- vidshar.org: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://vidshar.org",
	name = "Vidshar",
	video = true,
	dead_domains = { "vedshare.com" },
})

check, resolve, login = site.check, site.resolve, site.login
