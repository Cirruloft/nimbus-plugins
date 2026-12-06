-- picbaron.com: the shared XFileSharing library with its steps for image sites.

local site = library("xfilesharing").site({
	base = "https://picbaron.com",
	name = "PicBaron",
	image = true,
	size_from_page = false,
})

check, resolve = site.check, site.resolve
