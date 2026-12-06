-- fastupload.io: the shared yetishare library, with what the site does its own way.

local site = library("yetishare").site({
	domain = "fastupload.io",
	name = "FastUpload",
	size_patterns = { [[Filesize\s*</p>\s*<h5[^>]*>([^<]+)</h5>]] },
})

check, resolve, login = site.check, site.resolve, site.login
