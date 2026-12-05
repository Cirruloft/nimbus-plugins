-- Dropbox
--
-- A shared link with `dl=1` redirects to the file on a content server (a shared folder
-- comes as one zip file). A request for its first byte tells name and size.

-- The link with `dl=1` instead of `dl=0` (or added).
local function download_url(link)
	local url = string.gsub(link.url, "#.*$", "")
	local replaced, count = string.gsub(url, "([?&])dl=%d", "%1dl=1")
	if count > 0 then
		return replaced
	end
	if string.find(url, "?", 1, true) then
		return url .. "&dl=1"
	end
	return url .. "?dl=1"
end

-- The first byte of the file; fails if the link is gone.
local function first_byte(link)
	local answer = http.probe(download_url(link))
	if answer.status == 404 or answer.status == 410 then
		fail.offline()
	end
	if answer.status == 429 then
		fail.unavailable("Dropbox limits the downloads of this link right now", 60)
	end
	if answer.status >= 400 then
		fail.unexpected_status(answer.status)
	end
	-- Dropbox answers a link that does not exist (any more) with a web page of its own;
	-- files come as attachments.
	if not answer:file_name() and string.find(answer:header("content-type") or "", "^text/") then
		fail.offline()
	end
	return answer
end

function check(link)
	local answer = first_byte(link)
	return { name = answer:file_name(), size = answer:file_size() }
end

function resolve(link, ctx)
	local answer = first_byte(link)
	return { url = download_url(link), file_name = answer:file_name() }
end
