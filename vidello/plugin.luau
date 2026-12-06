-- vidello.net: the shared XFileSharing library, plus where its pages show title and link.

local site = library("xfilesharing").site({
	base = "https://vidello.net",
	name = "Vidello",
	video = true,
	name_patterns = { [[>Download ([^<]+)</th>]] },
	link_patterns = { [[href="(https?://[^"]+)" class="btn btn-light btn-lg d-inline-flex]] },
})

check, resolve, login = site.check, site.resolve, site.login
