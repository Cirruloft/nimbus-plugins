-- koramaup.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "koramaup.com", name = "KoramaUp" })

check, resolve, login = site.check, site.resolve, site.login
