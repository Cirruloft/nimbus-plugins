-- streama2z.com: the shared XFileSharing library, plus where its pages keep the links, and its
-- words for videos without downloads.

local site = library("xfilesharing").site({
	base = "https://streama2z.com",
	name = "StreamA2Z",
	video = true,
	dead_domains = { "streama2z.xyz", "streama2z.pro" },
	report_page = false,
	link_patterns = {
		[=[\('mp4link'\)\.value='(https?://[^'"]+)']=],
		[=[\('sources'\)\.value='(https?://[^'"]+)']=],
	},
})

check, resolve, login = site.check, site.resolve, site.login
