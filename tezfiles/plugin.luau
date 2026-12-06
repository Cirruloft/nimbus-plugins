-- TezFiles: all steps come from the shared keep2share library.

local site = library("keep2share").site({ domain = "tezfiles.com", name = "TezFiles" })

check, resolve, login = site.check, site.resolve, site.login
