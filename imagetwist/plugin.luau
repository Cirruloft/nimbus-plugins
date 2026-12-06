-- imagetwist.com: the shared XFileSharing library with its steps for image sites.

local site = library("xfilesharing").site({
	base = "https://imagetwist.com",
	name = "ImageTwist",
	image = true,
	size_from_page = false,
})

check, resolve = site.check, site.resolve
