-- takefile.link: the shared XFileSharing library, plus its short links, its login page, links of
-- deleted files that lead elsewhere, and its VIP accounts.

local site = library("xfilesharing").site({
	base = "https://takefile.link",
	name = "Takefile",
	login_path = "/user_login",
	offline_redirect = true,
	traffic_patterns = { [[Traffic available today</TD></TR>\s*</thead>\s*<TR><TD><b>\s*([^<>"]+?)\s*</b><]] },
	account_info = function(_, result)
		if result.kind == "premium" then
			return
		end
		-- VIP accounts show their end on a page of their own.
		local vip = http.get("https://vip.takefile.link/?op=my_account")
		local shown = vip:capture([[class="acc_data">(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})<]])
		local ends = shown and text.date(shown)
		if not ends then
			return
		end
		result.kind = "premium"
		result.valid_until = ends
		local traffic = vip:capture([[Traffic available today</TD></TR>\s*</thead>\s*<TR><TD><b>\s*([^<>"]+?)\s*</b><]])
		if traffic then
			result.traffic_left = string.sub(traffic, 1, 1) == "-" and 0 or text.size(traffic)
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
