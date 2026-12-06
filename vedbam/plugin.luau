-- vedbam.xyz: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://vedbam.xyz",
	name = "Vidbm",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
