-- dz4up1.com: all steps come from the shared yetishare library.

local site = library("yetishare").site({
	domain = "dz4up1.com",
	name = "Dz4Up",
	other_domains = { "dz4up.com", "speed4up.net", "speed4up.com" },
	account_connections = 1,
})

check, resolve, login = site.check, site.resolve, site.login
