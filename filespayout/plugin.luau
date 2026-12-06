-- filespayout.com: the shared XFileSharing library, plus its countdown.

local site = library("xfilesharing").site({
	base = "https://filespayout.com",
	name = "Filespayout",
	size_from_page = false,
	countdown_patterns = { [[id="seconds"[^>]*>\s*(\d+)]] },
})

check, resolve, login = site.check, site.resolve, site.login
