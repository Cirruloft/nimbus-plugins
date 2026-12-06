-- fs.aflam.watch: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "fs.aflam.watch", name = "Aflam", www = false })

check, resolve, login = site.check, site.resolve, site.login
