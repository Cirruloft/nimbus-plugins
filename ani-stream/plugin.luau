-- ani-stream.com: the shared XFileSharing library, plus where its pages show title and size, and
-- its own words for deleted files.

local site = library("xfilesharing").site({
	base = "https://ani-stream.com",
	name = "AniStream",
	video = true,
	name_patterns = { [[[a-z0-9]{12}">([^<>"]+)</a>]] },
	size_patterns = { [[\(([0-9]+ bytes?)\)]] },
})

check, resolve = site.check, site.resolve
