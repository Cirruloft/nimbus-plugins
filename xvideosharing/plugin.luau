-- xvideosharing.com: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://xvideosharing.com",
	name = "Xvideosharing",
	video = true,
	dead_domains = { "vidspeed.net", "vidspeed.org" },
	size_from_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
