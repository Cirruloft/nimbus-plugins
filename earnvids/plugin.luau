-- earnvids.com: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://earnvids.com",
	name = "Earnvids",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
