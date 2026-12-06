-- mediafile.cc: the shared yetishare library, with what the site does its own way.

-- The site's form counts on a field its script would add for the captcha it once used.
local function complete(body, fields)
	local expected = string.find(body, "g-recaptcha-response", 1, true) ~= nil
	if fields.adcopy_challenge ~= nil and expected and fields["g-recaptcha-response"] == nil then
		fields["g-recaptcha-response"] = "1"
	end
end

local site = library("yetishare").site({
	domain = "mediafile.cc",
	name = "MediaFile",
	other_domains = { "mediafiles.cc", "mediafile.cloud", "mediafiles.club" },
	www = false,
	form_fields = complete,
})

check, resolve, login = site.check, site.resolve, site.login
