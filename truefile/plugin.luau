-- truefile.cc: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "truefile.cc", name = "TrueFile" })

check, resolve, login = site.check, site.resolve, site.login
