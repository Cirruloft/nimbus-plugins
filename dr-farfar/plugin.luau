-- dr-farfar.net: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "dr-farfar.net", name = "Dr-Farfar", account_connections = 1 })

check, resolve, login = site.check, site.resolve, site.login
