-- prefiles.com: the shared XFileSharing library, plus its account page, and its own sentences for
-- the link and the waiting time.

local site = library("xfilesharing").site({
	base = "https://prefiles.com",
	name = "PreFiles",
	account_path = "/my-account",
	traffic_patterns = {
		[[Traffic Remaining</td>\s*<td>\s*([^<>"]+?)\s*</td>]],
		[[Traffic remaining</label></td>\s*<td>([^<>"]+)<]],
	},
	wait_patterns = { [[>\s*(Your subsequent download will be started in[^<>]+)]] },
	link_patterns = { [[href="(https?://[^"]+)"[^>]*>\s*Click here to Download]] },
})

check, resolve, login = site.check, site.resolve, site.login
