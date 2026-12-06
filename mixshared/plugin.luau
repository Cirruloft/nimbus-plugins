-- mixshared.com: the shared XFileSharing library, plus its login page.

local site = library("xfilesharing").site({
	base = "http://mixshared.com",
	name = "MixShared",
	login_path = "/sign-in.html",
})

check, resolve, login = site.check, site.resolve, site.login
