-- filedd.com: the shared XFileSharing library, plus where its pages show the file size.

local site = library("xfilesharing").site({
	base = "http://www.filedd.com",
	name = "Filedd",
	size_patterns = { [[\(([^<)]+)\)\s*</b></span> ]] },
})

check, resolve, login = site.check, site.resolve, site.login
