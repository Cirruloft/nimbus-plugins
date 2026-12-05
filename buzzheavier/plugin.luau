-- buzzheavier.com
--
-- The file page has a download button that loads /<id>/download?t=<token> with htmx; the
-- answer carries the file URL in its `HX-Redirect` header instead of a body.

local function token(value, what)
	if type(value) ~= "string" or not text.matches(value, [[^[a-z0-9]+$]]) then
		fail.outdated(what)
	end
	return value
end

local function file_page(link)
	local page = http.get(link.url)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	if page.status >= 400 then
		fail.unexpected_status(page.status)
	end
	return page
end

local function file_name(page)
	local name = page:capture([[<title>\s*([^<>]+?)\s*</title>]])
	return name and text.decode_entities(name)
end

function check(link)
	token(link.id, "file id")
	local page = file_page(link)
	local size = page:capture([[class="download-btn[^"]*"[^>]*>[^<]*<span class="size">\s*([\d.,]+\s*[KMGT]?B)\s*<]])
	return { name = file_name(page), size = size and text.size(size) }
end

function resolve(link, ctx)
	token(link.id, "file id")
	local page = file_page(link)
	local request = page:capture([[class="download-btn[^"]*"\s+hx-get="([^"]+)"]])
		or page:capture([[hx-get="(/[a-z0-9]+/download\?[^"]*)"]])
		or fail.outdated("download button")
	local answer = http.request({
		url = page:join(text.decode_entities(request)),
		headers = { ["HX-Request"] = "true", ["HX-Current-URL"] = page.url, Referer = page.url },
		redirects = false,
	})
	errors.check(answer)
	local file = answer:header("hx-redirect") or answer:header("location") or fail.outdated("file URL in the download answer")
	return { url = page:join(file), file_name = file_name(page), referer = page.url }
end
