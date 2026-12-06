-- fappic.com: the shared XFileSharing library, plus its own login page.

local site = library("xfilesharing").site({
	base = "https://fappic.com",
	name = "Fappic",
	image = true,
	login_path = "/?op=login",
})

check, resolve, login = site.check, site.resolve, site.login
