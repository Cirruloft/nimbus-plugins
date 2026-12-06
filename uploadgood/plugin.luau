-- uploadgood.online: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "uploadgood.online", name = "UploadGood" })

check, resolve, login = site.check, site.resolve, site.login
