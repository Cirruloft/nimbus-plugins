-- larhu.website: the shared XFileSharing library, plus its player page, which is the only page of
-- a video.

local site = library("xfilesharing").site({
	base = "https://larhu.website",
	name = "Larhu",
	video = true,
	dead_domains = { "larhu.com" },
	page_path = "/embed-%s.html",
	name_patterns = { [[<title>([^<]+)</title>]] },
})

check, resolve = site.check, site.resolve
