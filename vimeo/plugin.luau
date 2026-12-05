-- vimeo.com
--
-- The embed player loads player.vimeo.com/video/<id>/config (with ?h=<hash> for unlisted
-- videos). It has the title and the HLS manifest per CDN; the default CDN is used. Videos
-- with request.drm are protected by DRM and refused.

local function config(link)
	if not text.matches(link.id, [[^\d+$]]) then
		fail.outdated("video id")
	end
	local target = "https://player.vimeo.com/video/" .. link.id .. "/config"
	if link.hash then
		target = target .. "?h=" .. url.encode(link.hash)
	end
	local page = http.get(target)
	if page.status == 404 then
		fail.offline()
	end
	errors.check(page)
	if page.status == 403 then
		fail.account_required()
	end
	local result = page:json()
	if type(result) ~= "table" or type(result.video) ~= "table" then
		fail.unexpected_status(page.status)
	end
	return result
end

function check(link)
	local result = config(link)
	return { name = result.video.title }
end

function resolve(link, ctx)
	local result = config(link)
	if type(result.request) == "table" and result.request.drm ~= nil then
		-- Nimbus does not circumvent DRM.
		fail.unavailable("this Vimeo video is protected by DRM", 7 * 24 * 60)
	end
	local files = type(result.request) == "table" and result.request.files or {}
	local hls = type(files) == "table" and files.hls
	if type(hls) ~= "table" or type(hls.cdns) ~= "table" then
		if type(files) == "table" and files.dash == nil then
			fail.unavailable("Vimeo offers no stream for this video", 60)
		end
		fail.outdated("HLS stream in the player configuration")
	end
	local cdn = hls.cdns[hls.default_cdn]
	if type(cdn) ~= "table" then
		for _, any in pairs(hls.cdns) do
			cdn = any
			break
		end
	end
	if type(cdn) ~= "table" or type(cdn.url) ~= "string" then
		fail.outdated("HLS URL in the player configuration")
	end
	return { url = cdn.url, stream = "hls", file_name = result.video.title }
end
