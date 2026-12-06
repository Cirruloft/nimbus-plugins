-- file-me.top: the shared XFileSharing library with the site's default templates.

local site = library("xfilesharing").site({
	base = "https://file-me.top",
	name = "File-Me",
})

check, resolve = site.check, site.resolve
