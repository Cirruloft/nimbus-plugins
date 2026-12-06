-- anonzip.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "anonzip.com", name = "AnonZip", www = false })

check, resolve, login = site.check, site.resolve, site.login
