-- hd-vk.com: the shared XFileSharing library with its steps for video sites.

local site = library("xfilesharing").site({
	base = "https://hd-vk.com",
	name = "HD-VK",
	video = true,
})

check, resolve, login = site.check, site.resolve, site.login
