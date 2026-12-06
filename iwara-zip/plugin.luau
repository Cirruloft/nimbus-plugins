-- iwara.zip: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "iwara.zip", name = "Iwara.zip" })

check, resolve, login = site.check, site.resolve, site.login
