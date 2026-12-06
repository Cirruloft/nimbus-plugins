-- vipfile.cc: the shared XFileSharing library, plus where its pages name the file.

local site = library("xfilesharing").site({
	base = "https://vipfile.cc",
	name = "Vipfile",
	name_patterns = { [[>\s*File Name: ([^<]+)<]] },
})

check, resolve, login = site.check, site.resolve, site.login
