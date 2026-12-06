-- hexload.com: the shared XFileSharing library, plus the JSON answer and the script call that hold
-- the encoded link.

local site = library("xfilesharing").site({
	base = "https://hexload.com",
	name = "Hexload",
	download1_edit = function(page, fields)
		-- Pages that send the form with a script ask for a JSON answer.
		if page:matches([[type: 'POST',\s*url: 'https?://[^/]+/download']]) then
			fields.ajax = "1"
			fields.method_free = "1"
			fields.dataType = "json"
		end
	end,
	link_read = function(page)
		local answer = page:json()
		local encoded = type(answer) == "table" and type(answer.link) == "string" and answer.link
			or page:capture([[(?:start_worker|ldl\.ld)\('(aHR0c[^']*)']])
		return encoded and text.base64_decode(encoded) or nil
	end,
})

check, resolve, login = site.check, site.resolve, site.login
