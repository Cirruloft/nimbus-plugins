-- ubiqfile.com: the shared XFileSharing library, plus its own places for name, size and traffic,
-- and the price lists that do not count.

local site = library("xfilesharing").site({
	base = "https://ubiqfile.com",
	name = "Ubiqfile",
	report_page = false,
	name_patterns = {
		[=[class="paneld">([^<>"]+)\[\d+\.\d+ [A-Za-z]{2,5}\]</div>]=],
		[[name=description content="Download File ([^<>"]+)"]],
	},
	size_patterns = { [[>\s*Size\s*:\s*(\d+[^<]+)</div>]] },
	ignore_patterns = {
		[[(?s)Upgrade to premium\s*</h.*?</ul>]],
		[[(?s)Slow download\s*</h.*?</ul>]],
	},
	traffic_patterns = { [[Premium Traffic\s*</TD>\s*<TD>\s*<b[^>]*>([^<]+)</b>]] },
})

check, resolve, login = site.check, site.resolve, site.login
