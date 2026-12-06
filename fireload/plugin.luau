-- fireload.com: the shared yetishare library, with what the site does its own way.

local site = library("yetishare").site({
	domain = "fireload.com",
	name = "Fireload",
	info_page = false,
	name_patterns = { [[<title>([^<]+) \| Fireload</title>]], [[lass='fileApps'>\s*<p>([^<]+)</p><div]] },
	size_patterns = { [[>\s*File Size:\s*</strong>([^<]+)</p>]], [[class='item-size'[^>]*>([^<]+)<span]] },
	countdown_patterns = { [["dwait":\s*"?(\d+)]] },
})

check, resolve = site.check, site.resolve
