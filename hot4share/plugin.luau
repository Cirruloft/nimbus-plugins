-- hot4share.com: the shared XFileSharing library, plus the premium plans its pages list, which do
-- not count.

local site = library("xfilesharing").site({
	base = "https://hot4share.com",
	name = "Hot4share",
	ignore_patterns = { [[(?s)<div[^>]*class\s*=\s*"premiumPlan"[^>]*>.*?</div>]] },
})

check, resolve, login = site.check, site.resolve, site.login
