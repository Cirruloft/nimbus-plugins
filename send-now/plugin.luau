-- send.now: the shared XFileSharing library, plus its short links, its login page, and its own
-- places for name, size and traffic.

local site = library("xfilesharing").site({
	base = "https://send.now",
	name = "Send.now",
	dead_domains = { "usersfiles.com" },
	size_from_page = false,
	report_page = false,
	login_path = "/?op=login",
	name_patterns = {
		[[class\s*=\s*"modal-title"\s*id="qr"[^>]*>\s*([^<]*?)\s*</h\d+>]],
		[[data-feather\s*=\s*"file"[^>]*>\s*</i>\s*([^<]*?)\s*</h\d+>]],
	},
	size_patterns = { [=[id="downloadbtn[^>]*>\s*<i [^>]*></i>\s*Download \[([^<\]]+)\]</button>]=] },
	traffic_patterns = { [[(?s)>\s*Premium Bandwidth.*?<h3[^>]*>(\d+[^<]+)</h3>]] },
})

check, resolve, login = site.check, site.resolve, site.login
