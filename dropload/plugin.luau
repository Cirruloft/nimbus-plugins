-- dropload.io: the shared XFileSharing library, plus where its pages show the title.

local site = library("xfilesharing").site({
	base = "https://dropload.io",
	name = "Dropload",
	video = true,
	name_patterns = {
		[[<h1>([^<]+)</h1>\s*<div class="videoplayer-controlbar">]],
		[[<h5 class="text-white"[^>]*>([^<]+)</h5>]],
	},
})

check, resolve, login = site.check, site.resolve, site.login
