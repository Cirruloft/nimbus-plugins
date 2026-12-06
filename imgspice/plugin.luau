-- imgspice.com: the shared XFileSharing library with its steps for image sites.

local site = library("xfilesharing").site({
	base = "https://imgspice.com",
	name = "ImgSpice",
	image = true,
})

check, resolve = site.check, site.resolve
