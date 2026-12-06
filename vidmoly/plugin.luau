-- vidmoly.me: the shared XFileSharing library, plus the address of its video pages, where they
-- show title and size, and its own words for missing videos.

local site = library("xfilesharing").site({
	base = "https://vidmoly.me",
	name = "Vidmoly",
	video = true,
	dead_domains = { "vidmoly.to" },
	size_from_page = false,
	report_page = false,
	page_path = "/v/%s",
	name_patterns = {
		[[>([^>]+)</span><br>\s+<span style=]],
		[[<title>([^<]+)</title>]],
	},
	size_patterns = { [[>\((\d+[^<]+)\) Download\s*</a>]] },
})

check, resolve, login = site.check, site.resolve, site.login
