-- udrop.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "udrop.com", name = "UDrop" })

check, resolve, login = site.check, site.resolve, site.login
