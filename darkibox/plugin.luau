-- darkibox.com: the shared XFileSharing library, plus its own places for title, countdown and the
-- traffic left.

local site = library("xfilesharing").site({
	base = "https://darkibox.com",
	name = "Darkibox",
	video = true,
	name_patterns = { [[(?i)<h3 [^>]*>\s*Download\s*([^<]*?)\s*</h\d+>]] },
	countdown_patterns = { [[>\s*(\d+)\s*</span>\s*seconds\s*</span>]] },
	traffic_patterns = { [[Bandwidth limit</div>\s*<h6>\s*(\d+[^<]+)/\s*\d+ Days\s*<]] },
})

check, resolve, login = site.check, site.resolve, site.login
