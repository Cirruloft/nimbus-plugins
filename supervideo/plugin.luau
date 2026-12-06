-- supervideo.cc: the shared XFileSharing library, plus its download page, where its pages show
-- title and size, and how they show a deleted video.

local site = library("xfilesharing").site({
	base = "https://supervideo.cc",
	name = "SuperVideo",
	video = true,
	size_from_page = false,
	official_path = "/v/%s",
	name_patterns = {
		[[<h1 class="download__title">([^<]+)</h1>]],
		[[<h5 class="text-white">([^<]+)</h5>]],
		[[<h3[^>]*>\s*Download ([^<]+)</h3>]],
	},
	size_patterns = { [[<div class="col-auto"[^>]*>\s*(\d+[^<]+)</div>]] },
})

check, resolve, login = site.check, site.resolve, site.login
