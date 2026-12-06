-- powv1deo.cc: the shared XFileSharing library, plus where its pages show the title, and its
-- download form, which is sent without the free button.

local site = library("xfilesharing").site({
	base = "https://powv1deo.cc",
	name = "PowVideo",
	video = true,
	dead_domains = { "powvideo.xyz" },
	name_patterns = { [[>\s*Watch ([^<>"]+)<strong>]] },
	download1_edit = function(_, fields)
		fields.method_free = nil
	end,
})

check, resolve, login = site.check, site.resolve, site.login
