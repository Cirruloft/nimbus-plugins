-- datanodes.to: the shared XFileSharing library, plus the download form and captcha its pages keep
-- in attributes, and the JSON answer that holds the link.

local site = library("xfilesharing").site({
	base = "https://datanodes.to",
	name = "Datanodes",
	name_patterns = { [[file-actions link="https?://[^/]+/[a-z0-9]{12}/([^/"]+)"]] },
	countdown_patterns = { [[countdown="(\d+)"]] },
	download2_build = function(page)
		local id = text.capture(page.url, [[/([a-z0-9]{12})(?:[/?#]|$)]]) or page:capture([[file-actions link="https?://[^/]+/([a-z0-9]{12})/]])
		if not id or not page:matches([[countdown="\d+"]]) then
			return nil
		end
		local referer = page:capture([[<download-countdown[^>]*?\sreferer="([^"]*)"]])
		local method = page:capture([[<download-countdown[^>]*?\sfree-method="([^"]+)"]])
		return {
			op = "download2",
			id = id,
			rand = page:capture([[rand="([^"]+)"]]) or "",
			dl_token = page:capture([[dl-token="([^"]+)"]]),
			referer = referer and referer ~= "" and text.decode_entities(referer) or page.url,
			method_free = method and text.decode_entities(method) or "Free Download >>",
		}
	end,
	download2_fields = function(page, fields)
		fields.g_captch__a = "1"
		fields.method_premium = ""
		-- The captcha is kept in an attribute until the countdown ends.
		local drawn = page:capture([[captcha-html="([^"]*)"]])
		local key = drawn and text.capture(text.decode_entities(drawn), [[data-sitekey="([^"]+)"]])
		if key then
			fields["g-recaptcha-response"] = captcha.recaptcha_v2(key, page.url)
		end
	end,
	link_read = function(page)
		local answer = page:json()
		local address = type(answer) == "table" and answer.url
		if type(address) ~= "string" or address == "" then
			return nil
		end
		if text.matches(address, [[(?i)^https?%3A]]) then
			address = url.decode(address)
		end
		return (string.gsub(address, "[\r\n]", ""))
	end,
	account_info = function(page, result)
		local shown = page:capture([[Valid until\s*<span[^>]*>\s*([A-Za-z]+ \d{1,2}, \d{4})\s*</span>]])
		local ends = shown and text.date(shown)
		if ends then
			result.kind = "premium"
			result.valid_until = ends
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
