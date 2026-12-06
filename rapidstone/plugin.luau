-- rapidstone.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "rapidstone.com", name = "RapidStone" })

check, resolve, login = site.check, site.resolve, site.login
