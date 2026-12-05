-- anafast.org: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://anafast.org",
	name = "Anafast",
})

check, resolve = site.check, site.resolve
