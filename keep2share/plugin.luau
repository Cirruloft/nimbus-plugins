-- Keep2Share: all steps come from the shared keep2share library.

local site = library("keep2share").site({ domain = "k2s.cc", name = "Keep2Share" })

check, resolve, login = site.check, site.resolve, site.login
