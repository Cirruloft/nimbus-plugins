-- terabytez.org: the shared XFileSharing library, plus its old 16-character links and its own
-- places for name and size.

local site = library("xfilesharing").site({
	base = "https://terabytez.org",
	name = "Terabytez",
	name_patterns = {
		[[class="name"[^>]*>\s*<h4>([^<]+)</h4>]],
		[[class="name">\s*<!--<h4>([^<]+)</h4>]],
	},
	size_patterns = { [[<span>Size\s*<b>(\d+[^<]+)</b>]] },
})

check, resolve, login = site.check, site.resolve, site.login
