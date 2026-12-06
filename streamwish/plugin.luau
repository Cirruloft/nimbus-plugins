-- streamwish.com: the shared XFileSharing library, plus its download page, where its pages show
-- title and link, and its own error texts; every link is loaded from the address the site serves
-- downloads from.

local site = library("xfilesharing").site({
	base = "https://vibuxer.com",
	name = "Streamwish",
	video = true,
	dead_domains = { "streamwish.com", "streamwish.to", "awish.pro", "embedwish.com", "wishembed.pro", "vidcloud.top", "gdplry.online", "jwplayerhls.com", "wishonly.site", "dwish.pro", "cloudwish.xyz", "playerwish.com", "rapidplayers.com", "streamhg.com", "hlsflex.com", "swiftplayers.com", "ultpreplayer.com", "recordplay.biz", "hgplaycdn.com", "hailindihg.com", "auvexiug.com", "davioad.com", "habetar.com", "hglink.to", "kravaxxa.com", "zuvioeb.com", "tryzendm.com", "yuguaab.com", "xenolyzb.com", "guxhag.com", "dumbalag.com", "haxloppd.com", "medixiru.com", "hgcloud.to", "hgplayer.sbs", "audinifer.com", "hanerix.com", "masukestin.com", "playnixes.com", "hglamioz.com", "niramirus.com", "huntrexus.com" },
	size_from_page = false,
	report_page = false,
	official_path = "/f/%s",
	name_patterns = {
		[[<h1 class="h5 mb-3">([^<]+)</h1>]],
		[[<h3[^>]*>\s*Download ([^<]+)</h3>]],
	},
	link_patterns = { [[href="(https?://[^"]+)"[^>]*>\s*Download\s*<]] },
})

check, resolve, login = site.check, site.resolve, site.login
