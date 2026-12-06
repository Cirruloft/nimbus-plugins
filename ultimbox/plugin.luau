-- ultimbox.org: all steps come from the shared yetishare library.

local site = library("yetishare").site({ domain = "ultimbox.org", name = "UltimBox", other_domains = { "ultimbox.com" }, www = false })

check, resolve, login = site.check, site.resolve, site.login
