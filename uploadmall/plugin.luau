-- uploadmall.com: the shared XFileSharing library, plus where its pages name the file.

local site = library("xfilesharing").site({
	base = "https://uploadmall.com",
	name = "Uploadmall",
	name_patterns = { [[<h1 class=[^>]*>\s*([^<]+?)\s*</h1>]] },
})

check, resolve, login = site.check, site.resolve, site.login
