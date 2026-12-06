-- kenfiles.com: the shared XFileSharing library, plus its own link and countdown places, and the
-- premium end on its account page.

local site = library("xfilesharing").site({
	base = "https://kenfiles.com",
	name = "Kenfiles",
	dead_domains = { "kfs.space" },
	link_patterns = {
		[[href="(https?://[^"]+)" target="_blank" title="Download file]],
		[=[["'](https?://(?:[\w-]+\.)?(?:kfs\.space|sfile\.cc)(?::\d{1,4})?/(?:files|d|p|f|b)/(?:\d+/)?[a-z0-9]+/[^<>"'/]*)["']]=],
	},
	countdown_patterns = { [[>(\d+)</span>\s*seconds\s*<]] },
	download2_fields = function(_, fields)
		fields.method_premium = ""
	end,
	account_info = function(page, result)
		-- The premium end is the first date in the future that is not the last visit.
		for _, shown in ipairs(page:capture_all([[(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})]])) do
			local date = text.date(shown)
			local visit = page:matches([[>\s*Last Visit:\s*</span>\s*<span>\s*]] .. shown) or page:contains(shown .. " UTC+1")
			if date and date > os.time() and not visit then
				result.kind = "premium"
				result.valid_until = date
				return
			end
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
