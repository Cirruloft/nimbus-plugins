-- 1filesharing.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "1filesharing.com", name = "1FileSharing" })

check, resolve, login = site.check, site.resolve, site.login
