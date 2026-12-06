-- dropmefiles.com
--
-- Share page in English (size; the download button names the file and its address). A share
-- with a password shows a form first; the site checks the password with a request and then
-- shows the button.

local SITE = "https://dropmefiles.com"

local function share_page(link)
	local page = http.request({ url = SITE .. "/" .. link.id, headers = { Cookie = "language=en" } })
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	return page
end

-- The button's "type:name:address": the file's name and address.
local function button(page)
	local source = page:capture([[(?is)download_btn dragout start_dl_btn.+data-downloadurl="([^"]+)]])
	if not source then
		return nil
	end
	source = text.decode_entities(source)
	return text.capture(source, [[^[^:]*:([^:]+):]]), text.capture(source, [[(https?.+)]])
end

local function locked(page)
	local f = form.with_field(page, "password")
	return f ~= nil and f:fields().username == nil
end

function check(link)
	local page = share_page(link)
	local name = button(page)
	local size = page:capture([[(?i)class="fileSize">([^<>"]*?)<]])
	return { name = name, size = size and size ~= "" and text.size(size) or nil }
end

function resolve(link)
	local page = share_page(link)
	for round = 1, 3 do
		if not locked(page) then
			break
		end
		local fields = form.with_field(page, "password"):fields()
		fields.password = ask.password(page.url, { wrong = round > 1 })
		fields.uid = link.id
		local answer = http.request({
			url = SITE .. "/s1/checkPassword",
			method = "POST",
			form = fields,
			headers = { ["X-Requested-With"] = "XMLHttpRequest", Referer = page.url },
		})
		if answer:matches([[(?i)"result"\s*:\s*"ok"]]) then
			page = share_page(link)
			break
		end
		if round == 3 then
			fail.password_required()
		end
	end
	local name, file = button(page)
	if not file then
		if page:contains("download when uploaded") then
			fail.unavailable("DropMeFiles: the upload of this file is not finished yet", 10)
		end
		fail.outdated("link to the file")
	end
	return { url = file, file_name = name, referer = page.url }
end
