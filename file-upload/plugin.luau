-- file-upload.org: the shared XFileSharing library, plus where its pages show the file size, and
-- its countdown.

local site = library("xfilesharing").site({
	base = "https://file-upload.org",
	name = "File-Upload",
	dead_domains = { "file-up.io", "file-up.cc", "file-up.com", "file-up.org" },
	size_from_page = false,
	size_patterns = { [[(?i)You have requested[^()]*</span>\s*\((\d+(?:\.\d{1,2})? [A-Za-z]{2,5})\)\s*</p>]] },
	countdown_patterns = { [[id="seconds"[^>]*>\s*(\d+)\s*<]] },
})

check, resolve, login = site.check, site.resolve, site.login
