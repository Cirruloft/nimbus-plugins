-- hightail.com (formerly YouSendIt)
--
-- What somebody sends is a space: a folder of files. A file inside it is linked as
-- <space link>?file=<file id>. Older links (/download/<id>) lead to a space.
--
-- The API of the spaces wants a session (a cookie it hands out on request), tells the id of
-- a space from the name in its link, and lists the files of the space. A file is downloaded
-- by the ids of the space, the file and the file's version. Folders inside a space are not
-- listed.

local SPACES = "https://spaces.hightail.com"
local API = "https://api.spaces.hightail.com/api/v1"
local DOWNLOAD = "https://download.spaces.hightail.com/api/v1/download/"

local function is_text(value)
	return type(value) == "string" and value ~= ""
end

local function stamp()
	return string.format("%.0f", os.time() * 1000)
end

-- Opens the space of a link: its name in links, its id, its title and its files.
local function open(link)
	local session = http.get(API .. "/auth/sessionInfo?cacheBuster=" .. stamp()):capture([["sessionId"\s*:\s*"([^"]+)"]])
	if not session then
		fail.unavailable("Hightail gave no session", 10)
	end
	-- The API and the download server both know the visitor by this cookie.
	http.set_cookie(API, "sessionId=" .. session .. "; Path=/")
	http.set_cookie(DOWNLOAD, "sessionId=" .. session .. "; Path=/")
	local name = link.space
	if link.sent then
		-- The API knows an older link by its Base64-coded path.
		local page = http.get(API .. "/link/" .. text.base64_encode("/" .. link.sent))
		if page.status == 404 or page.status == 500 then
			fail.offline()
		end
		local space = page:capture([["spaceUrl"\s*:\s*"([^"]+)"]])
		name = space and string.match(space, "(%w+)/?$") or fail.offline()
	end
	local page = http.get(API .. "/spaces/url/" .. name .. "?status=SEND")
	local about = page:json()
	if page.status == 404 or type(about) ~= "table" or is_text(about.errorMessage) or not is_text(about.id) then
		fail.offline()
	end
	local listing = http.get(API .. "/files/" .. about.id .. "?cacheBuster=" .. stamp() .. "&depth=1&limit=10000&offset=0&sort=custom")
	local data = listing:json()
	if type(data) ~= "table" or type(data.children) ~= "table" then
		fail.outdated("file list")
	end
	return { name = name, id = about.id, title = is_text(data.name) and data.name or nil, files = data.children }
end

-- The file a link names; fails if the space does not hold it.
local function file_in(link, space)
	for _, file in space.files do
		if type(file) == "table" and file.isDirectory ~= true and file.fileId == link.file then
			return file
		end
	end
	fail.offline()
end

function check(link)
	if not link.file then
		return nil
	end
	local file = file_in(link, open(link))
	local size = tonumber(file.size)
	return { name = is_text(file.name) and file.name or nil, size = size and size >= 0 and size or nil }
end

function resolve(link)
	if not link.file then
		fail.outdated("a space is not a file")
	end
	local space = open(link)
	local file = file_in(link, space)
	if not is_text(file.versionId) then
		fail.outdated("file version")
	end
	return {
		url = DOWNLOAD .. space.id .. "/" .. file.fileId .. "/" .. file.versionId,
		file_name = is_text(file.name) and file.name or nil,
	}
end

function folder(link)
	if link.file then
		return nil
	end
	local space = open(link)
	local links = {}
	for _, file in space.files do
		if type(file) == "table" and file.isDirectory ~= true and is_text(file.fileId) then
			if text.matches(file.fileId, [[^[A-Za-z0-9_-]+$]]) then
				table.insert(links, SPACES .. "/space/" .. space.name .. "?file=" .. file.fileId)
			end
		end
	end
	return { links = links, package = space.title }
end
