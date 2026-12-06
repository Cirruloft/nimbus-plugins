-- novafile.org: the shared XFileSharing library, plus its `/file/` links, its own places for name,
-- size and countdown, and its session API for accounts.

local site = library("xfilesharing").site({
	base = "https://novafile.org",
	name = "Novafile",
	size_from_page = false,
	name_patterns = { [[class="name">([^<>"]+)<]] },
	size_patterns = { [[class="size">([^<>"]+)<]] },
	countdown_patterns = { [[class="alert-success[^"]*">(\d+)</span>]] },
	login_path = "/login",
	session_api = { path = "/napi", download = true },
})

check, resolve, login = site.check, site.resolve, site.login
