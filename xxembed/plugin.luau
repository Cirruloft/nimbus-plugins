-- xxembed.com: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://xxembed.com",
	name = "Xxembed",
	video = true,
	size_from_page = false,
	report_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
