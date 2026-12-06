-- file.al: the shared XFileSharing library, plus a login that is not bound to the IP address.

local site = library("xfilesharing").site({
	base = "https://file.al",
	name = "File.al",
	login_fields = function(_, fields)
		fields.bind_to_ip = "0"
	end,
})

check, resolve, login = site.check, site.resolve, site.login
