-- devdrive.cloud: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "devdrive.cloud", name = "DevDrive" })

check, resolve, login = site.check, site.resolve, site.login
