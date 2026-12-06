-- filejoker.net: the shared XFileSharing library, plus its `/file/` links, its own places for
-- name, size, countdown and link, its session API for the login, and its limits.

local site = library("xfilesharing").site({
	base = "https://filejoker.net",
	name = "FileJoker",
	size_from_page = false,
	name_patterns = {
		[[class="name-size">([^<>"]+)<small>]],
		[[class="name-size"><span>([^<>"]+)</span>]],
		[[class\s*=\s*"[^"]*name-size[^>]*>\s*<[^>]*class\s*=\s*"[^"]*file-name[^>]*>\s*([^<]*?)\s*</p>]],
	},
	size_patterns = {
		[[class="name-size">[^<>"]+<small>\(([^<>"]+)\)</small>]],
		[[class="name-size"><span>[^<>"]+</span> <p>([^<>"]+)<]],
		[[class\s*=\s*"[^"]*file-size[^>]*>\s*([^<]*?)\s*</p>]],
	},
	countdown_patterns = { [[class="alert-success">(\d+)</span>]] },
	link_patterns = {
		[["(https?://f?s\d+[^/"]+/[^"]+)"]],
		[[href\s*=\s*"(https?://[^<>"]+)"\s*class\s*=\s*"btn btn[^"]*"]],
		[["(https?://[^/"]+/[a-z0-9]{50,100}/[^"]+)"]],
	},
	wait_patterns = { [[(?i)(Wait .*? to download for free[^<>]+)]] },
	login_path = "/login",
	account_path = "/profile",
	session_api = { path = "/zapi", user_field = "email" },
	download1_edit = function(page, fields)
		fields.id = fields.id or text.capture(page.url, [[/([a-z0-9]{12})(?:[/?#]|$)]])
		http.set_cookie(page.url, "ab=2; Path=/")
	end,
	download2_fields = function(page)
		if page:contains("/xcaptcha/api.js") then
			-- A picture puzzle of the site's own: no one can answer it here yet.
			fail.captcha_required()
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
