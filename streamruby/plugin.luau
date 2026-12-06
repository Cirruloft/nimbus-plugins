-- streamruby.com: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://streamruby.com",
	name = "Streamruby",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
