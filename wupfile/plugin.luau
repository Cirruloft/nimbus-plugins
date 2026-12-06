-- wupfile.com: the shared XFileSharing library, plus where its account page shows the traffic, and
-- its accounts without an end.

local site = library("xfilesharing").site({
	base = "https://wupfile.com",
	name = "Wupfile",
	dead_domains = { "salefiles.com" },
	size_from_page = false,
	traffic_patterns = { [[value="([^<>"]+)"> </b>\s*<a class="profile-userbuttons" href=\?op=ex_traffic]] },
	account_info = function(page, result)
		-- An account that pays by traffic has no end.
		if page:matches([[Premium traffic remaining\s*<]]) then
			result.kind = "premium"
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
