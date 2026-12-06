-- fileaxa.com: the shared XFileSharing library, plus where its pages show the file size.

local site = library("xfilesharing").site({
	base = "https://fileaxa.com",
	name = "Fileaxa",
	size_patterns = { [[(?i)>\s*File Size\s*:\s*(\d+[^<]+)<]] },
})

check, resolve, login = site.check, site.resolve, site.login
