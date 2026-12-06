-- clicknupload.click: the shared XFileSharing library, plus where its pages show the file size.

local site = library("xfilesharing").site({
	base = "https://clicknupload.click",
	name = "ClicknUpload",
	dead_domains = { "clicknupload.red", "clicknupload.link", "clicknupload.com", "clicknupload.club", "clickndownload.cloud" },
	size_from_page = false,
	size_patterns = { [[(?i)>\s*size\s*</span>\s*<span>([^<]+)</span>]] },
})

check, resolve, login = site.check, site.resolve, site.login
