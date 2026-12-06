-- hxfile.co: the shared XFileSharing library, plus its download button.

local site = library("xfilesharing").site({
	base = "https://hxfile.co",
	name = "Hxfile",
	link_patterns = { [[class="btn btn-dow" href="(https?[^"]+)]] },
})

check, resolve, login = site.check, site.resolve, site.login
