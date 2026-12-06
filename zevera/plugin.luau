-- Zevera: all steps come from the shared premiumize library.

local service = library("premiumize").service({ domain = "zevera.com", name = "Zevera" })

login, hosts, unrestrict = service.login, service.hosts, service.unrestrict
