-- vtube.network: the shared XFileSharing library, plus where its pages show the title, and how
-- they show a deleted video.

local site = library("xfilesharing").site({
	base = "https://vtube.network",
	name = "Vtube",
	video = true,
	dead_domains = { "vtube.to", "vtplayer.net" },
	size_from_page = false,
	name_patterns = { [[<h3 [^>]*>Watch ([^<]+)</h3>]] },
})

check, resolve, login = site.check, site.resolve, site.login
