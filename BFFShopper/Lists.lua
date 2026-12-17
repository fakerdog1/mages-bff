-- Shopping lists: what a seller (an enchanter, a crafter) asked you to bring, and how many of each.
-- A list arrives two ways:
--   from a seller who runs BFF: a hidden addon message with the exact items and amounts (format below), so the
--     names come out in YOUR game's language, whatever language the seller plays in;
--   from any seller: a whisper or group line with item links and amounts: "4x[Large Brilliant Shard]",
--     "[Righteous Orb] x2", "2 [Righteous Orb]". A line with no amount at all is not a list: people link items
--     for many reasons.
-- Incoming lists replace the seller's previous message. Keep the buyer's own cart separate.
local ADDON, S = ...
S.PREFIX = "BFFShop"
local MAX_LISTS, MAX_ITEMS, MAX_COUNT, KEEP = 5, 12, 999, 24 * 3600

function S.db()
	if type(BFFShopperDB) ~= "table" then BFFShopperDB = {} end
	local d = BFFShopperDB
	if type(d.lists) ~= "table" then d.lists = {} end
	if d.chat == nil then d.chat = true end
	return d
end
function S.Lists() return S.db().lists end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
	return nil
end
function S.Secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

-- "Anna-Market" and "Anna" are the same seller.
function S.Short(name)
	if type(name) ~= "string" then return "?" end
	local n = Ambiguate and call(Ambiguate, name, "none") or name
	return (type(n) == "string" and n ~= "") and n or name
end
local function keyOf(name) return (S.Short(name):match("^[^%-]+") or S.Short(name)):lower() end
S.KeyOf = keyOf

-- ---- the hidden message from BFF: "L1;<recipe spell ids>;<item id>:<count>,<item id>:<count>"
-- e.g. "L1;20034;14344:4,12811:2". The spell ids only name what the materials are for. Anything else is refused.
function S.ParsePayload(text)
	if type(text) ~= "string" or #text > 255 then return nil end
	local ver, spells, items = text:match("^L(%d+);([%d,]*);([%d:,]+)$")
	if ver ~= "1" then return nil end
	local out, sp = {}, {}
	for id in spells:gmatch("%d+") do
		if #sp < 4 then sp[#sp + 1] = tonumber(id) end
	end
	for id, n in items:gmatch("(%d+):(%d+)") do
		id, n = tonumber(id), tonumber(n)
		if id and n and id > 0 and n > 0 and n <= MAX_COUNT and #out < MAX_ITEMS then out[#out + 1] = { id = id, count = n } end
	end
	if #out == 0 then return nil end
	return out, sp
end

