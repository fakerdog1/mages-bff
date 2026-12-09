-- Share a setup: prices, switches, messages and options as one line of text another player can paste.
-- The text is "BFF1:" + data in a web-safe base64 + ":" + a checksum. Reading it never runs code: a small parser
-- of our own reads tables, texts, numbers and yes/no, and every field is checked before it is taken.
local ADDON, ns = ...
local Sh = { VERSION = 1, PREFIX = "BFF1:", MAX = 60000 }
ns.Share = Sh

-- ---- serializer: {key value ...}, s<len>:<text>, n<number>;, T, F
local function ser(v, out, depth)
	local t = type(v)
	if t == "table" then
		out[#out + 1] = "{"
		if depth < 6 then
			local keys = {}
			for k in pairs(v) do
				if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = k end
			end
			table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
			for _, k in ipairs(keys) do
				local x = v[k]
				local tx = type(x)
				if tx == "table" or tx == "string" or tx == "number" or tx == "boolean" then
					ser(k, out, depth + 1)
					ser(x, out, depth + 1)
				end
			end
		end
		out[#out + 1] = "}"
	elseif t == "string" then
		out[#out + 1] = "s" .. #v .. ":" .. v
	elseif t == "number" then
		out[#out + 1] = "n" .. tostring(v) .. ";"
	elseif t == "boolean" then
		out[#out + 1] = v and "T" or "F"
	end
end
local function parse(s, i, depth)
	local c = s:sub(i, i)
	if c == "{" then
		if depth > 8 then return nil, "depth" end
		local t, n = {}, 0
		i = i + 1
		while true do
			if i > #s then return nil, "end" end
			if s:sub(i, i) == "}" then return t, i + 1 end
			local k, v
			k, i = parse(s, i, depth + 1)
			if k == nil or type(k) == "table" or type(k) == "boolean" then return nil, "key" end
			v, i = parse(s, i, depth + 1)
			if v == nil then return nil, "value" end
			n = n + 1
			if n > 2000 then return nil, "size" end
			t[k] = v
		end
	elseif c == "s" then
		local len, at = s:match("^(%d+):()", i + 1)
		len = tonumber(len)
		if not len or len > 2000 or at + len - 1 > #s then return nil, "text" end
		return s:sub(at, at + len - 1), at + len
	elseif c == "n" then
		local num, at = s:match("^(%-?%d+%.?%d*);()", i + 1)
		num = tonumber(num)
		if not num then return nil, "number" end
		return num, at
	elseif c == "T" then return true, i + 1
	elseif c == "F" then return false, i + 1 end
	return nil, "token"
end

-- ---- base64 (URL-safe alphabet, no padding: survives chat, forums and Discord)
local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local VAL = {}
for i = 1, 64 do VAL[ABC:sub(i, i)] = i - 1 end
local function b64(s)
	local out = {}
	for i = 1, #s, 3 do
		local a, b, c = s:byte(i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		local q1, q2, q3, q4 = math.floor(n / 262144), math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64
		out[#out + 1] = ABC:sub(q1 + 1, q1 + 1) .. ABC:sub(q2 + 1, q2 + 1) .. (b and ABC:sub(q3 + 1, q3 + 1) or "") .. (c and ABC:sub(q4 + 1, q4 + 1) or "")
	end
	return table.concat(out)
end
local function unb64(s)
	local out = {}
	for i = 1, #s, 4 do
		local chunk = s:sub(i, i + 3)
		local n, len = 0, #chunk
		if len < 2 then return nil end
		for j = 1, 4 do
			local v = VAL[chunk:sub(j, j)]
			if j <= len and not v then return nil end
			n = n * 64 + (v or 0)
		end
		local a, b, c = math.floor(n / 65536), math.floor(n / 256) % 256, n % 256
		out[#out + 1] = string.char(a) .. (len > 2 and string.char(b) or "") .. (len > 3 and string.char(c) or "")
	end
	return table.concat(out)
end
local function checksum(s)
	local a, b = 1, 0
	for i = 1, #s do
		a = (a + s:byte(i)) % 65521
		b = (b + a) % 65521
	end
	return ("%04x%04x"):format(b, a)
end
Sh.Encode, Sh.Decode = b64, unb64

-- ---- what is shared, and the check of every field on the way in
local OPTS = { autoKick = "boolean", autoRaid = "boolean", sound = "boolean", collectFirst = "boolean", kickDelay = "number", noShow = "number" }
local LISTEN = { trade = true, general = true, other = true, say = true, whisper = true, group = true }
local CHANNELS = { trade = true, general = true, say = true, yell = true }

function Sh.Snapshot()
	local db, copy = ns.db, ns.Copy
	local data = { v = Sh.VERSION, prices = copy(db.prices), sell = copy(db.sell), auto = tonumber(db.auto) or 2,
		msg = copy(db.msg), msgOff = copy(db.msgOff), msgOn = copy(db.msgOn), listen = copy(db.listen),
		ad = { channel = db.ad.channel }, rules = { quickFirst = db.rules.quickFirst and true or false, maxWait = tonumber(db.rules.maxWait) or 0 },
		opts = {} }
	for k in pairs(OPTS) do data.opts[k] = db[k] end
	-- the whole setup: what is done on a public request per service, the two pauses, and every preset
	data.approach = copy(db.approach or {})
	data.declineQuiet, data.whisperQuiet = tonumber(db.declineQuiet), tonumber(db.whisperQuiet)
	data.presets = {}
	for i, s in ipairs((ns.Stations and ns.Stations.List()) or {}) do
		data.presets[i] = { name = s.name, sell = copy(s.sell or {}), auto = tonumber(s.auto) or 2, channel = s.channel, bars = copy(s.bars or {}) }
	end
	return data
end
function Sh.Export()
	local out = {}
	ser(Sh.Snapshot(), out, 0)
	local raw = table.concat(out)
	return Sh.PREFIX .. b64(raw) .. ":" .. checksum(raw)
end

local function isId(k) return type(k) == "string" and #k <= 40 and k:match("^[%w_:%.%-]+$") ~= nil end
local function flags(src, max)
	local out, n = {}, 0
	if type(src) ~= "table" then return out end
	for k, v in pairs(src) do
		if isId(k) and type(v) == "boolean" and n < (max or 200) then out[k] = v n = n + 1 end
	end
	return out
end
-- Reads a shared text. Returns the checked data, or nil and a reason ("prefix", "damaged", "version", ...).
function Sh.Read(text)
	if type(text) ~= "string" then return nil, "empty" end
	text = text:gsub("%s+", "")
	if text == "" then return nil, "empty" end
	if #text > Sh.MAX then return nil, "size" end
	if text:sub(1, 3) ~= "BFF" then return nil, "prefix" end
	if text:sub(1, #Sh.PREFIX) ~= Sh.PREFIX then return nil, "version" end
	local body, sum = text:match("^BFF1:([%w%-_]+):(%x+)$")
	if not body then return nil, "damaged" end
	local raw = unb64(body)
	if not raw or checksum(raw) ~= sum:lower() then return nil, "damaged" end
	local data, at = parse(raw, 1, 0)
	if type(data) ~= "table" or at ~= #raw + 1 then return nil, "damaged" end
	if data.v ~= Sh.VERSION then return nil, "version" end

	local modes = {}
	for _, m in ipairs((ns.Pricing and ns.Pricing.MODES) or {}) do modes[m] = true end
	local clean = { prices = {}, sell = flags(data.sell), msg = { en = {}, fr = {} }, msgOff = flags(data.msgOff), msgOn = flags(data.msgOn),
		listen = {}, opts = {}, rules = {} }
	local n = 0
	for id, p in pairs(type(data.prices) == "table" and data.prices or {}) do
		if isId(id) and type(p) == "table" and type(p.mode) == "string" and (modes[p.mode] or not next(modes)) and n < 200 then
			local amount = tonumber(p.amount)
			clean.prices[id] = { mode = p.mode, amount = amount and math.max(0, math.min(99999999, math.floor(amount))) or nil,
				first = p.first == true or nil }
			n = n + 1
		end
	end
	if type(data.msg) == "table" then
		for _, lang in ipairs({ "en", "fr" }) do
			local count = 0
			for key, line in pairs(type(data.msg[lang]) == "table" and data.msg[lang] or {}) do
				if isId(key) and type(line) == "string" and #line <= 255 and count < 200 then
					clean.msg[lang][key] = line:gsub("[%c|]", "") -- no colour codes or links in what customers will read
					count = count + 1
				end
			end
		end
	end
	for k, v in pairs(type(data.listen) == "table" and data.listen or {}) do
		if LISTEN[k] and type(v) == "boolean" then clean.listen[k] = v end
	end
	for k, v in pairs(type(data.opts) == "table" and data.opts or {}) do
		if OPTS[k] and type(v) == OPTS[k] then clean.opts[k] = v end
	end
	if clean.opts.kickDelay then clean.opts.kickDelay = math.max(5, math.min(600, math.floor(clean.opts.kickDelay))) end
	if clean.opts.noShow then clean.opts.noShow = math.max(30, math.min(3600, math.floor(clean.opts.noShow))) end
	local auto = tonumber(data.auto)
	clean.auto = auto and math.max(1, math.min(3, math.floor(auto))) or nil
	if type(data.ad) == "table" and CHANNELS[data.ad.channel] then clean.channel = data.ad.channel end
	local HOW = { whisper = true, invite = true, nothing = true }
	clean.approach, n = {}, 0
	for id, how in pairs(type(data.approach) == "table" and data.approach or {}) do
		if isId(id) and HOW[how] and n < 200 then clean.approach[id] = how n = n + 1 end
	end
	for _, k in ipairs({ "declineQuiet", "whisperQuiet" }) do
		local v = tonumber(data[k])
		if v then clean[k] = math.max(0, math.min(3600, math.floor(v))) end
	end
	clean.presets = {}
	for i = 1, 12 do
		local p = type(data.presets) == "table" and data.presets[i]
		if type(p) == "table" and type(p.name) == "string" then
			local name = p.name:gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 30)
			local level = tonumber(p.auto)
			if name ~= "" then
				clean.presets[#clean.presets + 1] = { name = name, sell = flags(p.sell), bars = flags(p.bars, 10),
					auto = level and math.max(1, math.min(3, math.floor(level))) or 2, channel = CHANNELS[p.channel] and p.channel or "trade" }
			end
		end
	end
	if type(data.rules) == "table" then
		if type(data.rules.quickFirst) == "boolean" then clean.rules.quickFirst = data.rules.quickFirst end
		local wait = tonumber(data.rules.maxWait)
		if wait then clean.rules.maxWait = math.max(0, math.min(3600, math.floor(wait))) end
	end
	return clean
end

-- Reads and applies. Returns true and a count of what was taken, or false and a reason.
function Sh.Import(text)
	local data, why = Sh.Read(text)
	if not data then
		if ns.Log then ns.Log("error", "import: " .. tostring(why)) end
		return false, why
	end
	local db, count = ns.db, { prices = 0, messages = 0, presets = 0 }
	db.approach = {}
	for id, how in pairs(data.approach) do db.approach[id] = how end
	if data.declineQuiet then db.declineQuiet = data.declineQuiet end
	if data.whisperQuiet then db.whisperQuiet = data.whisperQuiet end
	-- their presets: one of the same name is replaced, the others are added while there is room
	if ns.Stations then
		local mine = ns.Stations.List()
		for _, p in ipairs(data.presets) do
			local at
			for i, s in ipairs(mine) do if s.name == p.name then at = i end end
			if at then mine[at] = p count.presets = count.presets + 1
			elseif #mine < ns.Stations.MAX then mine[#mine + 1] = p count.presets = count.presets + 1 end
		end
		ns.Signal("STATIONS_CHANGED")
	end
	for id, p in pairs(data.prices) do db.prices[id] = p count.prices = count.prices + 1 end
	for id, on in pairs(data.sell) do db.sell[id] = on end
	for _, lang in ipairs({ "en", "fr" }) do
		db.msg[lang] = db.msg[lang] or {}
		for key, line in pairs(data.msg[lang]) do db.msg[lang][key] = line count.messages = count.messages + 1 end
	end
	db.msgOff, db.msgOn = {}, {}
	for k, v in pairs(data.msgOff) do if v then db.msgOff[k] = true end end
	for k, v in pairs(data.msgOn) do if v then db.msgOn[k] = true end end
	for k, v in pairs(data.listen) do db.listen[k] = v end
	for k, v in pairs(data.opts) do db[k] = v end
	if data.auto then db.auto = data.auto end
	if data.channel then db.ad.channel = data.channel end
	if data.rules.quickFirst ~= nil then db.rules.quickFirst = data.rules.quickFirst or nil end
	if data.rules.maxWait then db.rules.maxWait = data.rules.maxWait > 0 and data.rules.maxWait or nil end
	if ns.queue and ns.queue.setRules then ns.queue:setRules(db.rules) end
	ns.Signal("DESK_CHANGED")
	return true, count
end
