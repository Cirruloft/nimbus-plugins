-- sbupload.com: the shared yetishare library, with what the site does its own way.

local site = library("yetishare").site({
	domain = "sbupload.com",
	name = "SBUpload",
	other_domains = { "usersdownload.com" },
	file_first = true,
})

check, resolve, login = site.check, site.resolve, site.login
