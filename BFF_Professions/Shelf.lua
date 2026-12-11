-- The stock shelf and the trade window: finished goods in the bags with a price each, putting an order in the
-- trade window (whole stacks through the core, split stacks ourselves) and checking what the customer put in.
local ADDON, X = ...
local BFF = BFF
local L = BFF.L
local call = X.call

BFF.AddStrings("frFR", {
	["Trade check for %s: all the materials are in."] = "Vérification de l'échange avec %s : tous les composants y sont.",
	["Trade check for %s: missing %s."] = "Vérification de l'échange avec %s : il manque %s.",
	["not for this order: %s"] = "pas pour cette commande : %s",
	["all the materials are in"] = "tous les composants y sont", ["missing: %s"] = "il manque : %s",
})

-- How this line is sold: "theirs" (customer's materials), "mine" (my materials), "stock" (finished goods).
-- What the customer said wins, then the recipe's own setting, then the profession's price mode.
function X.price(service)
	return (BFF.db and BFF.db.prices and BFF.db.prices[service]) or { mode = "mats_tip" }
end
function X.wayOf(service)
	local mode = X.price(service).mode
	if mode == "mats_tip" or mode == "mats_fee" then return "theirs" end
	if mode == "fixed" or mode == "fixed_tip" then return "stock" end
	return "mine"
end
function X.how(line)
	if line.mats == "customer" then return "theirs" end
	local way = X.db().way[line.item] or X.wayOf(line.service)
	if line.mats == "seller" and way == "theirs" then way = "mine" end
	return way
end
function X.left(line) return math.max(0, (line.qty or 1) - (line.given or 0)) end

-- The shelf: every finished thing of ours in the bags: { e, item, count, price }.
function X.shelf()
	local out, seen = {}, {}
	for _, pid in ipairs(X.myProfs()) do
		for _, e in ipairs(X.own(pid)) do
			if e.item and not seen[e.item] then
				seen[e.item] = true
				local n = X.count(e.item) or 0
				if n > 0 then
					local s = X.db().shelf[e.item]
					out[#out + 1] = { e = e, item = e.item, count = n, price = s and s.price or X.db().price[e.key] }
				end
			end
		end
	end
	table.sort(out, function(a, b) return a.e.name < b.e.name end)
	return out
end
function X.setShelfPrice(item, copper)
	local s = X.db().shelf[item] or {}
	s.price = copper
	X.db().shelf[item] = (s.price or s.sold) and s or nil
end

-- What of the ticket can be handed over now: { { line, e, item, qty } }.
-- Their-materials orders give only what was crafted for them; the others give what the bags hold.
local function ours(t)
	local out = {}
	for _, l in ipairs(BFF.Desk.Open(t)) do
		if l.module == X.MODULE and l.item then out[#out + 1] = l end
	end
	return out
end
X.linesOf = ours
function X.handover(t)
	local out, used = {}, {}
	for _, l in ipairs(ours(t)) do
		local e = X.recipe(l.item)
		if e and e.item then
			local have = math.max(0, (X.count(e.item) or 0) - (used[e.item] or 0))
			local qty = math.min(X.left(l), have)
			if X.how(l) == "theirs" then qty = math.min(qty, l.made or 0) end
			if qty > 0 then
				used[e.item] = (used[e.item] or 0) + qty
				out[#out + 1] = { line = l, e = e, item = e.item, qty = qty }
			end
		end
	end
	return out
end

-- The module's tradeItems hook. The core puts whole stacks in the window: that is right only when everything we
-- hold of the item goes. Otherwise the entry is an empty list (the core then places nothing for it) and
-- X.Place splits the stack to the exact count.
local function wholeStacks(item, qty)
	local stacks = BFF.FindStacks and BFF.FindStacks({ item }) or {}
	local total = 0
	for _, s in ipairs(stacks) do total = total + s.count end
	return total == qty and #stacks or nil
end
function X.tradeItems(t)
	local out = {}
	for _, h in ipairs(X.handover(t)) do
		local n = wholeStacks(h.item, h.qty)
		if n then
			for _ = 1, n do out[#out + 1] = { h.item } end
		else
			out[#out + 1] = {}
		end
	end
	return out
end

local function freeSlot()
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		if not call(GetTradePlayerItemInfo, i) then return i end
	end
	return nil
end
local pickup = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
local splitItem = (C_Container and C_Container.SplitContainerItem) or SplitContainerItem
-- Puts exact counts in the trade window: list = { { item = , qty = } }. One stack every 0.3 s.
function X.PlaceItems(list)
	local ops = {}
	for _, want in ipairs(list) do
		local left = want.qty
		for _, s in ipairs(BFF.FindStacks and BFF.FindStacks({ want.item }) or {}) do
			if left <= 0 then break end
			local n = math.min(left, s.count)
			ops[#ops + 1] = { bag = s.bag, slot = s.slot, n = n, split = n < s.count }
			left = left - n
		end
	end
	local function step()
		local op = table.remove(ops, 1)
		if not op or not (TradeFrame and TradeFrame:IsShown()) then return end
		local slot = freeSlot()
		if not slot then return end
		call(ClearCursor)
		local ok
		if op.split then ok = splitItem and pcall(splitItem, op.bag, op.slot, op.n) else ok = pickup and pcall(pickup, op.bag, op.slot) end
		if ok then pcall(ClickTradeButton, slot) end
		if #ops > 0 then
			if C_Timer and C_Timer.After then C_Timer.After(0.3, step) else step() end
		end
	end
	step()
	return #ops
end
-- The split part of a ticket's order (the whole stacks were left to the core).
function X.Place(t)
	local list = {}
	for _, h in ipairs(X.handover(t)) do
		if not wholeStacks(h.item, h.qty) then list[#list + 1] = { item = h.item, qty = h.qty } end
	end
	return X.PlaceItems(list)
end

-- ---------------------------------------------------------------------------------------------
-- What goes through the trade window, both ways, read by ourselves: tradeIn[itemID] = count the customer offers,
-- tradeOut[itemID] = count we offer.
X.tradeIn, X.tradeOut, X.tradeNames = {}, {}, {}
local function readSide(info, link)
	local out = {}
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local id = X.idFromLink(call(link, i), "item")
		if id then
			local name, _, n = call(info, i)
			out[id] = (out[id] or 0) + (tonumber(n) or 1)
			if type(name) == "string" then X.tradeNames[id] = name end
		end
	end
	return out
end
function X.readTrade()
	X.tradeIn = readSide(GetTradeTargetItemInfo, GetTradeTargetItemLink)
	X.tradeOut = readSide(GetTradePlayerItemInfo, GetTradePlayerItemLink)
end

-- The materials the ticket's their-materials orders still need: { [itemID] = { n = , name = } }.
function X.needs(t)
	local need, any = {}, false
	for _, l in ipairs(t.lines or {}) do
		if l.module == X.MODULE and l.item and not l.done and l.state ~= "unknown" and X.how(l) == "theirs" then
			local e = X.recipe(l.item)
			if e then
				local crafts = math.ceil(math.max(0, X.left(l) - (l.made or 0)) / e.makes)
				for _, r in ipairs(e.reagents) do
					if r.id and crafts > 0 then
						need[r.id] = need[r.id] or { n = 0, name = r.name or X.itemName(r.id) or ("#" .. r.id) }
						need[r.id].n = need[r.id].n + (r.count or 1) * crafts
						any = true
					end
				end
			end
		end
	end
	-- what they handed over in earlier trades and nothing made for them has used yet (the core's Mats.lua)
	for id, n in pairs(t.matsGot or {}) do
		if need[id] then need[id].n = need[id].n - n end
	end
	return need, any
end
-- Compares what the customer put in the trade window with what their order needs.
--   { any = the order needs materials, ok = nothing missing, missing = { { id, name, n } }, wrong = { { id, name, n } } }
function X.tradeCheck(t, incoming)
	incoming = incoming or X.tradeIn
	local need, any = X.needs(t)
	local check = { any = any, missing = {}, wrong = {} }
	for id, w in pairs(need) do
		local short = w.n - (incoming[id] or 0)
		if short > 0 then check.missing[#check.missing + 1] = { id = id, name = w.name, n = short } end
	end
	for id, n in pairs(incoming) do
		if not need[id] then check.wrong[#check.wrong + 1] = { id = id, name = X.tradeNames[id] or X.itemName(id) or ("#" .. id), n = n } end
	end
	local function byName(a, b) return tostring(a.name) < tostring(b.name) end
	table.sort(check.missing, byName)
	table.sort(check.wrong, byName)
	check.ok = #check.missing == 0
	return check
end
local function names(list)
	local parts = {}
	for _, m in ipairs(list) do parts[#parts + 1] = m.n .. " " .. tostring(m.name) end
	return table.concat(parts, ", ")
end
X.names = names
function X.checkText(check)
	local s = check.ok and L["all the materials are in"] or L["missing: %s"]:format(names(check.missing))
	if #check.wrong > 0 then s = s .. "; " .. L["not for this order: %s"]:format(names(check.wrong)) end
	return s
end

local lastSaid
local function onTradeItems()
	X.readTrade()
	local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
	local t = tr and tr.ticket
	if not t then return end
	local check = X.tradeCheck(t)
	if not check.any then return end
	local text = (check.ok and L["Trade check for %s: all the materials are in."]:format(t.short)
		or L["Trade check for %s: missing %s."]:format(t.short, names(check.missing)))
		.. (#check.wrong > 0 and (" " .. L["not for this order: %s"]:format(names(check.wrong))) or "")
	if text ~= lastSaid then
		lastSaid = text
		BFF.Print(text)
	end
	BFF.Signal("DESK_CHANGED")
end

-- While a trade is open: once the user pressed "put the order in" (or at automation level 3), place the split part.
local function watch()
	local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
	if not tr or not (TradeFrame and TradeFrame:IsShown()) then return end
	if tr.ticket and not tr.profPlaced and (tr.filled or BFF.Desk.Auto() >= 3) then
		tr.profPlaced = true
		pcall(X.Place, tr.ticket)
	end
	if C_Timer and C_Timer.After then C_Timer.After(0.5, watch) end
end
function X.onTradeShow()
	X.tradeIn, X.tradeOut, lastSaid = {}, {}, nil
	X.tradePartner = call(UnitName, "NPC")
	if C_Timer and C_Timer.After then C_Timer.After(0.6, watch) end
end
X.onTradeItems = onTradeItems
