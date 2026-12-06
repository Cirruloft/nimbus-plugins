-- uploadrar.com: the shared XFileSharing library, plus where its pages show the file size.

local site = library("xfilesharing").site({
	base = "https://uploadrar.com",
	name = "Uploadrar",
	dead_domains = { "uploadrar.net" },
	size_from_page = false,
	size_patterns = { [[(?i)<p>\s*size\s*:\s*([0-9.]+(?:\s+|&nbsp;)?(?:KB|MB|GB))]] },
})

check, resolve, login = site.check, site.resolve, site.login
