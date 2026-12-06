-- dasan.co: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "dasan.co", name = "Dasan", www = false })

check, resolve, login = site.check, site.resolve, site.login
