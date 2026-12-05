-- downloadani.me: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://downloadani.me",
	name = "DownloadAni",
})

check, resolve, login = site.check, site.resolve, site.login
