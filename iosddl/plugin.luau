-- iosddl.net: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "iosddl.net", name = "iOSDDL", www = false, account_connections = 2 })

check, resolve, login = site.check, site.resolve, site.login
