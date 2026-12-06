-- upload.tn: the shared XFileSharing library, plus where its pages tell how long to wait.

local site = library("xfilesharing").site({
	base = "https://upload.tn",
	name = "Upload.tn",
	size_from_page = false,
	wait_patterns = { [[(?i)<br>\s*Wait\s*<h2>([^<]*)</h2>\s*before the next download]] },
})

check, resolve, login = site.check, site.resolve, site.login
