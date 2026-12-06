-- fileserve.com: the shared XFileSharing library, plus where its pages show the file size.

local site = library("xfilesharing").site({
	base = "https://fileserve.com",
	name = "Fileserve",
	size_patterns = { [[>\s*(\d+[^<]+)\s*</span>\s*\|\s*Uploaded on]] },
})

check, resolve, login = site.check, site.resolve, site.login
