-- mp4upload.com: the shared XFileSharing library, plus its own countdown.

local site = library("xfilesharing").site({
	base = "https://mp4upload.com",
	name = "Mp4Upload",
	video = true,
	countdown_patterns = { [[class="seconds-num seconds"[^>]*>(\d+)]] },
})

check, resolve, login = site.check, site.resolve, site.login
