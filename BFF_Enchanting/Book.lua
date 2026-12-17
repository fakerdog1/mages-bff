-- Shopper's BFF book, over the private BFFShop channel.
-- E1;session;bits;extraIDs[;statOverrides]   D1;session;spell   R1;session;spell;prices;items   X1;session;spell
-- Freeze the bit order for version 1. New recipes travel as explicit IDs. The buyer needs no BFF install.
local ADDON, E = ...
local BFF, B, SL = BFF, E.Browse, BFF.ShopList
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local dict = {
	7418, 7420, 7426, 7428, 7443, 7454, 7457, 7745, 7748, 7766, 7771, 7776,
	7779, 7782, 7786, 7788, 7793, 7857, 7859, 7861, 7863, 7867, 13378, 13380,
	13419, 13421, 13464, 13485, 13501, 13503, 13522, 13529, 13536, 13538, 13607, 13612,
	13617, 13620, 13622, 13626, 13631, 13635, 13637, 13640, 13642, 13644, 13646, 13648,
	13653, 13655, 13657, 13659, 13661, 13663, 13687, 13689, 13693, 13695, 13698, 13700,
	13746, 13794, 13815, 13817, 13822, 13836, 13841, 13846, 13858, 13868, 13882, 13887,
	13890, 13898, 13905, 13915, 13917, 13931, 13933, 13935, 13937, 13939, 13941, 13943,
	13945, 13947, 13948, 20008, 20009, 20010, 20011, 20012, 20013, 20014, 20015, 20016,
	20017, 20020, 20023, 20024, 20025, 20026, 20028, 20029, 20030, 20031, 20032, 20033,
	20034, 20035, 20036, 21931, 22749, 22750, 23799, 23800, 23801, 23802, 23803, 23804,
	25072, 25073, 25074, 25078, 25079, 25080, 25081, 25082, 25083, 25084, 25086, 27837,
	435481, 435903, 463871, 1213616, 1213622, 1213626, 1217189, 1219577, 1219578, 1219579, 1219580, 1219581,
	1219587, 1220623, 1220624, 1231128, 1231139, 1231164, 1232172, 1248458, 1248459, 1248460, 1248497, 1248498,
	1248500, 1248510, 1248511, 1248528, 1248599, 1248607, 1248636, 1248640, 1248645, 1248661, 1248665, 1248668,
	1248757, 1248760, 1248805, 1249019, 1249057, 1249058, 1249059, 1249060, 1249071, 1294054, 1328948,
}
local index, amounts = {}, {}
for i, id in ipairs(dict) do index[id] = i end
for _, data in ipairs(E.CATALOG_NAMES) do amounts[data[3]] = data[2] end

