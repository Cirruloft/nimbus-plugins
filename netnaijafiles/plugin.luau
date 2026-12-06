-- netnaijafiles.xyz: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "netnaijafiles.xyz", name = "NetNaijaFiles", www = false })

check, resolve, login = site.check, site.resolve, site.login
