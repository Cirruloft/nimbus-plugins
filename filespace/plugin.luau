-- filespace.com: the shared XFileSharing library, plus its countdown.

local site = library("xfilesharing").site({
	base = "https://filespace.com",
	name = "Filespace",
	countdown_patterns = { [[Please wait <span id="[a-z0-9]+"[^>]*>(\d+)</span>]] },
})

check, resolve, login = site.check, site.resolve, site.login
