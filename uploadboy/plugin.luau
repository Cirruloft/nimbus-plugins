-- uploadboy.com: the shared XFileSharing library, plus links to its download step, its countdown
-- and where its pages link the file.

local site = library("xfilesharing").site({
	base = "https://uploadboy.com",
	name = "UploadBoy",
	countdown_patterns = { [[class="count">\s*(\d+)\s*</span>]] },
	link_patterns = { [=[(https?://[^/"'<>\s]+/d/[a-z0-9]{12}/[^<>"']+)]=] },
})

check, resolve, login = site.check, site.resolve, site.login
