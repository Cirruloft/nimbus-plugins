-- isra.cloud: the shared XFileSharing library, plus where its pages show the file name.

local site = library("xfilesharing").site({
	base = "https://isra.cloud",
	name = "IsraCloud",
	dead_domains = { "isracloud.com" },
	name_patterns = { [[class="desc"[^>]*>\s*<span>([^<>"]+)<]] },
})

check, resolve, login = site.check, site.resolve, site.login
