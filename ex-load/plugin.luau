-- ex-load.com: the shared XFileSharing library, plus links to its download step and its countdown.

local site = library("xfilesharing").site({
	base = "https://ex-load.com",
	name = "Ex-Load",
	countdown_patterns = { [[<span id="[a-z0-9]+">(\d+)</span>\s*</div>]] },
})

check, resolve, login = site.check, site.resolve, site.login
