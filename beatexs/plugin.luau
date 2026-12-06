-- beatexs.com: the shared XFileSharing library, plus the file name its pages write with a script,
-- and its login page.

local site = library("xfilesharing").site({
	base = "https://beatexs.com",
	name = "Beatexs",
	name_patterns = { [[script>document\.write\("([^<>"]+)"\);</script>]] },
	login_path = "/login",
})

check, resolve, login = site.check, site.resolve, site.login
