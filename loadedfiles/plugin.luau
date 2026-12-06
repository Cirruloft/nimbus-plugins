-- loadedfiles.net: all steps come from the shared yetishare library.

local site = library("yetishare").site({
	domain = "loadedfiles.net",
	name = "LoadedFiles",
	other_domains = { "loadedfiles.st", "loadedfiles.org" },
	www = false,
})

check, resolve, login = site.check, site.resolve, site.login
