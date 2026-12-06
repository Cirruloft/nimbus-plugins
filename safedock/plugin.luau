-- safedock.io: the shared XFileSharing library, plus the premium traffic its pages show, which is
-- not the file size.

local site = library("xfilesharing").site({
	base = "https://safedock.io",
	name = "Safedock",
	ignore_patterns = { [[(?s)<div[^>]*id\s*=\s*"Prem_traffic"[^>]*>.*?</div>]] },
})

check, resolve, login = site.check, site.resolve, site.login
