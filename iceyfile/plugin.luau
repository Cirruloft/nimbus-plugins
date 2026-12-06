-- iceyfile.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "iceyfile.com", name = "IceyFile", other_domains = { "iceyfile.net" } })

check, resolve, login = site.check, site.resolve, site.login
