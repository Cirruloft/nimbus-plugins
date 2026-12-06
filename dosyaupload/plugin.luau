-- dosyaupload.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "dosyaupload.com", name = "DosyaUpload" })

check, resolve, login = site.check, site.resolve, site.login
