-- ouo.io / ouo.press: a link shortener (a link crawler: this script only defines `folder`).
--
-- Links that carry their target (`?s=https://...` or `?s=<base64>`) are read without a
-- request. Otherwise: short link page -> form "form-captcha" (to /go/<id>) with a reCAPTCHA
-- -> the user solves it -> one more form (to /xreallcygo/<id> or /go/<id>) -> a redirect to
-- the target.

local SITE = "https://ouo.io"

-- How many forms are followed before giving up.
local MAX_STEPS = 4

local function is_own(url)
	local host = string.lower(text.capture(url, [[^https?://([^/:?#]+)]]) or "")
	return text.matches(host, [[^(?:www\.)?ouo\.(?:io|press)$]])
end

-- The target a link carries in its `s` value, or nil.
local function carried(value)
	local target = url.decode(value)
	if text.matches(target, [[^(?:https?|ftp)://]]) then
		return target
	end
	local decoded = text.base64_decode(target)
	if decoded and text.matches(decoded, [[^(?:https?|ftp)://]]) then
		return decoded
	end
	return nil
end

-- The target a page or answer leads to: its redirect or its meta refresh, if it leaves ouo.
local function target_of(answer)
	local location = answer:header("location")
	if not location then
		location = answer:capture([[http-equiv="refresh" content="\d+;\s*url=(https?://[^"]*)"]])
	end
	if location then
		return answer:join(location)
	end
	return nil
end

function folder(link)
	if link.target then
		local target = carried(link.target)
		if target then
			return { target }
		end
	end
	local page = http.get(SITE .. "/" .. link.id)
	errors.check(page)
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	local key = page:capture([[data-sitekey="([^"]+)"]])
	local step = form.find(page, "form-captcha") or fail.outdated("captcha form")
	local fields = step:fields()
	if key then
		fields["g-recaptcha-response"] = captcha.recaptcha_v2(key, page.url)
	end
	local current = page
	for _ = 1, MAX_STEPS do
		local answer = http.request({
			url = current:join(step.action or current.url),
			method = "POST",
			form = fields,
			headers = { Referer = current.url },
			redirects = false,
		})
		errors.check(answer)
		local target = target_of(answer)
		if target and not is_own(target) then
			return { target }
		end
		if target then
			answer = http.get(target)
		end
		step = form.find(answer, "form-go") or form.with_field(answer, "_token")
		if not step then
			break
		end
		fields = step:fields()
		current = answer
	end
	fail.outdated("the target of the short link")
end
