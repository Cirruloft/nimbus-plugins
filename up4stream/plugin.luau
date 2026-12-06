-- up4stream.com: the shared XFileSharing library, plus its own countdown.

local site = library("xfilesharing").site({
	base = "https://up4stream.com",
	name = "Up4stream",
	video = true,
	dead_domains = { "ups2up.fun" },
	countdown_patterns = { [[Wait\s*<span[^>]*>(\d+)</span>\s*seconds]] },
})

check, resolve, login = site.check, site.resolve, site.login
