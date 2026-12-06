-- imgporn.to: the shared yetishare library, with what the site does its own way.

-- The file's page starts the download with the file's number and a hash of it.
local function direct(body)
	local id, hash = table.unpack(text.captures(body, [[triggerFileDownload\((\d+),\s*'([a-f0-9]{64})]]) or {})
	if not id then
		return nil
	end
	return "/page/direct_download.php?fileId=" .. id .. "&fileHash=" .. hash
end

local site = library("yetishare").site({
	domain = "imgporn.to",
	name = "ImgPorn",
	other_domains = { "thotdrive.com" },
	info_page = false,
	details_path = "/ajax/_account_file_details.ajax.php",
	details_fields = function(id)
		return { u = id }
	end,
	continue_read = direct,
})

check, resolve, login = site.check, site.resolve, site.login
