-- okprime.site: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://okprime.site",
	name = "Okprime",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
