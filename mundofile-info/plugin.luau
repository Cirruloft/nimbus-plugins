-- mundofile.info: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "mundofile.info", name = "MundoFile.info", www = false, https = false, account_connections = 1 })

check, resolve, login = site.check, site.resolve, site.login
