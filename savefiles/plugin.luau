-- savefiles.com: the shared XFileSharing library, plus where its pages show the link, and its
-- download form, which wants the file's id filled in.

local site = library("xfilesharing").site({
	base = "https://savefiles.com",
	name = "Savefiles",
	video = true,
	size_from_page = false,
	link_patterns = { [[direct link will be available for your IP next[^<]*<br>\s*<br>\s*<a href="(https?://[^"]+)]] },
	download2_fields = function(page, fields)
		local id = text.capture(page.url, [[/([a-z0-9]{12})(?:[/.?#]|$)]])
		if id and fields.file_code ~= nil then
			fields.file_code = id
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
