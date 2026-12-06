-- down.fast-down.com: the shared XFileSharing library, plus a form field its pages fill with a
-- random number, and its file servers.

local site = library("xfilesharing").site({
	base = "https://down.fast-down.com",
	name = "Fast-Down",
	link_patterns = { [[(?i)"(https?://fs\d+\.[^"]+)"]] },
	download2_fields = function(_, fields)
		if fields.ddon2 == "" then
			fields.ddon2 = tostring(math.random(1, 2041414))
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
