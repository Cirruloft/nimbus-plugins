-- down.mdiaload.com: the shared XFileSharing library, plus form fields its pages fill with a
-- random number, and its empty page for files that are gone.

local site = library("xfilesharing").site({
	base = "https://down.mdiaload.com",
	name = "Mdiaload",
	dead_domains = { "filedown.org", "giga-down.com", "earn4files.com" },
	download2_fields = function(_, fields)
		for name, range in pairs({ dons = 1000000, ddon1 = 2041414 }) do
			if fields[name] == "" then
				fields[name] = tostring(math.random(1, range))
			end
		end
		if fields.adblock_detected then
			fields.adblock_detected = ""
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
