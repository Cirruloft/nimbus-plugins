-- daofile.com: the shared XFileSharing library, plus where its pages show the file size.

local site = library("xfilesharing").site({
	base = "https://daofile.com",
	name = "Daofile",
	size_patterns = { [=[style="[^"]+"[^>]*>[^<]*</b>\s*\[<b [^>]*>(\d+ [^<]*)</b>\]]=] },
})

check, resolve, login = site.check, site.resolve, site.login
