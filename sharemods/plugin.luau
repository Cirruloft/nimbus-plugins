-- sharemods.com: the shared XFileSharing library, plus the page with a Turnstile check it puts
-- between the download form and the file.

local site = library("xfilesharing").site({
	base = "https://sharemods.com",
	name = "Sharemods",
	link_patterns = { [[href="(https://[^"]+)"\s*id="downloadbtn"]] },
	link_read = function(page)
		if page:matches([[href="https://[^"]+"\s*id="downloadbtn"]]) then
			return nil
		end
		local step = page:capture([[href="(https://[^"]+)"[^>]*class="btn btn-primary"]])
		if not step then
			return nil
		end
		-- The button leads to the file, or to one more page that checks the visitor.
		local shown = http.probe(step)
		local kind = shown:header("content-type") or ""
		if shown:file_name() or (kind ~= "" and not text.matches(kind, [[(?i)^\s*text/|xhtml]])) then
			return shown.url
		end
		local f = form.find(shown, "vform")
		local key = shown:capture([[data-sitekey="([^"]+)"]])
		if not f or not key then
			return nil
		end
		local fields = f:fields()
		fields["cf-turnstile-response"] = captcha.turnstile(key, shown.url)
		local answer = http.request({ url = shown:join(f.action), method = "POST", form = fields, redirects = false })
		return answer:header("location")
	end,
})

check, resolve, login = site.check, site.resolve, site.login
