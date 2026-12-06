-- drive.sgpedia.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "drive.sgpedia.com", name = "SGPedia Drive", www = false })

check, resolve, login = site.check, site.resolve, site.login
