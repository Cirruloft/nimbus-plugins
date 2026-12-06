-- fastfile.cc: the shared XFileSharing library, plus the files of other users its pages list,
-- which do not count.

local site = library("xfilesharing").site({
	base = "https://fastfile.cc",
	name = "Fastfile",
	ignore_patterns = { [[(?s)<div\s*class\s*=\s*"UserHead".*?</div>]] },
})

check, resolve, login = site.check, site.resolve, site.login
