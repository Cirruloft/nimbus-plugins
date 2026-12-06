-- vidoza.net: the shared XFileSharing library, plus where its pages keep the title, and how they
-- show a deleted video.

local site = library("xfilesharing").site({
	base = "https://vidoza.net",
	name = "Vidoza",
	video = true,
	report_page = false,
	name_patterns = { [[curFileName\s*(?:=|:)\s*"([^"]+)"]] },
})

check, resolve, login = site.check, site.resolve, site.login
