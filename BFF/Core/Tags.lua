-- Tags on a customer's card. Some you set by hand (they stick), some follow a rule and are worked out again each
-- time something changes: regular after a few visits, big tipper, guildmate, friend, slow payer.
--   card.tags = { regular = true }   set by hand
--   card.auto = { guildmate = true } set by rule
-- A tag can change the price: guildmates and friends can be served free or with a percentage off.
local ADDON, ns = ...
local L = ns.L
local T = {}
ns.Tags = T

ns.AddStrings("frFR", {
	["Regular"] = "Habitué", ["Big tipper"] = "Gros pourboires", ["Guildmate"] = "Membre de la guilde", ["Friend"] = "Ami",
	["Slow payer"] = "Mauvais payeur", ["Free of charge"] = "Gratuit", ["Pays first"] = "Paie d'abord",
	["by rule"] = "par règle",
})

T.LIST = { "regular", "bigTipper", "guildmate", "friend", "slowPayer", "free", "payFirst" }
T.TITLE = { regular = "Regular", bigTipper = "Big tipper", guildmate = "Guildmate", friend = "Friend", slowPayer = "Slow payer",
	free = "Free of charge", payFirst = "Pays first" }
T.RULED = { regular = true, bigTipper = true, guildmate = true, friend = true, slowPayer = true }
T.COLOR = { regular = "40e659", bigTipper = "ffd100", guildmate = "40c040", friend = "66b3ff", slowPayer = "ff4c4c", free = "cccccc", payFirst = "ff9933" }
function T.Title(tag) return L[T.TITLE[tag] or tag] end

-- db.tagRules = { visits = 3, tip = 5000, off = { bigTipper = true }, deals = { guildmate = { kind = "free" } } }
function T.Rules()
	local r = ns.db.tagRules
	if type(r) ~= "table" then r = {} ns.db.tagRules = r end
	r.visits = math.max(1, math.floor(tonumber(r.visits) or 3))
	r.tip = math.max(1, math.floor(tonumber(r.tip) or 5000)) -- average tip per visit, in copper
	if type(r.off) ~= "table" then r.off = {} end
	if type(r.deals) ~= "table" then r.deals = {} end
	return r
end

local function card(key) return key and ns.db and ns.db.customers[key] or nil end
function T.Hand(key, tag) local c = card(key) return c and c.tags and c.tags[tag] or false end
function T.Auto(key, tag) local c = card(key) return c and c.auto and c.auto[tag] or false end
function T.Has(key, tag) return T.Hand(key, tag) or T.Auto(key, tag) end
-- Every tag of a player, in the order of T.LIST: { { tag = "regular", by = "hand" | "rule" }, ... }.
function T.All(key)
	local out = {}
	for _, tag in ipairs(T.LIST) do
		if T.Hand(key, tag) then out[#out + 1] = { tag = tag, by = "hand" }
		elseif T.Auto(key, tag) then out[#out + 1] = { tag = tag, by = "rule" } end
	end
	return out
end
function T.Text(key, colored)
	local parts = {}
	for _, e in ipairs(T.All(key)) do
		local s = T.Title(e.tag):lower()
		parts[#parts + 1] = colored and ("|cff" .. T.COLOR[e.tag] .. s .. "|r") or s
	end
	return table.concat(parts, ", ")
end

local function isFriend(name)
	if not (C_FriendList and C_FriendList.GetFriendInfo) or type(name) ~= "string" or name == "" then return nil end
	local ok, info = pcall(C_FriendList.GetFriendInfo, name)
	if not ok then return nil end
	return info ~= nil and info ~= false
end

-- Works the rule tags of one card out again. Hand-set tags are never touched.
function T.Recompute(key)
	local c = card(key)
	if not c then return end
	local r, auto = T.Rules(), {}
	local visits = c.visits or 0
	auto.regular = visits >= r.visits or nil
	auto.bigTipper = (visits > 0 and (c.tips or 0) / visits >= r.tip) or nil
	auto.slowPayer = (c.owed or (c.owes or 0) > 0) and true or nil
	local friend = isFriend(c.name)
	if friend ~= nil then c.isFriend = friend or nil end
	auto.friend = c.isFriend or nil
	auto.guildmate = c.inGuild or nil
	for tag in pairs(auto) do
		if r.off[tag] then auto[tag] = nil end
	end
	c.auto = next(auto) and auto or nil
end
function T.RecomputeAll()
	for key in pairs(ns.db.customers) do T.Recompute(key) end
	ns.Signal("DESK_CHANGED")
end

-- A player we can see (in the group, under the mouse): are they in our guild? Remembered on their card, if any.
function T.KeyOfUnit(unit)
	if not (UnitName and unit) then return nil end
	local ok, first, second = pcall(UnitName, unit)
	if not ok or type(first) ~= "string" or first == "" then return nil end
	local key = ns.KeyOf(first)
	if key and not ns.db.customers[key] and type(second) == "string" and second ~= "" then
		local long = ns.KeyOf(first .. " " .. second)
		if long and ns.db.customers[long] then return long end
	end
	return key
end
function T.InMyGuild(unit)
	if not (IsInGuild and IsInGuild()) then return false end
	if UnitIsInMyGuild then
		local ok, yes = pcall(UnitIsInMyGuild, unit)
		if ok then return yes and true or false end
	end
	if GetGuildInfo then
		local ok, theirs = pcall(GetGuildInfo, unit)
		local ok2, mine = pcall(GetGuildInfo, "player")
		if ok and ok2 and theirs and mine then return theirs == mine end
	end
	return nil
end
function T.SeeUnit(unit, key)
	key = key or T.KeyOfUnit(unit)
	local c = card(key)
	if not c then return end
	local ok, exists = pcall(UnitExists, unit)
	if not ok or not exists then return end
	local guild = T.InMyGuild(unit)
	if guild == nil or (c.inGuild or false) == guild then return end
	c.inGuild = guild or nil
	T.Recompute(key)
	return true
end

-- The best price deal among the tags a player has: { kind = "free" } or { kind = "percent", pct = 20 }, or nil.
function T.Deal(key)
	local c = card(key)
	if not c or not (c.tags or c.auto) then return nil end
	local best
	for tag, deal in pairs(T.Rules().deals) do
		if type(deal) == "table" and T.Has(key, tag) then
			if deal.kind == "free" then return deal end
			if deal.kind == "percent" and (tonumber(deal.pct) or 0) > 0 and (not best or deal.pct > best.pct) then best = deal end
		end
	end
	return best
end
-- kind = "free" | "percent" | nil (normal price).
function T.SetDeal(tag, kind, pct)
	local deals = T.Rules().deals
	if kind == "free" then deals[tag] = { kind = "free" }
	elseif kind == "percent" and (tonumber(pct) or 0) > 0 then deals[tag] = { kind = "percent", pct = math.min(100, math.floor(tonumber(pct))) }
	else deals[tag] = nil end
	ns.Signal("DESK_CHANGED")
end

ns.Listen("READY", function()
	T.Rules()
	for key in pairs(ns.db.customers) do T.Recompute(key) end
	-- people in the group are looked at when the group changes
	local busy = false
	ns.Listen("DESK_CHANGED", function()
		if busy or not ns.queue then return end
		busy = true
		for _, t in ipairs(ns.queue.tickets) do
			if t.unit and not t.guildSeen then
				t.guildSeen = true
				pcall(T.SeeUnit, t.unit, t.key)
			end
		end
		busy = false
	end)
end)
