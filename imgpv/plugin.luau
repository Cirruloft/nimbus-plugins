-- imgpv.com: the shared XFileSharing library with its steps for image sites.

local site = library("xfilesharing").site({
	base = "https://imgpv.com",
	name = "ImgPV",
	image = true,
})

check, resolve = site.check, site.resolve
