-- media.cm: the shared XFileSharing library, plus its download page, which is the page of a video,
-- and where that page shows the link.

local site = library("xfilesharing").site({
	base = "https://media.cm",
	name = "Media.cm",
	video = true,
	report_page = false,
	page_path = "/d/%s",
	link_patterns = { [[This download link will be available for your IP-address next[^<]*</div>\s*<a href="(https?://[^"]+)]] },
})

check, resolve, login = site.check, site.resolve, site.login
