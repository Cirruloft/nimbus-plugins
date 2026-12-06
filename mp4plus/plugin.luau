-- mp4plus.org: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://mp4plus.org",
	name = "Mp4plus",
	video = true,
})

check, resolve = site.check, site.resolve
