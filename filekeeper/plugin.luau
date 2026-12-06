-- filekeeper.net: the shared XFileSharing library, plus the file name in its share link and a
-- download form its pages build with a script.

local site = library("xfilesharing").site({
	base = "https://filekeeper.net",
	name = "Filekeeper",
	name_patterns = { [[link="https?://[^/]+/[a-z0-9]{12}/([^"/]+)"]] },
	download2_build = function(page)
		local id = page:capture([[data-code="([a-z0-9]+)]])
		if not id or not page:contains("'op': 'download2'") then
			return nil
		end
		return {
			op = "download2",
			id = id,
			rand = "",
			referer = "",
			method_free = "Free download",
			down_direct = "1",
		}
	end,
})

check, resolve, login = site.check, site.resolve, site.login
