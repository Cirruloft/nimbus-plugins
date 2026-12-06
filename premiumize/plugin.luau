-- Premiumize: all steps come from the shared premiumize library.

local service = library("premiumize").service({ domain = "premiumize.me", name = "Premiumize" })

login, hosts, unrestrict = service.login, service.hosts, service.unrestrict
