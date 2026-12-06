-- the.tube: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://the.tube",
	name = "The.Tube",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
