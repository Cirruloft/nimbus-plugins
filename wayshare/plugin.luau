-- wayshare.cc: the shared XFileSharing library, plus its download button.

local site = library("xfilesharing").site({
	base = "https://wayshare.cc",
	name = "Wayshare",
	link_patterns = { [[<a[^>]*href="(https?://[^"]+)"[^>]*><i[^>]*data-feather="download"]] },
})

check, resolve, login = site.check, site.resolve, site.login
