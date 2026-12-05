-- mega.nz
--
-- File link:   /file/<handle>#<key>. The key (32 bytes) gives the AES key (first half XOR
--              second half) and the counter start (bytes 17-24); the API call "g" returns
--              size, encrypted attributes (the name) and the URL of the encrypted file.
-- Folder link: /folder/<handle>#<key>. The API call "f" lists every node; each node key is
--              encrypted with the folder key (AES-ECB). A file in a folder is linked as
--              /folder/<handle>#<key>/file/<node>.
-- The file itself is decrypted by Nimbus while it downloads (decrypt in the resolve result).

local API = "https://g.api.mega.co.nz/cs"
local SITE = "https://mega.nz"
local ZERO_IV = string.rep("\0", 16)

-- MEGA's error codes (negative numbers) mapped to failures.
local function api_error(code)
	if code == -9 or code == -11 or code == -16 then
		fail.offline() -- not found, no access, or taken down
	elseif code == -17 or code == -4 then
		fail.wait(60) -- transfer quota used up
	elseif code == -3 or code == -18 or code == -6 then
		fail.unavailable("MEGA is busy (error " .. code .. ")", 5)
	end
	fail.unavailable("MEGA error " .. tostring(code), 30)
end

-- One API command; the decoded answer for it.
local function api(command, folder)
	local target = API .. "?id=" .. tostring(os.time()) .. (folder and ("&n=" .. folder) or "")
	local answer = http.request({ url = target, method = "POST", json = { command } })
	local decoded = answer:json()
	if type(decoded) == "number" then
		api_error(decoded)
	end
	if type(decoded) ~= "table" then
		fail.unexpected_status(answer.status)
	end
	local result = decoded[1]
	if type(result) == "number" then
		api_error(result)
	end
	if type(result) ~= "table" then
		fail.outdated("answer of the MEGA API")
	end
	if type(result.e) == "number" then
		api_error(result.e)
	end
	return result
end

local function decode(value, what)
	local bytes = type(value) == "string" and text.base64_decode(value)
	if not bytes then
		fail.outdated(what)
	end
	return bytes
end

local function xor(a, b)
	local out = {}
	for i = 1, #a do
		out[i] = string.char(bit32.bxor(string.byte(a, i), string.byte(b, i)))
	end
	return table.concat(out)
end

-- AES key and counter start of a 32-byte file key.
local function file_cipher(key)
	if #key ~= 32 then
		fail.outdated("file key")
	end
	return xor(string.sub(key, 1, 16), string.sub(key, 17, 32)), string.sub(key, 17, 24) .. string.rep("\0", 8)
end

-- The file name from the encrypted attributes "MEGA{"n":"name",...}".
local function file_name(attributes, aes_key)
	local data = decode(attributes, "file attributes")
	if #data % 16 ~= 0 then
		return nil
	end
	local plain = crypto.aes_cbc_decrypt(aes_key, ZERO_IV, data)
	local body = string.match(plain, "^MEGA(%b{})")
	local decoded = body and json.decode(body)
	return type(decoded) == "table" and type(decoded.n) == "string" and decoded.n or nil
end

-- Every node of a public folder with its decrypted key; the key of a file has 32 bytes.
local function folder_nodes(link)
	local folder_key = decode(link.folder_key, "folder key")
	local nodes = api({ a = "f", c = 1, r = 1, ca = 1 }, link.folder).f
	if type(nodes) ~= "table" then
		fail.outdated("folder listing")
	end
	local handles = {}
	for _, node in ipairs(nodes) do
		handles[node.h] = true
	end
	local list = {}
	for _, node in ipairs(nodes) do
		-- Keys look like "owner:key/owner:key"; the share's own entry is the one that can be
		-- decrypted with the folder key: its owner is a node of this folder.
		for owner, encrypted in string.gmatch(tostring(node.k), "([%w_-]+):([%w_-]+)") do
			local bytes = handles[owner] and text.base64_decode(encrypted)
			if bytes and #bytes % 16 == 0 then
				node.key = crypto.aes_ecb_decrypt(folder_key, bytes)
				break
			end
		end
		table.insert(list, node)
	end
	return list
end

local function folder_file(link)
	for _, node in ipairs(folder_nodes(link)) do
		if node.h == link.node and node.t == 0 and node.key then
			return node
		end
	end
	fail.offline()
end

local function file_info(link)
	if link.node then
		local node = folder_file(link)
		local aes_key = file_cipher(node.key)
		return { name = file_name(node.a, aes_key), size = node.s }
	end
	local aes_key = file_cipher(decode(link.key, "file key"))
	local result = api({ a = "g", p = link.id, ssl = 1 })
	return { name = file_name(result.at, aes_key), size = result.s }
end

function check(link)
	if link.folder and not link.node then
		return nil
	end
	return file_info(link)
end

function resolve(link, ctx)
	local key, result
	if link.node then
		key = folder_file(link).key
		result = api({ a = "g", g = 1, ssl = 1, n = link.node }, link.folder)
	elseif link.id then
		key = decode(link.key, "file key")
		result = api({ a = "g", g = 1, ssl = 1, p = link.id })
	else
		fail.outdated("a MEGA folder is not a file")
	end
	if type(result.g) ~= "string" then
		fail.unavailable("MEGA gave no download URL", 30)
	end
	local aes_key, iv = file_cipher(key)
	return {
		url = result.g,
		file_name = file_name(result.at, aes_key),
		decrypt = { cipher = "aes-ctr", key = text.base64_encode(aes_key), iv = text.base64_encode(iv) },
		-- The file key ends with the nonce and the MAC of the plain file.
		checksum = "mega:" .. text.hex_encode(aes_key .. string.sub(key, 17, 32)),
	}
end

function folder(link)
	if not link.folder or link.node then
		return nil
	end
	local files = {}
	for _, node in ipairs(folder_nodes(link)) do
		if node.t == 0 then
			table.insert(files, SITE .. "/folder/" .. link.folder .. "#" .. link.folder_key .. "/file/" .. node.h)
		end
	end
	return files
end
