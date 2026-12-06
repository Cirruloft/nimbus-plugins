-- transferio.pl: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "transferio.pl", name = "Transferio" })

check, resolve, login = site.check, site.resolve, site.login
