-- embedrise.com: the shared XFileSharing library, plus where its pages show the title.

local site = library("xfilesharing").site({
	base = "https://embedrise.com",
	name = "Embedrise",
	video = true,
	name_patterns = { [[<title>([^<]+) - Embedrise</title>]] },
})

check, resolve, login = site.check, site.resolve, site.login
