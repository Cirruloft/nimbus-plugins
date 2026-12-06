-- fileknot.io: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "fileknot.io", name = "FileKnot" })

check, resolve, login = site.check, site.resolve, site.login
