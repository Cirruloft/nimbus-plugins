-- yetifile.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "yetifile.com", name = "YetiFile", other_domains = { "ninefile.com" }, www = false })

check, resolve, login = site.check, site.resolve, site.login
