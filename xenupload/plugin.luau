-- xenupload.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "xenupload.com", name = "XenUpload" })

check, resolve, login = site.check, site.resolve, site.login
