-- xtapes.porn: the shared XFileSharing library, plus where its pages show the title.

local site = library("xfilesharing").site({
	base = "https://xtapes.porn",
	name = "Xtapes",
	video = true,
	name_patterns = { [[<h1>([^<]+)]], [[<h2>([^<]+)]] },
	skip_link_patterns = { [[(?i)master\.m3u8]] },
})

check, resolve, login = site.check, site.resolve, site.login
