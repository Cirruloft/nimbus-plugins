-- vidzy.org: the shared XFileSharing library, plus its own login page.

local site = library("xfilesharing").site({
	base = "https://vidzy.org",
	name = "Vidzy",
	video = true,
	login_path = "/auth/login",
})

check, resolve, login = site.check, site.resolve, site.login
