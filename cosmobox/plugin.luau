-- cosmobox.org: the shared XFileSharing library, plus its short links and the sentences that tell
-- how long to wait.

local site = library("xfilesharing").site({
	base = "https://cosmobox.org",
	name = "CosmoBox",
	wait_patterns = {
		[[(?i)(You have downloaded \d+ files? per \d+ hours?)]],
		[[(?i)(You have reached your download limit \d+ files? for \d+ hours?)]],
	},
})

check, resolve, login = site.check, site.resolve, site.login
