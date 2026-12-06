-- filestank.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "filestank.com", name = "FilesTank" })

check, resolve, login = site.check, site.resolve, site.login
