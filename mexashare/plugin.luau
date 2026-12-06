-- mexa.sh: the shared XFileSharing library, plus where its pages name the file and tell how long
-- to wait.

local site = library("xfilesharing").site({
	base = "https://mexa.sh",
	name = "Mexashare",
	name_patterns = { [[(?i)>\s*You have requested the file[^<>]+<a[^>]+>([^<>"]+)<]] },
	wait_patterns = { [[(?is)(you can download this file after\s*:\s*</a><br>\s*<br><br>\s*<a.*?)</a>]] },
})

check, resolve, login = site.check, site.resolve, site.login
