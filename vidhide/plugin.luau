-- vidhide.com: the shared XFileSharing library, plus its download page, where its pages show the
-- title, and its words for videos that may only be played on other sites.

local site = library("xfilesharing").site({
	base = "https://vidhidepro.com",
	name = "Vidhide",
	video = true,
	dead_domains = { "azipcdn.com", "filelions.com", "alions.pro", "filelions.site", "vidhidehub.com" },
	official_path = "/download/%s",
	name_patterns = {
		[[<h3[^>]*>\s*Download([^<]*)</h3>]],
		[[<META NAME="description" CONTENT="([^"]+)">]],
	},
})

check, resolve, login = site.check, site.resolve, site.login
