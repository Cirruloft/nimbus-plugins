-- subyshare.com: the shared XFileSharing library, plus the calculation it asks visitors for, and
-- its own places for size, countdown and traffic.

local site = library("xfilesharing").site({
	base = "https://subyshare.com",
	name = "SubyShare",
	size_from_page = false,
	report_page = false,
	size_patterns = { [[<span class="label label-warning"[^>]*>([^<]+)</span>]] },
	countdown_patterns = { [[id="countdown"[^>]*>[^<]*<[^>]*>(\d+)</span>]] },
	traffic_patterns = { [[(?i)Usable Bandwidth\s*<span class="[^"]+">\s*(\d+(?:\.\d{1,2})? [A-Za-z]{2,5}) / [^<]+<]] },
	challenge = function(page, address)
		if not text.matches(page.url, [[/checkddos\.php]]) then
			return nil
		end
		-- "Verify: 3 x 4 =?"
		local f = form.find(page, "checkDDOS")
		local task = page:capture([[Verify\s*:\s*</span>\s*<strong>([0-9x+*\s-]+)=\?</strong>]])
		local result = task and text.arithmetic((string.gsub(string.lower(task), "x", "*")))
		if not f or not result then
			fail.outdated("visitor check")
		end
		f:set("b", tostring(result))
		local behind = http.submit(f)
		if text.matches(behind.url, [[/checkddos\.php]]) then
			fail.unavailable("SubyShare: the site did not accept the answer to its visitor check", 5)
		end
		if text.matches(behind.url, [[^https?://[^/]+/?$]]) and behind.url ~= address then
			-- The check forgot where the visitor was going.
			behind = http.get(address)
		end
		return behind
	end,
})

check, resolve, login = site.check, site.resolve, site.login
