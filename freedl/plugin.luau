-- freedl.ink: the shared XFileSharing library, plus a form field that asks for the free download,
-- and its countdown.

local site = library("xfilesharing").site({
	base = "https://freedl.ink",
	name = "Freedl",
	dead_domains = { "frdl.to", "frdl.is" },
	countdown_patterns = { [[seconds\.html\(\s*(\d+)\s*\)]], [[var sec = (\d+);]] },
	download1_edit = function(_, fields)
		fields.download_free = "1"
	end,
	download2_fields = function(_, fields)
		fields.download_free = "1"
	end,
})

check, resolve, login = site.check, site.resolve, site.login
