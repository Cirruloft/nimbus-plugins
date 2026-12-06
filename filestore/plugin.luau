-- filestore.me: the shared XFileSharing library, plus where its pages show the file size, and the
-- link to its player, which is not the file.

local site = library("xfilesharing").site({
	base = "https://filestore.me",
	name = "Filestore",
	size_from_page = false,
	size_patterns = { [[<span>Size ([^<]+)</span>]] },
	skip_link_patterns = { [[(?i)embedded=true]] },
})

check, resolve, login = site.check, site.resolve, site.login
