-- filezog.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "filezog.com", name = "FileZog", account_connections = 1 })

check, resolve, login = site.check, site.resolve, site.login
