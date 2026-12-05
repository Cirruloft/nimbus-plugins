-- ddownload.com: the shared XFileSharing library, plus where this site's own templates put
-- the file name, size, countdown and traffic.

local MB = 1000 * 1000

local site = library("xfilesharing").site({
	base = "https://ddownload.com",
	name = "DDownload",
	name_patterns = {
		[[(?i)class="[^"]*dk-dl-name"[^>]*>\s*([^<]+?)\s*</]],
		[[(?i)<h1[^>]*class="file-info-name"[^>]*>([^<]+)</h1>]],
		[[(?i)class="[^"]*dl-file-name"[^>]*>\s*([^<]+?)\s*</]],
	},
	size_patterns = {
		[[(?i)class="[^"]*dk-dl-size"[^>]*>\s*([^<]+?)\s*</]],
		[[(?i)class="(?:dl-)?file-size">([^<>"]+)<]],
	},
	countdown_patterns = { [[id="dk2CountdownNum"[^>]*>\s*(\d{1,3})]] },
	-- Traffic in MB as data, not as text.
	account_info = function(page, result)
		local left = tonumber(page:capture([[data-traffic="(-?\d+)"]]))
		if left then
			result.traffic_left = math.max(0, left) * MB
			local max = tonumber(page:capture([[var\s*totalTrafficMB\s*=\s*(\d+)]]))
			result.traffic_max = max and max * MB or nil
		end
	end,
})

check, resolve, login = site.check, site.resolve, site.login
