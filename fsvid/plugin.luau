-- fsvid.lol: the shared XFileSharing library, plus where its pages show title and link.

local site = library("xfilesharing").site({
	base = "https://fsvid.lol",
	name = "Fsvid",
	video = true,
	name_patterns = { [[>\s*Informations sur votre fichier : ([^<]+)</th>]] },
	link_patterns = {
		[[<a href="(https?://[^"]+)">\s*Lancer le téléchargement]],
		[[id="customDownloadSpan"[^>]*>\s*<a href="(https://[^"]+)]],
	},
})

check, resolve, login = site.check, site.resolve, site.login
