-- rapidshare.io: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "rapidshare.io", name = "RapidShare.io" })

check, resolve, login = site.check, site.resolve, site.login
