-- filezz.cloud: the shared XFileSharing library, plus where its pages name the file.

local site = library("xfilesharing").site({
	base = "https://filezz.cloud",
	name = "Filezz",
	name_patterns = {
		[[class="fas fa-file me-2"[^>]*></i>\s*([^<]+?)\s*</a>]],
		[[<title>\s*Download\s*([^<]+?)\s*</title>]],
	},
})

check, resolve, login = site.check, site.resolve, site.login
