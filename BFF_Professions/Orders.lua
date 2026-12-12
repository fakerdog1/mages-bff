-- Profit, the craft queue, batch orders and the ready notices.
local ADDON, X = ...
local BFF = BFF
local L = BFF.L
local call = X.call

BFF.AddStrings("frFR", {
	["You can't craft in combat."] = "Impossible de fabriquer en combat.",
	["%s is on cooldown for %s."] = "%s est en recharge pendant %s.",
	["Missing for %d x %s: %s."] = "Il manque pour %d x %s : %s.",
	["Open your %s window, then click again: the game crafts only from the open profession window."] = "Ouvrez votre fenêtre de %s puis recliquez : le jeu ne fabrique que depuis la fenêtre de métier ouverte.",
	["Crafting %d x %s."] = "Fabrication de %d x %s.",
	["Order for %s is ready: %d x %s."] = "La commande de %s est prête : %d x %s.",
	["Order for %s is due in %s and not ready: %d x %s."] = "La commande de %s est due dans %s et n'est pas prête : %d x %s.",
	["Order for %s picked up: %d x %s."] = "Commande de %s récupérée : %d x %s.",
	["%s asked for %s: your character %s makes it."] = "%s demande %s : votre personnage %s le fabrique.",
})

X.MAX_ORDERS, X.MAX_COSTS, X.MAX_MISSED = 40, 300, 60

-- ---------------------------------------------------------------------------------------------
-- Material prices and profit
-- Auctionator's public API (guarded: the addon may be missing, old, or have no price for the item).
-- Auctionator.API.v1.GetAuctionPriceByItemID(callerID, itemID) -> copper | nil: confirmed 2026-12-07 from the
-- Auctionator source (fork etkr/Auctionator). callerID is any non-empty string; itemID must be a number or the
-- call raises an error, hence the tonumber and the guarded call. Whether Auctionator has a Forever build is unknown.
local function auctionPrice(item)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	local fn = type(api) == "table" and api.GetAuctionPriceByItemID or nil
	local id = tonumber(item)
	if not fn or not id then return nil end
	local p = call(fn, "BFF_Professions", id)
	return type(p) == "number" and p > 0 and p or nil
end
X.auctionPrice = auctionPrice
-- The price of one piece of a material: what the user typed, else Auctionator's. Returns copper, "typed" | "auction".
function X.matPrice(item)
	if not item then return nil end
	local typed = X.db().cost[item]
	if typed and typed > 0 then return typed, "typed" end
	local p = auctionPrice(item)
	if p then return p, "auction" end
	return nil
end
function X.setMatPrice(item, copper)
	local cost = X.db().cost
	cost[item] = copper
	local n = 0
	for _ in pairs(cost) do n = n + 1 end
	if n > X.MAX_COSTS then
		for id in pairs(cost) do
			if id ~= item then cost[id] = nil n = n - 1 end
			if n <= X.MAX_COSTS then break end
		end
	end
end
-- Material cost of one make; nil when a price is missing.
function X.matCost(e)
	if not e or #e.reagents == 0 then return nil end
	local total = 0
	for _, r in ipairs(e.reagents) do
		local p = X.matPrice(r.id)
		if not p then return nil end
		total = total + p * (r.count or 1)
	end
	return total
end
-- What one piece sells for when we supply everything: the recipe's own price, the shelf price, the stock price
-- of the profession; nil when none is set.
function X.salePrice(e)
	local own = X.db().price[e.key]
	if own and own > 0 then return own end
	local s = e.item and X.db().shelf[e.item]
	if s and s.price and s.price > 0 then return s.price end
	local p = X.price(e.service)
	if (p.mode == "fixed" or p.mode == "fixed_tip") and (p.amount or 0) > 0 then return p.amount end
	return nil
end
-- Profit of one make: sale price of what it makes against the material cost. nil when either is unknown.
function X.profit(e)
	local sale, cost = X.salePrice(e), X.matCost(e)
	if not sale or not cost then return nil end
	return sale * e.makes - cost, cost, sale
