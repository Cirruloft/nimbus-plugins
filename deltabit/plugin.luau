-- deltabit.co: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://deltabit.co",
	name = "Deltabit",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
