-- asdocs.net: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "asdocs.net", name = "ASDocs", other_domains = { "asdfiles.com" } })

check, resolve, login = site.check, site.resolve, site.login
