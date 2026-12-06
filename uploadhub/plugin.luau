-- uploadhub.dad: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://uploadhub.dad",
	name = "UploadHub",
	dead_domains = { "uploadhub.wf" },
})

check, resolve, login = site.check, site.resolve, site.login
