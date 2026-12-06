-- fhscript.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "fhscript.com", name = "FHScript", www = false })

check, resolve, login = site.check, site.resolve, site.login
