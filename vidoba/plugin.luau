-- vidoba.org: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://vidoba.org",
	name = "Vidroba",
	video = true,
	size_from_page = false,
})

check, resolve = site.check, site.resolve
