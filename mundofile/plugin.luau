-- mundofile.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "mundofile.com", name = "MundoFile", www = false, https = false, account_connections = 1 })

check, resolve, login = site.check, site.resolve, site.login
