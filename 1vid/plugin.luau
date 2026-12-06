-- 1vid.xyz: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://1vid.xyz",
	name = "1vid",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