end
-- The recipes of a profession with a known margin, best first: { { e, profit, cost, sale } }.
function X.ranked(pid)
	local out = {}
	for _, e in ipairs(X.own(pid)) do
		local profit, cost, sale = X.profit(e)
		if profit then out[#out + 1] = { e = e, profit = profit, cost = cost, sale = sale } end
	end
	table.sort(out, function(a, b) if a.profit ~= b.profit then return a.profit > b.profit end return a.e.name < b.e.name end)
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Batch orders: { id, who, key, qty, deposit, due (epoch seconds), at, made, given, told }
function X.AddOrder(who, key, qty, deposit, dueHours)
	local e = X.recipe(key)
	who = type(who) == "string" and who:gsub("%s+", "") or ""
	if not e or who == "" then return nil end
	local orders = X.db().orders
	while #orders >= X.MAX_ORDERS do table.remove(orders, 1) end
	X.db().orderSeq = (X.db().orderSeq or 0) + 1
	local o = { id = X.db().orderSeq, who = who, key = key, qty = math.max(1, math.min(X.MAX_QTY * 5, math.floor(tonumber(qty) or 1))),
		deposit = math.max(0, tonumber(deposit) or 0), due = dueHours and tonumber(dueHours) and (X.now() + tonumber(dueHours) * 3600) or nil,
		at = X.now(), made = 0, given = 0 }
	orders[#orders + 1] = o
	if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
	return o
end
function X.RemoveOrder(o)
	local orders = X.db().orders
	for i = #orders, 1, -1 do
		if orders[i] == o or orders[i].id == o then table.remove(orders, i) end
	end
	if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
end
-- What is left to pay at pickup: the price of the lot minus the deposit; nil when no price is set.
function X.orderRest(o)
	local e = X.recipe(o.key)
	local sale = e and X.salePrice(e)
	if not sale then return nil end
	return math.max(0, sale * o.qty - (o.deposit or 0))
end
-- The pickup whisper. forced = the user clicked; otherwise it is sent only when opted in (msgOn.profPickup).
function X.TellPickup(o, forced)
	if not forced and not (BFF.db.msgOn.profPickup and BFF.Desk.Auto() >= 2) then return false end
	local e = X.recipe(o.key)
	local lang = o.lang or BFF.Lang()
	local rest = X.orderRest(o)
	local restText = (rest and rest > 0) and ((lang == "fr" and ", reste à payer : " or ", left to pay: ") .. BFF.Pricing.money(rest, lang)) or ""
	BFF.Whisper(o.who, BFF.Fill(BFF.Msg("profPickup", lang), { name = BFF.FirstName(o.who) or o.who,
		service = o.qty .. " x " .. (e and e.name or "?"), rest = restText }))
	o.told = true
	return true
end

-- ---------------------------------------------------------------------------------------------
-- The craft queue: the open orders of every customer and the batch orders, in one list.
--   { who, e, pieces (still to hand over), have (already made), crafts (makes still to do), how, t, line, order }
function X.queue()
	local out, used = {}, {}
	local function stock(e, want)
		if not e.item then return 0 end
		local free = math.max(0, (X.count(e.item) or 0) - (used[e.item] or 0))
		local take = math.min(free, want)
		used[e.item] = (used[e.item] or 0) + take
		return take
	end
	local tickets = BFF.Desk and BFF.Desk.Queue and BFF.Desk.Queue() or {}
	for _, t in ipairs(tickets) do
		if t.stage ~= "done" then
			for _, l in ipairs(t.lines) do
				if l.module == X.MODULE and not l.done then
					local e = l.item and X.recipe(l.item)
					local job = { who = t.short, t = t, line = l, e = e, pieces = X.left(l), how = l.item and X.how(l) or nil, have = 0, crafts = 0 }
					if e then
						job.have = stock(e, job.pieces)
						if job.how == "theirs" then job.have = math.min(job.have, l.made or 0) end
						job.crafts = math.ceil((job.pieces - job.have) / e.makes)
					end
					out[#out + 1] = job
				end
			end
		end
	end
	for _, o in ipairs(X.db().orders) do
		local e = X.recipe(o.key)
		local job = { who = o.who, order = o, e = e, pieces = math.max(0, o.qty - (o.given or 0)), how = "mine", have = 0, crafts = 0, batch = true }
		if e then
			job.have = stock(e, job.pieces)
			job.crafts = math.ceil((job.pieces - job.have) / e.makes)
		end
		out[#out + 1] = job
	end
	return out
end
-- Can `crafts` makes be started? { ok, missing = { { id, name, need, have } }, cooldown = seconds left, can = makes possible }
function X.check(e, crafts)
	local c = { missing = X.missing(e, crafts), cooldown = X.cooldownLeft(e.key), can = X.canMake(e) }
	c.ok = #c.missing == 0 and not c.cooldown
	return c
end
local function shortList(missing)
	local parts = {}
	for _, m in ipairs(missing) do parts[#parts + 1] = (m.need - m.have) .. " " .. tostring(m.name) end
	return table.concat(parts, ", ")
end
X.shortList = shortList
-- Everything the queue still needs against the bags: { { id, name, need, have } } for what is short.
function X.queueNeeds()
	local need, order = {}, {}
	for _, job in ipairs(X.queue()) do
		if job.e and job.crafts > 0 and job.how ~= "theirs" then
			for _, r in ipairs(job.e.reagents) do
				if r.id then
					if not need[r.id] then need[r.id] = { id = r.id, name = r.name or X.itemName(r.id) or "?", need = 0 } order[#order + 1] = r.id end
					need[r.id].need = need[r.id].need + (r.count or 1) * job.crafts
				end
			end
		end
	end
	local out = {}
	for _, id in ipairs(order) do
		local n = need[id]
		n.have = X.count(id) or 0
		if n.have < n.need then out[#out + 1] = n end
	end
	return out
end

-- Starts `crafts` makes. MUST run inside a hardware click (a button's OnClick): the game refuses otherwise.
-- The game crafts only from the open profession window, so that window has to be open on the right profession.
-- Returns true when the craft call was made; false and a reason ("combat", "cooldown", "materials", "window").
function X.Craft(e, crafts)
	crafts = math.max(1, math.floor(tonumber(crafts) or 1))
	if call(InCombatLockdown) then BFF.Print(L["You can't craft in combat."]) return false, "combat" end
	local c = X.check(e, crafts)
	if c.cooldown then BFF.Print(L["%s is on cooldown for %s."]:format(e.name, X.duration(c.cooldown))) return false, "cooldown" end
	if #c.missing > 0 then BFF.Print(L["Missing for %d x %s: %s."]:format(crafts, e.name, shortList(c.missing))) return false, "materials" end
	local C = C_TradeSkillUI
	if X.openProf() ~= e.prof then
		call(C and C.OpenTradeSkill, e.prof) -- opens it where the client allows; the next click crafts
		BFF.Print(L["Open your %s window, then click again: the game crafts only from the open profession window."]:format(X.profTitle(e.prof)))
		return false, "window"
	end
	local done = false
	if C and type(C.CraftRecipe) == "function" and e.id then
		done = pcall(C.CraftRecipe, e.id, crafts)
	end
	if not done and type(DoTradeSkill) == "function" then
		for i = 1, tonumber((call(GetNumTradeSkills))) or 0 do
			if call(GetTradeSkillInfo, i) == e.name then done = pcall(DoTradeSkill, i, crafts) break end
		end
	end
	if not done then return false, "window" end
	BFF.Print(L["Crafting %d x %s."]:format(crafts, e.name))
	return true
end

-- One make finished (our own cast succeeded): the cooldown starts, the order it was for moves on.
function X.crafted(e)
	local hours = X.packs[e.prof] and X.packs[e.prof].cooldown and e.item and X.packs[e.prof].cooldown[e.item]
	local len = e.cdLen or (hours and hours * 3600)
	if len and len > 0 then X.setCooldown(e, X.now() + len) end
	local credited
	for _, job in ipairs(X.queue()) do
		if not credited and job.e == e and job.line and job.how == "theirs" and (job.line.made or 0) < job.pieces then
			job.line.made = (job.line.made or 0) + e.makes
			-- made out of what they handed over: that much of it is used up
			if BFF.Mats and job.t then BFF.Mats.Use(job.t, e.reagents, 1) end
			credited = true
		end
	end
	if not credited then
		for _, o in ipairs(X.db().orders) do
			if not credited and o.key == e.key and (o.made or 0) < o.qty then o.made = (o.made or 0) + e.makes credited = true end
		end
	end
	BFF.Signal("DESK_CHANGED")
end
-- The spell that just succeeded -> our recipe, if it is one.
function X.onCast(unit, _, spellID)
	if unit ~= "player" or not spellID then return end
	local name
	for _, pid in ipairs(X.myProfs()) do
		for _, e in ipairs(X.own(pid)) do
			if e.id == spellID then return X.crafted(e) end
		end
	end
	name = X.spellName(spellID)
	if not name then return end
	for _, pid in ipairs(X.myProfs()) do
		for _, e in ipairs(X.own(pid)) do
			if not e.id and e.name == name then return X.crafted(e) end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Ready notices. Chat lines are opt-in (Messages tab); the notices in our own chat frame are local.
function X.notices()
	if not (BFF.db and BFF.Desk and BFF.Desk.Queue) then return end
	for _, job in ipairs(X.queue()) do
		local e = job.e
		if e and job.pieces > 0 then
			local ready = job.have >= job.pieces
			if job.t and ready and not job.t.profReadyTold and BFF.Desk.Auto() >= 2 then
				local t = job.t
				if t.unit and BFF.db.msgOn.profReadyParty then
					t.profReadyTold = true
					BFF.GroupSay(BFF.Sign("readyParty", BFF.Fill(BFF.Msg("profReadyParty", t.lang), { name = t.short }), t.name, t.lang), t.name)
				elseif not t.unit and BFF.db.msgOn.profReady and t.accepted then
					t.profReadyTold = true
					BFF.Whisper(t.name, BFF.Sign("ready", BFF.Fill(BFF.Msg("profReady", t.lang), { name = t.short, service = X.describe(job.line, t.lang) }), t.name, t.lang))
				end
			end
			local o = job.order
			if o then
				if ready and not o.readySaid then
					o.readySaid = true
					BFF.Print(L["Order for %s is ready: %d x %s."]:format(o.who, o.qty, e.name))
					call(PlaySound, 8959)
					if not o.told then X.TellPickup(o) end
				elseif not ready and o.due and not o.dueSaid and o.due - X.now() < 1800 then
					o.dueSaid = true
					BFF.Print(L["Order for %s is due in %s and not ready: %d x %s."]:format(o.who, X.duration(o.due - X.now()), o.qty, e.name))
				end
			end
		end
	end
end

-- A trade completed with someone who has a batch order: what we handed over is taken off it.
function X.onTradeDone(partner, given)
	local key = BFF.KeyOf(partner)
	if not key then return end
	-- what a ticket of theirs is waiting for is counted there (the module's onTradeGiven), not here
	local t = BFF.Desk and BFF.Desk.FindByUnitName and BFF.Desk.FindByUnitName(partner)
	for _, l in ipairs(t and t.lines or {}) do
		local e = l.module == X.MODULE and not l.done and l.item and X.recipe(l.item)
		if e and e.item and given[e.item] then given[e.item] = math.max(0, given[e.item] - X.left(l)) end
	end
	for _, o in ipairs(X.db().orders) do
		local e = X.recipe(o.key)
		local n = e and e.item and given[e.item]
		if n and n > 0 and BFF.KeyOf(o.who) == key then
			local take = math.min(n, o.qty - (o.given or 0))
			o.given = (o.given or 0) + take
			given[e.item] = n - take
			X.db().done[e.key] = (X.db().done[e.key] or 0) + take
			if o.given >= o.qty then
				BFF.Print(L["Order for %s picked up: %d x %s."]:format(o.who, o.qty, e.name))
				X.RemoveOrder(o)
				return
			end
		end
	end
end

-- Every new request is counted: what sells, what people ask for that is not in the book, and what an alt makes.
function X.countRequest(t)
	local d = X.db()
	for _, l in ipairs(t and t.lines or {}) do
		if l.module == X.MODULE and l.item and not l.counted then
			l.counted = true
			if X.recipe(l.item) then
				d.asked[l.item] = (d.asked[l.item] or 0) + 1
			else
				local label = l.label or (X.entry(l.item) and X.entry(l.item).name) or l.item
				local alt = l.alt or X.altFor(l.item, label)
				local m = d.missed[l.item] or { n = 0 }
				m.n, m.label, m.alt, m.at = m.n + 1, label, alt, X.now()
				d.missed[l.item] = m
				local n, oldest = 0, nil
				for k, v in pairs(d.missed) do
					n = n + 1
					if not oldest or (v.at or 0) < (d.missed[oldest].at or 0) then oldest = k end
				end
				if n > X.MAX_MISSED then d.missed[oldest] = nil end
				if alt then
					BFF.Print(L["%s asked for %s: your character %s makes it."]:format(t.short or "?", label, alt))
					-- opt-in: tell them; only someone who wrote to us, never a stranger from public chat
					if BFF.db.msgOn.profAlt and BFF.Desk.Auto() >= 2 and t.direct and not t.profAltTold then
						t.profAltTold = true
						BFF.Whisper(t.name, BFF.Fill(BFF.Msg("profAlt", t.lang), { name = t.short, service = label }))
					end
				end
			end
		end
	end
end
