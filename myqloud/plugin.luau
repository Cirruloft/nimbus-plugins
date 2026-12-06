-- myqloud.org: the shared XFileSharing library, plus its own request for the original file, its
-- countdown and its words for premium-only videos.

local site = library("xfilesharing").site({
	base = "https://myqloud.org",
	name = "Myqloud",
	video = true,
	size_from_page = false,
	official_step = "download_orig_pre",
	countdown_patterns = { [[id="[a-z0-9]+">(\d+)</span> seconds]] },
})

check, resolve, login = site.check, site.resolve, site.login
