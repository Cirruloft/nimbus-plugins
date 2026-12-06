-- bippupload.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "bippupload.com", name = "BippUpload" })

check, resolve, login = site.check, site.resolve, site.login
