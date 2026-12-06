-- depic.me: the shared XFileSharing library with its steps for image sites.

local site = library("xfilesharing").site({
	base = "https://depic.me",
	name = "Depic",
	image = true,
	report_page = false,
})

check, resolve, login = site.check, site.resolve, site.login
