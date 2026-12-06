-- elitefile.net: the shared XFileSharing library, plus where its account page shows the traffic
-- left.

local site = library("xfilesharing").site({
	base = "https://elitefile.net",
	name = "Elitefile",
	traffic_patterns = { [[(?i)Usable Bandwidth\s*<span[^>]*>\s*([0-9.]+\s*[TGMKB]+)\s*/]] },
})

check, resolve, login = site.check, site.resolve, site.login
