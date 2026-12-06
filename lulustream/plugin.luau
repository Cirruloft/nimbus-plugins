-- lulustream.com: the shared XFileSharing library, plus where its pages show the title, its
-- download page, which the video page does not name, and its own words for missing videos.

local site = library("xfilesharing").site({
	base = "https://lulustream.com",
	name = "Lulustream",
	video = true,
	dead_domains = { "tnmr.org", "luluvdo.com" },
	report_page = false,
	official_page = true,
	name_patterns = {
		[[name="og:title" content="([^"]+)"]],
		[[<h1 class="h5">([^<]+)</h1>]],
	},
	skip_link_patterns = { [[(?i)\.m3u8]] },
})

check, resolve, login = site.check, site.resolve, site.login
