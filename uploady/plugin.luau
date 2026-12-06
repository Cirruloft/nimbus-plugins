-- uploady.io: the shared XFileSharing library, plus the request that starts its countdown, the
-- captcha on its download button, and its limits.

local site = library("xfilesharing").site({
	base = "https://uploady.io",
	name = "Uploady",
	dead_domains = { "uploadydl.com" },
	wait_patterns = {
		[[Delay between downloads must not be less than (\d+ minutes?)]],
		[[id="secleft"[^<]*left="(\d+)]],
	},
	download1_edit = function(page, fields)
		-- The countdown starts with a request that hands out the form's token.
		local address = string.gsub(page.url, "[?#].*$", "")
		local started = http.request({ url = address .. "?start_countdown=1", headers = { Accept = "*/*" } }):json()
		if type(started) == "table" and started.rand then
			fields.rand = tostring(started.rand)
		end
		local seconds = tonumber(page:capture([[var\s*timeleft\s*=\s*(?:parseInt\(")?(\d+)]]) or page:capture([[id\s*=\s*"wait-time"[^>]*>\s*(\d+)]]))
		if seconds and seconds > 0 then
			wait(seconds + 1)
		end
	end,
	download2_fields = function(page, fields)
		local key = page:capture([[<button[^>]*id="mfree_dwn"[^>]*data-sitekey="([^"]+)"]])
		if key then
			fields["g-recaptcha-response"] = captcha.recaptcha_v2(key, page.url)
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
