-- cnubis.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "cnubis.com", name = "Cnubis", www = false })

check, resolve, login = site.check, site.resolve, site.login
