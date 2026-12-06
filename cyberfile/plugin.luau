-- cyberfile.me: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "cyberfile.me", name = "CyberFile", other_domains = { "cyberfile.su" } })

check, resolve, login = site.check, site.resolve, site.login
