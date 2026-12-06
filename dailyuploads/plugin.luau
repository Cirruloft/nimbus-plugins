-- dailyuploads.net: the shared XFileSharing library, plus a script of an advertiser that looks
-- like the link to the file.

local site = library("xfilesharing").site({
	base = "https://dailyuploads.net",
	name = "Dailyuploads",
	dead_domains = { "dailyuploads.in" },
	size_from_page = false,
	skip_link_patterns = { [[adskeeper.+\.\d+\.js]] },
})

check, resolve, login = site.check, site.resolve, site.login