-- ---- a chat line: its item links and the amount written next to each. Returns the items, or nil when the line
-- has no item link with an amount.
function S.ReadChat(msg)
	if type(msg) ~= "string" or not msg:find("|Hitem:", 1, true) then return nil end
	local links = {}
	local function take(whole, id, name)
		links[#links + 1] = { id = tonumber(id), link = whole, name = name }
		return "\1" .. #links .. "\2"
	end
	local plain = msg:gsub("\195\151", "x") -- the "×" sign
	plain = plain:gsub("(|c[^|]*|Hitem:(%d+)[^|]*|h%[(.-)%]|h|r)", take)
	plain = plain:gsub("(|Hitem:(%d+)[^|]*|h%[(.-)%]|h)", take) -- a link without its colour
	if #links == 0 then return nil end
	-- amounts: "[link] x2" first (so its 2 is not read as the amount of the next link), then "2x[link]", "2 [link]"
	local counts = {}
	plain = plain:gsub("(\1%d+\2)%s*[xX]%s*(%d+)", function(tok, n) counts[tok] = counts[tok] or tonumber(n) return tok end)
	plain = plain:gsub("(%d+)%s*[xX]%s*(\1%d+\2)", function(n, tok) counts[tok] = counts[tok] or tonumber(n) return tok end)
	plain:gsub("(%d+)%s+(\1%d+\2)", function(n, tok) counts[tok] = counts[tok] or tonumber(n) end)
	local out, at, counted = {}, {}, false
	for i, l in ipairs(links) do
		local n = counts["\1" .. i .. "\2"]
		counted = counted or n ~= nil
		n = math.min(MAX_COUNT, math.max(1, n or 1))
		if l.id and l.id > 0 then
			if at[l.id] then
				at[l.id].count = math.min(MAX_COUNT, at[l.id].count + n)
			elseif #out < MAX_ITEMS then
				at[l.id] = { id = l.id, count = n, name = l.name, link = l.link }
				out[#out + 1] = at[l.id]
			end
		end
	end
	if not counted or #out == 0 then return nil end
	return out
end

local function sameItems(a, b)
	local function sig(list)
		local p = {}
		for _, it in ipairs(list or {}) do p[#p + 1] = it.id .. ":" .. it.count .. ":" .. (it.bring or it.count) end
		table.sort(p)
		return table.concat(p, ",")
	end
	return sig(a) == sig(b)
end

-- A seller can send the materials again after checkout. If they match the buyer's share,
-- keep the complete receipt instead of putting a shortened list of recipes in front of it.
local function matchesReceipt(list, from, items, spells)
	if not (list and list.ordered and list.cart and not list.incomplete and spells and #spells > 0) then return false end
	if not S.Cart or list.owner ~= S.Cart.Owner(from) or time() - list.at > 1800 then return false end
	local ids, needed = {}, {}
	for _, v in ipairs(list.cart) do ids[v.id] = true end
	for _, id in ipairs(spells) do if not ids[id] then return false end end
	for _, it in ipairs(list.items) do
		if it.bring > 0 then needed[#needed + 1] = { id = it.id, count = it.bring } end
	end
	return sameItems(needed, items)
end

-- A list from this seller. Returns the list and whether it is new (false when it only repeats the one they just
-- sent: BFF sends the chat line and the hidden message together).
function S.Add(from, items, spells, src)
	local lists, key = S.Lists(), keyOf(from)
	if src == "bff" and matchesReceipt(lists[1], from, items, spells) then return lists[1], false end
	local old
	for i, l in ipairs(lists) do
		if not l.cart and l.key == key then old = table.remove(lists, i) break end
	end
	local list = { key = key, from = S.Short(from), items = items, spells = spells or {}, src = src, at = time and time() or 0, got = {} }
	local same = old ~= nil and sameItems(old.items, items)
	if same then
		list.got = old.got or {}
		if #list.spells == 0 then list.spells = old.spells or {} end
		for _, it in ipairs(list.items) do -- keep what each way knew: the names from the links, the recipe from BFF
			for _, o in ipairs(old.items) do
				if o.id == it.id then it.name, it.link = it.name or o.name, it.link or o.link end
			end
		end
	end
	table.insert(lists, 1, list)
	while #lists > MAX_LISTS do table.remove(lists) end
	return list, not same
end

-- Save the full set of recipes, independently of short, partial material messages from a seller.
-- Cart totals can exceed the old 12-material / 4-recipe chat payload.
function S.SaveCart(owner, sender, entries, items, ordered)
	local lists, old = S.Lists()
	for i, l in ipairs(lists) do
		if l.owner == owner and l.cart and not l.ordered then old = table.remove(lists, i) break end
	end
	if #entries == 0 then return end
	local list = { key = keyOf(sender), from = S.Short(sender), owner = owner, src = "cart", ordered = ordered,
		items = items, spells = {}, cart = {}, at = time(), got = {} }
	for i, v in ipairs(entries) do
		list.spells[i] = v.id
		list.cart[i] = { id = v.id, n = v.n, role = v.role, default = v.default, name = v.name, items = v.items, quote = v.quote }
	end
	if old and sameItems(old.items, items) then list.got = old.got or {} end
	table.insert(lists, 1, list)
	while #lists > MAX_LISTS do table.remove(lists) end
	return list
end
function S.Remove(list)
	for i, l in ipairs(S.Lists()) do
		if l == list then table.remove(S.Lists(), i) return true end
	end
	return false
end
function S.Expire(now)
	now = now or (time and time()) or 0
	local lists = S.Lists()
	for i = #lists, 1, -1 do
		if now - (tonumber(lists[i].at) or 0) > KEEP then table.remove(lists, i) end
	end
end

-- ---- items, in this game's language
function S.ItemName(it)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local name = call(get, it.id)
	if type(name) == "string" and name ~= "" then return name end
	if C_Item and C_Item.RequestLoadItemDataByID then call(C_Item.RequestLoadItemDataByID, it.id) end
	return it.name
end
function S.ItemLink(it)
	local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	local _, link = call(get, it.id)
	return (type(link) == "string" and link ~= "") and link or it.link
end
function S.ItemIcon(it)
	local icon = call((C_Item and C_Item.GetItemIconByID) or GetItemIcon, it.id)
	return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end
function S.Have(id)
	local n = call((C_Item and C_Item.GetItemCount) or GetItemCount, id)
	return tonumber(n) or 0
end
-- How many are in the bags, and whether this one is done. Once there were enough it stays done: handing the
-- materials over in a trade empties the bags again, and that is not "still to buy".
function S.State(list, it)
	local have = S.Have(it.id)
	list.got = list.got or {}
	if have >= (it.bring or it.count) then list.got[it.id] = true end
	return have, list.got[it.id] == true
end
function S.Left(list)
	local n = 0
	for _, it in ipairs(list.items or {}) do
		local _, done = S.State(list, it)
		if not done then n = n + 1 end
	end
	return n
end
-- What the list is for: the names of the recipes BFF named, or nil.
function S.Title(list)
	local names = {}
	for i, id in ipairs(list.spells or {}) do
		local name = (C_Spell and C_Spell.GetSpellName and call(C_Spell.GetSpellName, id)) or call(GetSpellInfo, id)
		if list.cart then
			local v = list.cart[i]
			name = (v.n > 1 and v.n .. "x " or "") .. (v.name or name or ("#" .. id))
		end
		if type(name) == "string" and name ~= "" then names[#names + 1] = name end
	end
	return #names > 0 and table.concat(names, list.cart and "\n" or ", ") or nil
end
