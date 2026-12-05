-- katfile.com: the shared XFileSharing library, plus this site's script-built free form, its
-- countdown variable and its premium package table.

local function device_id(page)
	local hex = text.sha256(page.url .. os.time() .. os.clock())
	return string.format("%s-%s-4%s-a%s-%s", hex:sub(1, 8), hex:sub(9, 12), hex:sub(14, 16), hex:sub(18, 20), hex:sub(21, 32))
end

local function js_var(page, name)
	return page:capture([[var\s+]] .. name .. [[\s*=\s*"([^"]*)"]])
end

local site = library("xfilesharing").site({
	base = "https://katfile.com",
	name = "Katfile",
	countdown_patterns = { [[var estimated_time = (\d+)]] },
	-- Without a form, the page sets the form's values as script variables.
	download1_fields = function(page)
		local id = js_var(page, "FILE_ID")
		if not id then
			return nil
		end
		return {
			op = "download1",
			id = id,
			usr_login = js_var(page, "USR_LOGIN") or "",
			fname = js_var(page, "FNAME") or "",
			referer = js_var(page, "REFERER") or "",
			method_free = "1",
		}
	end,
	download2_fields = function(page, fields)
		fields.device_id = fields.device_id or device_id(page)
	end,
	account_info = function(page, result)
		local used, max, unit = table.unpack(page:captures(
			[[(?i)>\s*Traffic available(?:\s*today)?\s*</span>\s*<small>\s*([0-9.]+)\s*/\s*([0-9.]+)\s*([TGMK]?B)]]
		) or {})
		if used then
			local total = text.size(max .. " " .. unit)
			local spent = text.size(used .. " " .. unit)
			if total and spent then
				result.traffic_max = total
				result.traffic_left = math.max(0, total - spent)
			end
		end
		local package = page:capture([[(?is)<TR>\s*<TD>\s*(Premium\s*Package.*?)</TD>\s*</TR>]])
		local ends = package and text.capture(package, [[until\s*(?:<b>)?(\d{4}-\d{2}-\d{2}\s[\d:]+)</]])
		if ends then
			result.kind = "premium"
			result.valid_until = text.date(ends)
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
