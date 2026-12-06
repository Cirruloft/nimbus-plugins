-- vidnest.live: the shared XFileSharing library, plus where its pages show the title.

local site = library("xfilesharing").site({
	base = "https://vidnest.live",
	name = "Vidnest",
	video = true,
	name_patterns = { [[colspan=2>Download ([^<]+)</th>]] },
})

check, resolve = site.check, site.resolve
