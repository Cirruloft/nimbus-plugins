-- temp.sh
--
-- The file page shows the size and a form ("Click here to download") whose answer is the
-- file. Files that are gone answer with 404 or 500.

local function file_page(link)
	local page = http.get(link.url)
	if page.status == 404 or page.status == 500 then
		fail.offline()
	end
	return page
end

function check(link)
	local size = file_page(link):capture([[(?i)th>\s*File Size\s*</th><td>([^<]+)</td>]])
	return { name = url.decode(link.name), size = size and text.size(size) }
end

function resolve(link)
	local page = file_page(link)
	local download = form.matching(page, [[(?i)Click here to download]]) or fail.outdated("download form")
	return { url = download.action, form = download:fields(), file_name = url.decode(link.name) }
end
