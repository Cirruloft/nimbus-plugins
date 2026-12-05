-- flashbit.cc: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://flashbit.cc",
	name = "Flashbit",
})

check, resolve, login = site.check, site.resolve, site.login