local function pack(list)
	local offered, extra, flags, stats = {}, {}, {}, {}
	for _, r in ipairs(list) do
		local id = r.id
		if id and id > 0 and id <= 99999999 and not offered[id] then
			if not index[id] then extra[#extra + 1] = id end
			-- The profession window has numbers the base catalog lacks, such as 4% run speed.
			if r.amount and r.amount > 0 and r.amount <= 999 and (r.percent or amounts[id] ~= r.amount) then
				stats[#stats + 1] = id .. ":" .. r.amount .. (r.percent and "p" or "")
			end
			offered[id] = r.key
		end
	end
	if not next(offered) then return end
	for i = 1, #dict, 6 do
		local bits = 0
		for j = 0, 5 do
			if offered[dict[i + j]] then bits = bits + 2 ^ j end
		end
		flags[#flags + 1] = alphabet:sub(bits + 1, bits + 1)
	end
	local data = table.concat(flags) .. ";" .. table.concat(extra, ",")
	-- Prioritize the inventory if an unusually large number of stats changed.
	local suffix = ";" .. table.concat(stats, ",")
	if #stats > 0 and #data + #suffix <= 239 then data = data .. suffix end
	return data, offered
end

local sessions, serial = {}, 0
local LIFE, MAX_SESSIONS = 900, 40
function E.ShareBook(name, list, automatic)
	if not (SL and SL.SendPayload and B.Allowed(name) and BFF.Desk.Sells(E.SERVICE)) then return false end
	local data, ids = pack(list or B.Inventory())
	if not data then return false end
	local now, key = GetTime(), B.FullName(name)
	serial = (serial + 1) % 1000000
	local token = ("%d%06d"):format(math.floor(now) % 1000000, serial)
	local message = "E1;" .. token .. ";" .. data
	if not SL.SendPayload(name, message) then return false end
	local total, oldest = 0, nil
	for k, s in pairs(sessions) do
		if now >= s.expires or k == key then sessions[k] = nil
		else
			total = total + 1
			if not oldest or s.expires < sessions[oldest].expires then oldest = k end
		end
	end
	if total >= MAX_SESSIONS then sessions[oldest] = nil end
	sessions[key] = { token = token, ids = ids, expires = now + LIFE, auto = automatic, nextAt = 0, rev = 0, quotes = {} }
	if E.Cart and B.Enabled() then E.Cart.Attach(name, sessions[key]) end
	return true
end

function E.BookSession(name)
	local s = sessions[B.FullName(name)]
	if s and GetTime() < s.expires then return s end
end

-- Numeric prices only. A fee on top of unknown material cost stays a fee, never a fixed total.
local function prices(r, name)
	local ticket, line = name and { key = BFF.KeyOf(name) }, E.line(r.key)
	local pr = BFF.Pricing
	local function field(c)
		return c.mode .. ":" .. math.floor(pr.amount(c))
	end
	if E.opt("twoOffers") then
		local theirs, mine = E.twoWays(line, ticket)
		if theirs then return field(theirs) .. "," .. field(mine) end
	end
	return field(BFF.Desk.PriceOf(line, ticket))
end

-- An incomplete reagent list must never look like the whole shopping list.
local function items(r)
	local out = {}
	if #r.reagents > SL.MAX_ITEMS then return "" end
	for _, m in ipairs(r.reagents) do
		local id, n = tonumber(m.id), tonumber(m.count or 1)
		if not id or id < 1 or id > 99999999 or not n or n < 1 or n > 999 then return "" end
		out[#out + 1] = ("%d:%d"):format(id, n)
	end
	return table.concat(out, ",")
end
function E.BookQuote(r, name)
	return prices(r, name) .. ";" .. items(r)
end

-- /shopper booktest on the enchanter. Use the same book and detail formats, but include
-- every learned enchant, quote without customer discounts, and never open a sharing session.
function BFF.Enchanting.PreviewBook()
	if BFF.off or not BFF.db or not SL then return end
	local data, ids = pack(E.known())
	if not data then return end
	local details, names = {}, {}
	for id, key in pairs(ids) do
		local r = E.recipeOf(key)
		details[id] = { prices = prices(r), items = items(r), hidden = not B.Offered(r) }
		for _, m in ipairs(r.reagents) do if m.id then names[m.id] = m.name end end
	end
	return "E1;0;" .. data, details, names
end

local function receive(prefix, text, channel, sender)
	if BFF.Secret(channel) or BFF.Secret(sender) or channel ~= "WHISPER" or prefix ~= SL.PREFIX then return end
	if BFF.Secret(text) or type(text) ~= "string" or #text > 255 or type(sender) ~= "string" then return end
	if text:sub(1, 3) == "C1;" and E.Cart then E.Cart.Receive(text, sender) return end
	if #text > 32 then return end
	local token, id = text:match("^D1;(%d+);(%d+)$")
	if not token then return end
	id = tonumber(id)
	local s, now = sessions[B.FullName(sender)], GetTime()
	if not s or s.token ~= token or not s.ids[id] or now < s.nextAt or not B.Allowed(sender) then return end
	s.nextAt = now + 0.25
	local r = E.recipeOf(s.ids[id])
	local ref = ";" .. token .. ";" .. id
	if now >= s.expires or not BFF.Desk.Sells(E.SERVICE) or (s.auto and not B.Enabled())
		or not B.Offered(r) or r.id ~= id then
		SL.SendPayload(sender, "X1" .. ref)
		return
	end
	local quote = E.BookQuote(r, sender)
	if SL.SendPayload(sender, "R1" .. ref .. ";" .. quote) then s.quotes[id] = quote end
end

BFF.Listen("READY", function()
	if not (SL and SL.SendPayload) then return end
	local register = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
	if register then pcall(register, SL.PREFIX) end
	BFF.On("CHAT_MSG_ADDON", receive)
end)
