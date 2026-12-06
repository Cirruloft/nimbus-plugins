-- abstream.to: the shared XFileSharing library, plus where its pages show the title.

local site = library("xfilesharing").site({
	base = "https://abstream.to",
	name = "Abstream",
	video = true,
	name_patterns = { [[<h1[^<]*class="h5"[^>]*>([^<]+)</h1>]] },
})

check, resolve, login = site.check, site.resolve, site.login
