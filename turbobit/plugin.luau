-- turbobit.net: all steps come from the shared turbobit library.

local site = library("turbobit").site({ domain = "turbobit.net", name = "Turbobit", minimum_wait = 60 })

check, resolve, login = site.check, site.resolve, site.login
