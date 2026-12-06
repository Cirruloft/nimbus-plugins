-- bowfile.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "bowfile.com", name = "Bowfile" })

check, resolve, login = site.check, site.resolve, site.login
