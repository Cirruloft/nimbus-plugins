-- indishare.org: the shared XFileSharing library, plus where its pages name the file. Pages that
-- send free users through an advertising site first are not followed.

local site = library("xfilesharing").site({
	base = "https://www.indishare.org",
	name = "IndiShare",
	dead_domains = { "indishare.cc", "indi-share.com", "indishare.co", "indishare.com", "indishare.me", "india-share.com", "news4town.com", "down-indi1.com" },
	name_patterns = { [[class="download-title[^"]*">\s*([^<]+?)\s*</h1>]] },
})

check, resolve, login = site.check, site.resolve, site.login
