-- wrzucaj.pl: the shared yetishare library, with what the site does its own way.

-- The account's page shows the transfer that is left of the plan's: "12.5 / 50 GB".
local function traffic(info, base)
	local page = http.get(base .. "/account/edit")
	local block = page:capture([[<div([^>]*)>-</div>\s*<h3[^>]*>\s*(?:Available transfer|Dostępny transfer)\s*</h3>]])
	if not block then
		return
	end
	local left = text.capture(block, [[data-end="(\d+(?:\.\d+)?)"]])
	local max, unit = table.unpack(text.captures(block, [[data-postfix="&nbsp;/ (\d+(?:\.\d+)?) ([A-Za-z]+)"]]) or {})
	if left and max then
		info.traffic_left = text.size(left .. " " .. unit)
		info.traffic_max = text.size(max .. " " .. unit)
	end
end

local site = library("yetishare").site({
	domain = "wrzucaj.pl",
	name = "Wrzucaj",
	www = false,
	account_info = traffic,
})

check, resolve, login = site.check, site.resolve, site.login
