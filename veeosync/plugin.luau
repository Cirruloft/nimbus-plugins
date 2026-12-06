-- veeosync.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "veeosync.com", name = "VeeoSync", www = false, account_connections = 1 })

check, resolve, login = site.check, site.resolve, site.login
