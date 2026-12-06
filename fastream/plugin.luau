-- fastream.to: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://fastream.to",
	name = "Fastream",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
