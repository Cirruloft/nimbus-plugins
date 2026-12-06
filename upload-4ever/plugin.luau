-- upload-4ever.com: the shared XFileSharing library, plus its short links and where its pages show
-- the file size.

local site = library("xfilesharing").site({
	base = "https://www.upload-4ever.com",
	name = "Upload-4ever",
	size_from_page = false,
	size_patterns = { [[You have requested <span class="text-info">[^<>"]+</span>\s*\((\d+(?:\.\d{1,2})? [A-Za-z]+)\)]] },
})

check, resolve, login = site.check, site.resolve, site.login
