-- FileBoom: all steps come from the shared keep2share library.

local site = library("keep2share").site({ domain = "fboom.me", name = "FileBoom" })

check, resolve, login = site.check, site.resolve, site.login
