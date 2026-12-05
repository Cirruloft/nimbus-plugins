-- hitfile.net: all steps come from the shared turbobit library.

local site = library("turbobit").site({ domain = "hitfile.net", name = "Hitfile", minimum_wait = 38 })

check, resolve, login = site.check, site.resolve, site.login
