-- bigwarp.pro: the shared XFileSharing library, plus where its pages show the title, and how they
-- show a deleted file.

local site = library("xfilesharing").site({
	base = "https://bigwarp.pro",
	name = "Bigwarp",
	video = true,
	name_patterns = { [[<th colspan=2>Download ([^<]+)</th>]] },
})

check, resolve, login = site.check, site.resolve, site.login
