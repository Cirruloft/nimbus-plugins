-- filefox.cc: the shared XFileSharing library, plus its own places for name, countdown and link,
-- its login page and its limits.

local site = library("xfilesharing").site({
	base = "https://filefox.cc",
	name = "FileFox",
	name_patterns = { [[<p>([^<>"]+)</p>\s*<p class="file-size"]] },
	countdown_patterns = { [=[class\s*=\s*["']time-remain["']\s*>\s*(\d+)\s*</]=] },
	link_patterns = { [[class\s*=\s*"btn btn-default"\s*href\s*=\s*"(https?[^"]+)"]] },
	wait_patterns = { [=[(?i)(Wait\s*[^<>"]+\s*or\s*<a href\s*=\s*["'][^"']*["']\s*id\s*=\s*["']tariff-scroll)]=] },
	login_path = "/login",
})

check, resolve, login = site.check, site.resolve, site.login
