-- Water and food beyond one trade: orders larger than the trade window, the conjure plan (casts, mana, bag room),
-- a gift for a big tip, free supply for the guild or raid with a share per person, and the logout warning.
-- Loaded before Module.lua, which plugs these into the module; everything here is called at run time only.
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["%d of %d given"] = "%d sur %d donnés",
	["gift"] = "cadeau",
	["share used"] = "part épuisée",
	["Gift: %d %s for %s"] = "Cadeau : %d %s pour %s",
	["Gift for %s: %d stacks of %s (tip %s)."] = "Cadeau pour %s : %d piles de %s (pourboire %s).",
	["No gift for %s: not in your group any more."] = "Pas de cadeau pour %s : n'est plus dans votre groupe.",
	["Drink first: %d mana, the next cast needs %d"] = "Buvez d'abord : %d de mana, le prochain sort en demande %d",
	["Wait for mana: %d, the next cast needs %d"] = "Attendez le mana : %d, le prochain sort en demande %d",
	["Bags are full: no room to conjure"] = "Sacs pleins : pas de place pour invoquer",
	["Conjure plan"] = "Plan d'invocation",
	["Nothing to conjure: orders and stock are covered."] = "Rien à invoquer : commandes et stock sont couverts.",
	["%s: %d casts (%d ordered, %d for stock, %d in bags)"] = "%s : %d sorts (%d commandés, %d pour le stock, %d dans les sacs)",
	["Mana: %d needed, %d available"] = "Mana : %d nécessaires, %d disponibles",
	["Mana needed: %d"] = "Mana nécessaire : %d",
	["drink first"] = "buvez d'abord",
	["Bag room: %d free slots for %d casts"] = "Place : %d emplacements libres pour %d sorts",
	["not enough room"] = "pas assez de place",
	["Supply options"] = "Options de ravitaillement",
	["Raid supply: free for my guild and raid"] = "Ravitaillement de raid : gratuit pour ma guilde et mon raid",
	["Water and food cost nothing for members of your guild or raid who are in your group. Each player gets the share below per session, so one player cannot empty you."] = "L'eau et la nourriture sont gratuites pour les membres de votre guilde ou de votre raid présents dans votre groupe. Chaque joueur a droit à la part ci-dessous par session, pour qu'un seul joueur ne vous vide pas.",
	["Share: %d stacks each"] = "Part : %d piles chacun",
	["Gift for a big tip"] = "Cadeau pour un gros pourboire",
	["A customer in your group who tips this much or more gets extra stacks, in the same trade when the addon fills trades for you, in the next one otherwise."] = "Un client de votre groupe qui donne ce pourboire ou plus reçoit des piles en plus, dans le même échange si l'addon remplit les échanges, sinon dans le suivant.",
	["Tip from %s"] = "Pourboire dès %s",
	["Gift: %d stacks"] = "Cadeau : %d piles",
	["Warn me when I log out holding conjured stock"] = "M'avertir si je me déconnecte avec du stock invoqué",
	["Conjured water and food disappear after 15 minutes logged out."] = "L'eau et la nourriture invoquées disparaissent après 15 minutes hors ligne.",
	["Say it in party chat: share reached, how to hand over a lockbox"] = "Le dire en groupe : part atteinte, comment donner un coffre",
	["Off by default. Short lines in party or raid chat, at most one per player every two minutes."] = "Désactivé par défaut. Lignes courtes en groupe ou en raid, une par joueur toutes les deux minutes au plus.",
	["Click for more, right-click for fewer."] = "Clic pour plus, clic droit pour moins.",
	["You hold %d stacks of conjured water and food: they disappear if you stay logged out for more than 15 minutes."] = "Vous avez %d piles d'eau et de nourriture invoquées : elles disparaissent si vous restez déconnecté plus de 15 minutes.",
})

-- Party lines of this module (opt-in: BFF.db.msgOn.raidLimitParty / lockboxParty). {n} = stacks.
local MSG = {
	en = { raidLimitParty = "sorry {name}, that's your share for now, saving some for the others",
		raidShareParty = "{name}: {n} stacks each for now so everyone gets some",
		lockboxParty = "{name}, put the box in the bottom trade slot (it stays yours), I'll open it there" },
	fr = { raidLimitParty = "désolé {name}, c'est ta part pour l'instant, j'en garde pour les autres",
		raidShareParty = "{name} : {n} piles chacun pour l'instant, pour que tout le monde en ait",
		lockboxParty = "{name}, mets le coffre dans la case du bas de l'échange (il reste à toi), je l'ouvre là" },
}
for lang, list in pairs(MSG) do
	local to = BFF.MSG_DEFAULTS and BFF.MSG_DEFAULTS[lang]
	for key, text in pairs(to and list or {}) do
		if to[key] == nil then to[key] = text end
	end
end

M.TRADE_SLOTS = 6 -- stacks that fit in one trade
M.MAX_ORDER = 60  -- the largest order we take in one go, in stacks
M.SUPPLY = {
	water = { items = "WATER_ITEMS", spells = "CONJURE_WATER", keep = "keepWater", label = "Water" },
	food = { items = "FOOD_ITEMS", spells = "CONJURE_FOOD", keep = "keepFood", label = "Food" },
}
local KINDS = { "water", "food" }
local KEEP = { keepWater = 2, keepFood = 1 }
local ITEM_KIND = {}
for _, id in ipairs(M.WATER_ITEMS) do ITEM_KIND[id] = "water" end
for _, id in ipairs(M.FOOD_ITEMS) do ITEM_KIND[id] = "food" end
M.ITEM_KIND = ITEM_KIND

-- Settings of this file, in BFF.db.mage. Everything that talks or gives things away is off until switched on.
local DEFAULTS = { gift = { on = false, threshold = 10000, stacks = 2 }, raid = { on = false, perPerson = 2 }, logoutWarn = true }
function M.cfg()
	local db = BFF.db
	if not db then return DEFAULTS end
	db.mage = type(db.mage) == "table" and db.mage or {}
	local c = db.mage
	for k, v in pairs(DEFAULTS) do
		if type(v) == "table" then
			c[k] = type(c[k]) == "table" and c[k] or {}
			for k2, v2 in pairs(v) do
				if c[k][k2] == nil then c[k][k2] = v2 end
			end
		elseif c[k] == nil then
			c[k] = v
		end
	end
	return c
end
function M.keep(key)
	local own = BFF.db and BFF.db.mage and BFF.db.mage[key]
	return tonumber(own) or KEEP[key]
end

local function now() return GetTime and GetTime() or 0 end
local function later(delay, fn)
	if C_Timer and C_Timer.After then C_Timer.After(delay, fn) else fn() end
end

-- The ticket a line belongs to (the core hands verdict and priceOf the line alone).
function M.ownerOf(line)
	local q = BFF.queue
	for _, t in ipairs(q and q.tickets or {}) do
		for _, l in ipairs(t.lines) do
			if l == line then return t end
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- Orders larger than one trade. line.qty = everything ordered, line.given = stacks handed over so far.
function M.left(l) return math.max(0, (l.qty or 1) - (l.given or 0)) end
-- Shown with a count: an order too large for one trade, or one that was handed over in part.
function M.isBulk(l) return (l.qty or 1) > M.TRADE_SLOTS or ((l.given or 0) > 0 and not l.done) end
-- " (6 of 20 given)" for a large order, in the customer's language or ours.
function M.progress(l, lang)
	if not M.isBulk(l) or (l.given or 0) == 0 or l.done then return "" end
	local tpl = lang == "fr" and "%d sur %d donnés" or (lang == "en" and "%d of %d given" or L["%d of %d given"])
	return " (" .. tpl:format(l.given or 0, l.qty or 1) .. ")"
end

-- What goes into the next trade with this ticket: { { line = , n = stacks } }, six stacks at most in all.
function M.batch(t)
	local out, room = {}, M.TRADE_SLOTS
	for _, l in ipairs(BFF.Desk.Open(t)) do
		if M.SUPPLY[l.service] and room > 0 then
			local n = math.min(M.left(l), room)
			if n > 0 then
				out[#out + 1] = { line = l, n = n }
				room = room - n
			end
		end
	end
	return out
end

-- Our stacks lying in the open trade window, per kind. Kept from the last look for when the trade has closed.
function M.windowSlots()
	local out = { water = 0, food = 0 }
	if not (GetTradePlayerItemLink and TradeFrame and TradeFrame:IsShown()) then return out end
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local ok, link = pcall(GetTradePlayerItemLink, i)
		local kind = ok and type(link) == "string" and ITEM_KIND[tonumber(link:match("item:(%d+)")) or 0]
		if kind then out[kind] = out[kind] + 1 end
	end
	return out
end
local function lookAtTrade()
	if not (TradeFrame and TradeFrame:IsShown()) then return end
	local s = M.windowSlots()
	s.at = now()
	M.lastSlots = s
end

function M.customerLevel(t)
	if t.level then return t.level end
	if t.unit and UnitLevel then
		local ok, lvl = pcall(UnitLevel, t.unit)
		if ok and type(lvl) == "number" and lvl > 0 then return lvl end
	end
	return nil
end

-- One list of acceptable item IDs per stack, line by line. The core's trade filler skips the first l.handed entries
-- of a line (the stacks given in earlier trades), so a line answers with those plus what this trade can take; the
-- window itself stops at six stacks.
function M.tradeItems(t)
	local level, out = M.customerLevel(t), {}
	for _, l in ipairs(BFF.Desk.Open(t)) do
		local s = M.SUPPLY[l.service]
		if s then
			local ids = M.usableItems(M[s.items], level)
			for _ = 1, (l.handed or 0) + math.min(M.left(l), M.TRADE_SLOTS) do out[#out + 1] = ids end
		end
	end
	return out
end

local used = {} -- this session: player key -> free stacks they got under raid supply
M.raidUsed = used

-- A trade completed: given = { [itemID] = count }. Stacks are counted line by line: a line stays open until all
-- of its stacks are given, whether that takes one trade or four.
function M.onTradeGiven(t, given)
	local items, stacks = {}, {}
	for id, n in pairs(given or {}) do
		if ITEM_KIND[id] then items[ITEM_KIND[id]] = (items[ITEM_KIND[id]] or 0) + n end
	end
	local seen = M.lastSlots
	M.lastSlots = nil
	for kind, n in pairs(items) do
		local slots = seen and seen.at and now() - seen.at < 10 and seen[kind] or 0
		stacks[kind] = slots > 0 and slots or math.max(1, math.ceil(n / M.STACK_SIZE))
	end
	for _, l in ipairs(t.lines) do
		local n = stacks[l.service]
		if n and n > 0 and not l.done then
			local take = math.min(n, M.left(l))
			l.given = (l.given or 0) + take
			l.handed = l.given -- the core's own count of the same thing (Trade.lua)
			l.done = l.given >= (l.qty or 1) or nil
			l.provisional = nil
			stacks[l.service] = n - take
			if l.raidFree then used[t.key] = (used[t.key] or 0) + take end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Mana and bag room

-- The mana cost of a spell, or nil when the game does not say.
function M.spellCost(id)
	local fns = { C_Spell and C_Spell.GetSpellPowerCost, GetSpellPowerCost }
	for i = 1, 2 do
		local fn = fns[i]
		if fn and id then
			local ok, costs = pcall(fn, id)
			if ok and type(costs) == "table" then
				local first
				for _, c in ipairs(costs) do
					if type(c) == "table" and tonumber(c.cost) then
						if c.type == 0 or c.name == "MANA" then return tonumber(c.cost) end
						first = first or tonumber(c.cost)
					end
				end
				if first then return first end
			end
		end
	end
	return nil
end
function M.mana()
	if not UnitPower then return nil end
	local ok, have = pcall(UnitPower, "player", 0)
	local ok2, max = pcall(UnitPowerMax or UnitPower, "player", 0)
	return ok and tonumber(have) or nil, ok2 and tonumber(max) or nil
end
-- Free bag slots, or nil when the game does not say.
function M.freeSlots()
	local fn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
	if not fn then return nil end
	local total = 0
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		local ok, n = pcall(fn, bag)
		if ok and tonumber(n) then total = total + n end
	end
	return total
end

local function itemIcon(id)
	local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local ok, icon = pcall(function() return fn and fn(id) end)
	return ok and icon or "Interface\\Icons\\INV_Drink_07"
end

-- What stands in the way of casting this conjure spell right now: an action (drink, wait, bags full) or nil.
-- kind = "item" is a use-item action: itemUse = "item:ID" for a secure button of type "item".
function M.castBlock(spellID)
	if M.freeSlots() == 0 then
		return { kind = "idle", blocked = true, bagsFull = true, icon = "Interface\\Icons\\INV_Misc_Bag_08", text = L["Bags are full: no room to conjure"] }
	end
	local cost, have = M.spellCost(spellID), M.mana()
	if not (cost and have) or have >= cost then return nil end
	local own = BFF.FindStacks(M.usableItems(M.WATER_ITEMS, M.player().level))[1]
	if own then
		return { kind = "item", itemUse = "item:" .. own.id, drink = true, icon = itemIcon(own.id),
			text = L["Drink first: %d mana, the next cast needs %d"]:format(have, cost) }
	end
	return { kind = "idle", blocked = true, drink = true, icon = "Interface\\Icons\\Spell_Nature_Sleep",
		text = L["Wait for mana: %d, the next cast needs %d"]:format(have, cost) }
end

-- The conjure plan for the open orders plus the stock we keep:
--   { kinds = { water = { orders, keep, have, casts, cost, spell } , food = ... }, casts, mana (needed, nil when
--     unknown), manaHave, manaMax, free (bag slots, nil when unknown), drink (the next cast cannot be paid),
--     short (mana is not enough for all of it), noRoom (fewer free slots than casts), next = "water" | "food" }
-- One cast is counted as one stack, as everywhere in this module.
function M.plan()
	local p, D = M.player(), BFF.Desk
	local plan = { kinds = {}, casts = 0, mana = 0 }
	local orders = { water = 0, food = 0 }
	for _, t in ipairs(BFF.queue and D.Queue() or {}) do
		for _, l in ipairs(D.Open(t)) do
			if orders[l.service] then orders[l.service] = orders[l.service] + M.left(l) end
		end
	end
	for _, kind in ipairs(KINDS) do
		local s = M.SUPPLY[kind]
		local list = M[s.spells]
		local rank = M.conjureRank(list, p)
		if rank then
			local k = { orders = orders[kind], keep = D.Sells(kind) and M.keep(s.keep) or 0, have = #BFF.FindStacks(M[s.items]),
				spell = list[rank], cost = M.spellCost(list[rank]) }
			k.casts = math.max(0, k.orders + k.keep - k.have)
			plan.kinds[kind] = k
			plan.casts = plan.casts + k.casts
			if k.casts > 0 then
				plan.next = plan.next or kind
				if k.cost and plan.mana then plan.mana = plan.mana + k.casts * k.cost else plan.mana = nil end
			end
		end
	end
	plan.manaHave, plan.manaMax = M.mana()
	plan.free = M.freeSlots()
	local nextCost = plan.next and plan.kinds[plan.next].cost
	plan.drink = (nextCost and plan.manaHave and plan.manaHave < nextCost) and true or false
	plan.short = (plan.mana and plan.manaHave and plan.manaHave < plan.mana) and true or false
	plan.noRoom = (plan.free and plan.free < plan.casts) and true or false
	return plan
end

-- The plan as a few lines for the Mage tab.
function M.planLines()
	local plan, out = M.plan(), {}
	if plan.casts == 0 then return { L["Nothing to conjure: orders and stock are covered."] }, plan end
	for _, kind in ipairs(KINDS) do
		local k = plan.kinds[kind]
		if k and k.casts > 0 then
			out[#out + 1] = L["%s: %d casts (%d ordered, %d for stock, %d in bags)"]:format(L[M.SUPPLY[kind].label], k.casts, k.orders, k.keep, k.have)
		end
	end
	local red = function(text) return "  |cffff4c4c" .. text .. "|r" end
	if plan.mana and plan.manaHave then
		out[#out + 1] = L["Mana: %d needed, %d available"]:format(plan.mana, plan.manaHave) .. ((plan.drink or plan.short) and red(L["drink first"]) or "")
	elseif plan.mana then
		out[#out + 1] = L["Mana needed: %d"]:format(plan.mana)
	end
	if plan.free then
		out[#out + 1] = L["Bag room: %d free slots for %d casts"]:format(plan.free, plan.casts) .. (plan.noRoom and red(L["not enough room"]) or "")
	end
	return out, plan
end

-- ---------------------------------------------------------------------------------------------
-- Raid supply: free water and food for guild and raid members in our group, a share per person per session.
function M.isMember(t)
	local unit = t and BFF.Group.UnitFor(t.key)
	if not unit then return false end
	if UnitInRaid then
		local ok, index = pcall(UnitInRaid, unit)
		if ok and index then return true end
	end
	if UnitIsInMyGuild and (not IsInGuild or IsInGuild()) then
		local ok, mine = pcall(UnitIsInMyGuild, unit)
		if ok and mine then return true end
	end
	return false
end

-- The core keeps the price quoted when a customer was accepted (line.quoted); a line that became free after that
-- (a guild member who joined the group, a gift) gets its quote replaced.
function M.freeQuote(line)
	line.quoted = { item = line.item, gratis = true, cfg = { mode = "free", service = line.service } }
end

-- Called when a supply line is judged. Marks it free for a member, trims it to what is left of their share, and
-- returns "allowance" when the share is used up (the line is then refused and taken off the order).
function M.raidJudge(line)
	if not M.SUPPLY[line.service] or line.gift then return nil end
	local c = M.cfg().raid
	local t = c.on and M.ownerOf(line)
	if not t or not M.isMember(t) then
		if not c.on and line.raidFree then
			line.raidFree, line.refused = nil, nil
			if line.quoted and line.quoted.gratis then line.quoted = nil end
		end
		return nil
	end
	line.raidFree = true
	M.freeQuote(line)
	local room = (tonumber(c.perPerson) or 2) - (used[t.key] or 0)
	for _, l in ipairs(t.lines) do
		if l == line then break end
		if l.raidFree and not l.done and not l.refused then room = room - M.left(l) end
	end
	if room <= 0 then
		line.refused = true
		return "allowance"
	end
	line.refused = nil
	if M.left(line) > room then
		line.qty, line.capped = (line.given or 0) + room, room
	end
	return nil
end

local said = {}
local function partyLine(t, key, vars)
	if not (BFF.db and BFF.db.msgOn and BFF.db.msgOn.raidLimitParty) or BFF.Desk.Auto() < 2 then return end
	if now() - (said[t.key] or -1000) < 120 then return end
	said[t.key] = now()
	vars = vars or {}
	vars.name = t.short
	BFF.GroupSay(BFF.Fill(BFF.Msg(key, t.lang), vars))
end
M.partyLine = partyLine

-- Refused lines leave the order (with the opt-in party line); an order with nothing left is closed.
local sweeping
local function raidSweep()
	if sweeping or not BFF.queue then return end
	sweeping = true
	local tickets = {}
	for i, t in ipairs(BFF.queue.tickets) do tickets[i] = t end
	for _, t in ipairs(tickets) do
		local removed = false
		for i = #t.lines, 1, -1 do
			local l = t.lines[i]
			if l.refused and not l.done then
				table.remove(t.lines, i)
				removed = true
				partyLine(t, "raidLimitParty")
			elseif l.capped and not l.capSaid then
				l.capSaid = true
				partyLine(t, "raidShareParty", { n = l.capped })
			end
		end
		if removed then
			if #t.lines == 0 then BFF.Desk.Dismiss(t) else BFF.Desk.Advance(t) end
		end
	end
	sweeping = false
end

-- ---------------------------------------------------------------------------------------------
-- A gift for a big tip: extra stacks as a free line on the customer's order.
local gifted = {} -- this session: key -> when (one gift per customer every ten minutes)
local seenEntries = setmetatable({}, { __mode = "k" })

local function giftKind(t)
	local p, pick = M.player(), nil
	for _, l in ipairs(t and t.lines or {}) do
		if M.SUPPLY[l.service] and not l.gift then pick = l.service end
	end
	for _, kind in ipairs({ pick or "water", "water", "food" }) do
		if BFF.Desk.Sells(kind) and M.conjureRank(M[M.SUPPLY[kind].spells], p) then return kind end
	end
	return nil
end

-- Puts the gift on the order of a player in our group. provisional = the tip is still only shown in the trade
-- window. Returns the line, or nil when no gift is due.
function M.giveGift(key, name, tip, provisional)
	local c = M.cfg().gift
	if not c.on or not key then return nil end
	for k, at in pairs(gifted) do
		if now() - at > 600 then gifted[k] = nil end
	end
	if gifted[key] then return nil end
	local D = BFF.Desk
	local t = D.FindAny(key)
	local short = (t and t.short) or BFF.FirstName(name or key)
	if not BFF.Group.UnitFor(key) then
		if not provisional then BFF.Print(L["No gift for %s: not in your group any more."]:format(short)) end
		return nil
	end
	local kind = giftKind(t)
	if not kind then return nil end
	local stacks = math.max(1, math.min(M.TRADE_SLOTS, tonumber(c.stacks) or 2))
	local line = { service = kind, qty = stacks, module = "mage", gift = true, state = "ready", provisional = provisional or nil }
	M.freeQuote(line)
	gifted[key] = now()
	if t and t.stage ~= "done" and t.stage ~= "lead" then
		t.lines[#t.lines + 1] = line
	else
		-- served already (the tip came after): a new order for the gift alone, opened without a word
		t = D.AddLine((t and t.name) or name or key, line)
		t.accepted, t.whispered, t.told, t.source = true, true, { invite = true }, "gift"
		if t.stage == "lead" then BFF.queue:setStage(t, "coming", now()) end
	end
	BFF.Print(L["Gift for %s: %d stacks of %s (tip %s)."]:format(short, stacks, L[M.SUPPLY[kind].label]:lower(), BFF.Coins(tip or 0)))
	later(0.1, function() D.Advance(t) end)
	return line, t
end

local function onLedger()
	local e = BFF.db and BFF.db.ledger and BFF.db.ledger[1]
	if not e or seenEntries[e] then return end
	seenEntries[e] = true
	local c = M.cfg().gift
	if not c.on or (e.tip or 0) < (tonumber(c.threshold) or 10000) then return end
	-- the gift promised while the money was still in the window is now earned
	local t = BFF.Desk.FindAny(e.key)
	for _, l in ipairs(t and t.lines or {}) do
		if l.gift and l.provisional then l.provisional = nil return end
	end
	M.giveGift(e.key, e.name, e.tip)
end

-- The money they put in the open trade window already holds the tip: the gift goes into this very trade.
local function onTradeMoney()
	local tr = BFF.Trade and BFF.Trade.Current()
	local c = M.cfg().gift
	if not (c.on and tr and tr.ticket and not tr.giftLine and GetTargetTradeMoney) then return end
	local ok, offered = pcall(GetTargetTradeMoney)
	if not ok or type(offered) ~= "number" then return end
	local tip = offered - BFF.Desk.Owes(tr.ticket)
	if tip < (tonumber(c.threshold) or 10000) then return end
	local line, t = M.giveGift(tr.ticket.key, tr.ticket.name, tip, true)
	if not line then return end
	tr.giftLine, tr.giftTicket = line, t
	-- when the addon fills trades, the gift goes into this very trade; otherwise it waits for the next one
	if BFF.Desk.Auto() >= 3 then
		later(0.2, function()
			if BFF.Trade.Current() ~= tr then return end
			local ids, list = M.usableItems(M[M.SUPPLY[line.service].items], M.customerLevel(t)), {}
			for i = 1, line.qty do list[i] = ids end
			BFF.Trade.Place(list)
		end)
	end
end
-- The trade ended without the tip: a gift that was only promised is taken back.
local function onTradeClosed()
	local tr = BFF.Trade and BFF.Trade.Current()
	local line, t = tr and tr.giftLine, tr and tr.giftTicket
	if not line then return end
	later(1.6, function()
		if line.provisional and not line.done and (line.given or 0) == 0 then
			gifted[t.key] = nil
			BFF.Desk.RemoveLine(t, line)
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- Logging out: conjured water and food are gone after 15 minutes offline (warcraft.wiki.gg, "Conjured item").
-- Nothing can be shown at PLAYER_LOGOUT itself, so the line is printed when the logout countdown starts.
local lastWarn = -100
function M.logoutWarning()
	if M.cfg().logoutWarn == false or now() - lastWarn < 20 then return false end
	local n = #BFF.FindStacks(M.WATER_ITEMS) + #BFF.FindStacks(M.FOOD_ITEMS)
	if n == 0 then return false end
	lastWarn = now()
	BFF.Print(L["You hold %d stacks of conjured water and food: they disappear if you stay logged out for more than 15 minutes."]:format(n))
	return true
end

BFF.Listen("READY", function()
	M.cfg()
	for _, e in ipairs(BFF.db.ledger or {}) do seenEntries[e] = true end
	BFF.Listen("LEDGER_CHANGED", onLedger)
	BFF.Listen("DESK_CHANGED", raidSweep)
	-- a new order is judged before the core knows whose it is: judge the share again now that it has an owner,
	-- before anything is said about it
	BFF.Listen("NEW_REQUEST", function(t)
		for _, l in ipairs(t and t.lines or {}) do
			if l.state == "ready" and M.raidJudge(l) then l.state = "allowance" end
		end
	end)
	BFF.On("TRADE_MONEY_CHANGED", onTradeMoney)
	BFF.On("TRADE_PLAYER_ITEM_CHANGED", lookAtTrade)
	BFF.On("TRADE_ACCEPT_UPDATE", lookAtTrade)
	BFF.On("TRADE_SHOW", function() M.lastSlots = nil end)
	BFF.On("TRADE_CLOSED", onTradeClosed)
	-- PLAYER_CAMPING: the 20 second logout countdown has started. Guarded: not every client has the event.
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_CAMPING")
	f:SetScript("OnEvent", function() M.logoutWarning() end)
	if hooksecurefunc then
		for _, name in ipairs({ "Logout", "Quit" }) do
			if type(_G[name]) == "function" then pcall(hooksecurefunc, name, function() M.logoutWarning() end) end
		end
	end
end)

-- ---------------------------------------------------------------------------------------------
-- The Mage tab: the plan, the switches, and what the other files of the module want shown.
local function tip(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function check(parent, y, label, help, get, set, board)
	local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	b:SetSize(22, 22)
	b:SetPoint("TOPLEFT", 0, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", b, "RIGHT", 2, 0)
	fs:SetPoint("RIGHT", parent, "RIGHT", -4, 0)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	fs:SetText(label)
	b:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		BFF.Signal("DESK_CHANGED")
	end)
	tip(b, label, help)
	board[#board + 1] = function() b:SetChecked(get() and true or false) end
	return y - 24
end
-- A button that steps through values: click for the next, right-click for the one before.
local function stepper(parent, x, y, width, text, get, set, values, board)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetPoint("TOPLEFT", x, y)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(_, btn)
		local at = 1
		for i, v in ipairs(values) do
			if v == get() then at = i end
		end
		at = at + (btn == "RightButton" and -1 or 1)
		set(values[(at - 1) % #values + 1])
		BFF.Signal("DESK_CHANGED")
	end)
	tip(b, L["Click for more, right-click for fewer."])
	board[#board + 1] = function() b:SetText(text(get())) end
end

local TIPS = { 2500, 5000, 10000, 20000, 50000, 100000 }
-- left / right = the two columns of the tab, yLeft / yRight = where they are free, board = the refresh list.
function M.buildExtras(left, right, yLeft, yRight, board)
	local c = M.cfg()
	local y = BFF.UI.Section(right, L["Conjure plan"], yRight - 14)
	local planText = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	planText:SetPoint("TOPLEFT", 4, y)
	planText:SetPoint("RIGHT", -4, 0)
	planText:SetJustifyH("LEFT")
	planText:SetJustifyV("TOP")
	planText:SetHeight(52)
	board[#board + 1] = function() planText:SetText(table.concat((M.planLines()), "\n")) end

	y = BFF.UI.Section(right, L["Supply options"], y - 58)
	y = check(right, y, L["Raid supply: free for my guild and raid"],
		L["Water and food cost nothing for members of your guild or raid who are in your group. Each player gets the share below per session, so one player cannot empty you."],
		function() return M.cfg().raid.on end, function(on) M.cfg().raid.on = on end, board)
	stepper(right, 24, y, 170, function(v) return L["Share: %d stacks each"]:format(v) end,
		function() return M.cfg().raid.perPerson end, function(v) M.cfg().raid.perPerson = v end, { 1, 2, 3, 4, 6, 8, 10 }, board)
	y = check(right, y - 26, L["Gift for a big tip"],
		L["A customer in your group who tips this much or more gets extra stacks, in the same trade when the addon fills trades for you, in the next one otherwise."],
		function() return M.cfg().gift.on end, function(on) M.cfg().gift.on = on end, board)
	stepper(right, 24, y, 150, function(v) return L["Tip from %s"]:format(BFF.Coins(v)) end,
		function() return M.cfg().gift.threshold end, function(v) M.cfg().gift.threshold = v end, TIPS, board)
	stepper(right, 180, y, 120, function(v) return L["Gift: %d stacks"]:format(v) end,
		function() return M.cfg().gift.stacks end, function(v) M.cfg().gift.stacks = v end, { 1, 2, 3, 4 }, board)
	y = check(right, y - 26, L["Warn me when I log out holding conjured stock"], L["Conjured water and food disappear after 15 minutes logged out."],
		function() return M.cfg().logoutWarn ~= false end, function(on) M.cfg().logoutWarn = on end, board)
	y = check(right, y, L["Say it in party chat: share reached, how to hand over a lockbox"],
		L["Off by default. Short lines in party or raid chat, at most one per player every two minutes."],
		function() return BFF.db.msgOn.raidLimitParty end,
		function(on) BFF.db.msgOn.raidLimitParty, BFF.db.msgOn.lockboxParty = on or nil, on or nil end, board)
	if M.scrollLines then
		local scrolls = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		scrolls:SetPoint("TOPLEFT", 4, y - 4)
		scrolls:SetPoint("RIGHT", -4, 0)
		scrolls:SetJustifyH("LEFT")
		board[#board + 1] = function() scrolls:SetText(table.concat(M.scrollLines(), "\n")) end
	end

	-- left column: "Next to learn" and the buttons of Options.lua, when that file is there (M.tabExtras tells its
	-- own hook that the block is placed)
	M.tabExtras = true
	if M.AddMageTabExtras then M.AddMageTabExtras(left, yLeft - 14) end
	return c
end
function M.keep(key)
	local own = BFF.db and BFF.db.mage and BFF.db.mage[key]
	return tonumber(own) or KEEP[key]
end

local function now() return GetTime and GetTime() or 0 end
local function later(delay, fn)
	if C_Timer and C_Timer.After then C_Timer.After(delay, fn) else fn() end
end

-- The ticket a line belongs to (the core hands verdict and priceOf the line alone).
function M.ownerOf(line)
	local q = BFF.queue
	for _, t in ipairs(q and q.tickets or {}) do
		for _, l in ipairs(t.lines) do
			if l == line then return t end
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- Orders larger than one trade. line.qty = everything ordered, line.given = stacks handed over so far.
function M.left(l) return math.max(0, (l.qty or 1) - (l.given or 0)) end
-- Shown with a count: an order too large for one trade, or one that was handed over in part.
function M.isBulk(l) return (l.qty or 1) > M.TRADE_SLOTS or ((l.given or 0) > 0 and not l.done) end
-- " (6 of 20 given)" for a large order, in the customer's language or ours.
function M.progress(l, lang)
	if not M.isBulk(l) or (l.given or 0) == 0 or l.done then return "" end
	local tpl = lang == "fr" and "%d sur %d donnés" or (lang == "en" and "%d of %d given" or L["%d of %d given"])
	return " (" .. tpl:format(l.given or 0, l.qty or 1) .. ")"
end

-- What goes into the next trade with this ticket: { { line = , n = stacks } }, six stacks at most in all.
function M.batch(t)
	local out, room = {}, M.TRADE_SLOTS
	for _, l in ipairs(BFF.Desk.Open(t)) do
		if M.SUPPLY[l.service] and room > 0 then
			local n = math.min(M.left(l), room)
			if n > 0 then
				out[#out + 1] = { line = l, n = n }
				room = room - n
			end
		end
	end
	return out
end

-- Our stacks lying in the open trade window, per kind. Kept from the last look for when the trade has closed.
function M.windowSlots()
	local out = { water = 0, food = 0 }
	if not (GetTradePlayerItemLink and TradeFrame and TradeFrame:IsShown()) then return out end
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local ok, link = pcall(GetTradePlayerItemLink, i)
		local kind = ok and type(link) == "string" and ITEM_KIND[tonumber(link:match("item:(%d+)")) or 0]
		if kind then out[kind] = out[kind] + 1 end
	end
	return out
end
local function lookAtTrade()
	if not (TradeFrame and TradeFrame:IsShown()) then return end
	local s = M.windowSlots()
	s.at = now()
	M.lastSlots = s
end

function M.customerLevel(t)
	if t.level then return t.level end
	if t.unit and UnitLevel then
		local ok, lvl = pcall(UnitLevel, t.unit)
		if ok and type(lvl) == "number" and lvl > 0 then return lvl end
	end
	return nil
end

-- One list of acceptable item IDs per stack, line by line. The core's trade filler skips the first l.handed entries
-- of a line (the stacks given in earlier trades), so a line answers with those plus what this trade can take; the
-- window itself stops at six stacks.
function M.tradeItems(t)
	local level, out = M.customerLevel(t), {}
	for _, l in ipairs(BFF.Desk.Open(t)) do
		local s = M.SUPPLY[l.service]
		if s then
			local ids = M.usableItems(M[s.items], level)
			for _ = 1, (l.handed or 0) + math.min(M.left(l), M.TRADE_SLOTS) do out[#out + 1] = ids end
		end
	end
	return out
end

local used = {} -- this session: player key -> free stacks they got under raid supply
M.raidUsed = used

-- A trade completed: given = { [itemID] = count }. Stacks are counted line by line: a line stays open until all
-- of its stacks are given, whether that takes one trade or four.
function M.onTradeGiven(t, given)
	local items, stacks = {}, {}
	for id, n in pairs(given or {}) do
		if ITEM_KIND[id] then items[ITEM_KIND[id]] = (items[ITEM_KIND[id]] or 0) + n end
	end
	local seen = M.lastSlots
	M.lastSlots = nil
	for kind, n in pairs(items) do
		local slots = seen and seen.at and now() - seen.at < 10 and seen[kind] or 0
		stacks[kind] = slots > 0 and slots or math.max(1, math.ceil(n / M.STACK_SIZE))
	end
	for _, l in ipairs(t.lines) do
		local n = stacks[l.service]
		if n and n > 0 and not l.done then
			local take = math.min(n, M.left(l))
			l.given = (l.given or 0) + take
			l.handed = l.given -- the core's own count of the same thing (Trade.lua)
			l.done = l.given >= (l.qty or 1) or nil
			l.provisional = nil
			stacks[l.service] = n - take
			if l.raidFree then used[t.key] = (used[t.key] or 0) + take end
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Mana and bag room

-- The mana cost of a spell, or nil when the game does not say.
function M.spellCost(id)
	local fns = { C_Spell and C_Spell.GetSpellPowerCost, GetSpellPowerCost }
	for i = 1, 2 do
		local fn = fns[i]
		if fn and id then
			local ok, costs = pcall(fn, id)
			if ok and type(costs) == "table" then
				local first
				for _, c in ipairs(costs) do
					if type(c) == "table" and tonumber(c.cost) then
						if c.type == 0 or c.name == "MANA" then return tonumber(c.cost) end
						first = first or tonumber(c.cost)
					end
				end
				if first then return first end
			end
		end
	end
	return nil
end
function M.mana()
	if not UnitPower then return nil end
	local ok, have = pcall(UnitPower, "player", 0)
	local ok2, max = pcall(UnitPowerMax or UnitPower, "player", 0)
	return ok and tonumber(have) or nil, ok2 and tonumber(max) or nil
end
-- Free bag slots, or nil when the game does not say.
function M.freeSlots()
	local fn = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
	if not fn then return nil end
	local total = 0
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		local ok, n = pcall(fn, bag)
		if ok and tonumber(n) then total = total + n end
	end
	return total
end

local function itemIcon(id)
	local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local ok, icon = pcall(function() return fn and fn(id) end)
	return ok and icon or "Interface\\Icons\\INV_Drink_07"
end

-- What stands in the way of casting this conjure spell right now: an action (drink, wait, bags full) or nil.
-- kind = "item" is a use-item action: itemUse = "item:ID" for a secure button of type "item".
function M.castBlock(spellID)
	if M.freeSlots() == 0 then
		return { kind = "idle", blocked = true, bagsFull = true, icon = "Interface\\Icons\\INV_Misc_Bag_08", text = L["Bags are full: no room to conjure"] }
	end
	local cost, have = M.spellCost(spellID), M.mana()
	if not (cost and have) or have >= cost then return nil end
	local own = BFF.FindStacks(M.usableItems(M.WATER_ITEMS, M.player().level))[1]
	if own then
		return { kind = "item", itemUse = "item:" .. own.id, drink = true, icon = itemIcon(own.id),
			text = L["Drink first: %d mana, the next cast needs %d"]:format(have, cost) }
	end
	return { kind = "idle", blocked = true, drink = true, icon = "Interface\\Icons\\Spell_Nature_Sleep",
		text = L["Wait for mana: %d, the next cast needs %d"]:format(have, cost) }
end

-- The conjure plan for the open orders plus the stock we keep:
--   { kinds = { water = { orders, keep, have, casts, cost, spell } , food = ... }, casts, mana (needed, nil when
--     unknown), manaHave, manaMax, free (bag slots, nil when unknown), drink (the next cast cannot be paid),
--     short (mana is not enough for all of it), noRoom (fewer free slots than casts), next = "water" | "food" }
-- One cast is counted as one stack, as everywhere in this module.
function M.plan()
	local p, D = M.player(), BFF.Desk
	local plan = { kinds = {}, casts = 0, mana = 0 }
	local orders = { water = 0, food = 0 }
	for _, t in ipairs(BFF.queue and D.Queue() or {}) do
		for _, l in ipairs(D.Open(t)) do
			if orders[l.service] then orders[l.service] = orders[l.service] + M.left(l) end
		end
	end
	for _, kind in ipairs(KINDS) do
		local s = M.SUPPLY[kind]
		local list = M[s.spells]
		local rank = M.conjureRank(list, p)
		if rank then
			local k = { orders = orders[kind], keep = D.Sells(kind) and M.keep(s.keep) or 0, have = #BFF.FindStacks(M[s.items]),
				spell = list[rank], cost = M.spellCost(list[rank]) }
			k.casts = math.max(0, k.orders + k.keep - k.have)
			plan.kinds[kind] = k
			plan.casts = plan.casts + k.casts
			if k.casts > 0 then
				plan.next = plan.next or kind
				if k.cost and plan.mana then plan.mana = plan.mana + k.casts * k.cost else plan.mana = nil end
			end
		end
	end
	plan.manaHave, plan.manaMax = M.mana()
	plan.free = M.freeSlots()
	local nextCost = plan.next and plan.kinds[plan.next].cost
	plan.drink = (nextCost and plan.manaHave and plan.manaHave < nextCost) and true or false
	plan.short = (plan.mana and plan.manaHave and plan.manaHave < plan.mana) and true or false
	plan.noRoom = (plan.free and plan.free < plan.casts) and true or false
	return plan
end

-- The plan as a few lines for the Mage tab.
function M.planLines()
	local plan, out = M.plan(), {}
	if plan.casts == 0 then return { L["Nothing to conjure: orders and stock are covered."] }, plan end
	for _, kind in ipairs(KINDS) do
		local k = plan.kinds[kind]
		if k and k.casts > 0 then
			out[#out + 1] = L["%s: %d casts (%d ordered, %d for stock, %d in bags)"]:format(L[M.SUPPLY[kind].label], k.casts, k.orders, k.keep, k.have)
		end
	end
	local red = function(text) return "  |cffff4c4c" .. text .. "|r" end
	if plan.mana and plan.manaHave then
		out[#out + 1] = L["Mana: %d needed, %d available"]:format(plan.mana, plan.manaHave) .. ((plan.drink or plan.short) and red(L["drink first"]) or "")
	elseif plan.mana then
		out[#out + 1] = L["Mana needed: %d"]:format(plan.mana)
	end
	if plan.free then
		out[#out + 1] = L["Bag room: %d free slots for %d casts"]:format(plan.free, plan.casts) .. (plan.noRoom and red(L["not enough room"]) or "")
	end
	return out, plan
end

-- ---------------------------------------------------------------------------------------------
-- Raid supply: free water and food for guild and raid members in our group, a share per person per session.
function M.isMember(t)
	local unit = t and BFF.Group.UnitFor(t.key)
	if not unit then return false end
	if UnitInRaid then
		local ok, index = pcall(UnitInRaid, unit)
		if ok and index then return true end
	end
	if UnitIsInMyGuild and (not IsInGuild or IsInGuild()) then
		local ok, mine = pcall(UnitIsInMyGuild, unit)
		if ok and mine then return true end
	end
	return false
end

-- The core keeps the price quoted when a customer was accepted (line.quoted); a line that became free after that
-- (a guild member who joined the group, a gift) gets its quote replaced.
function M.freeQuote(line)
	line.quoted = { item = line.item, gratis = true, cfg = { mode = "free", service = line.service } }
end

-- Called when a supply line is judged. Marks it free for a member, trims it to what is left of their share, and
-- returns "allowance" when the share is used up (the line is then refused and taken off the order).
function M.raidJudge(line)
	if not M.SUPPLY[line.service] or line.gift then return nil end
	local c = M.cfg().raid
	local t = c.on and M.ownerOf(line)
	if not t or not M.isMember(t) then
		if not c.on and line.raidFree then
			line.raidFree, line.refused = nil, nil
			if line.quoted and line.quoted.gratis then line.quoted = nil end
		end
		return nil
	end
	line.raidFree = true
	M.freeQuote(line)
	local room = (tonumber(c.perPerson) or 2) - (used[t.key] or 0)
	for _, l in ipairs(t.lines) do
		if l == line then break end
		if l.raidFree and not l.done and not l.refused then room = room - M.left(l) end
	end
	if room <= 0 then
		line.refused = true
		return "allowance"
	end
	line.refused = nil
	if M.left(line) > room then
		line.qty, line.capped = (line.given or 0) + room, room
	end
	return nil
end

local said = {}
local function partyLine(t, key, vars)
	if not (BFF.db and BFF.db.msgOn and BFF.db.msgOn.raidLimitParty) or BFF.Desk.Auto() < 2 then return end
	if now() - (said[t.key] or -1000) < 120 then return end
	said[t.key] = now()
	vars = vars or {}
	vars.name = t.short
	BFF.GroupSay(BFF.Fill(BFF.Msg(key, t.lang), vars))
end
M.partyLine = partyLine

-- Refused lines leave the order (with the opt-in party line); an order with nothing left is closed.
local sweeping
local function raidSweep()
	if sweeping or not BFF.queue then return end
	sweeping = true
	local tickets = {}
	for i, t in ipairs(BFF.queue.tickets) do tickets[i] = t end
	for _, t in ipairs(tickets) do
		local removed = false
		for i = #t.lines, 1, -1 do
			local l = t.lines[i]
			if l.refused and not l.done then
				table.remove(t.lines, i)
				removed = true
				partyLine(t, "raidLimitParty")
			elseif l.capped and not l.capSaid then
				l.capSaid = true
				partyLine(t, "raidShareParty", { n = l.capped })
			end
		end
		if removed then
			if #t.lines == 0 then BFF.Desk.Dismiss(t) else BFF.Desk.Advance(t) end
		end
	end
	sweeping = false
end

-- ---------------------------------------------------------------------------------------------
-- A gift for a big tip: extra stacks as a free line on the customer's order.
local gifted = {} -- this session: key -> when (one gift per customer every ten minutes)
local seenEntries = setmetatable({}, { __mode = "k" })

local function giftKind(t)
	local p, pick = M.player(), nil
	for _, l in ipairs(t and t.lines or {}) do
		if M.SUPPLY[l.service] and not l.gift then pick = l.service end
	end
	for _, kind in ipairs({ pick or "water", "water", "food" }) do
		if BFF.Desk.Sells(kind) and M.conjureRank(M[M.SUPPLY[kind].spells], p) then return kind end
	end
	return nil
end

-- Puts the gift on the order of a player in our group. provisional = the tip is still only shown in the trade
-- window. Returns the line, or nil when no gift is due.
function M.giveGift(key, name, tip, provisional)
	local c = M.cfg().gift
	if not c.on or not key then return nil end
	for k, at in pairs(gifted) do
		if now() - at > 600 then gifted[k] = nil end
	end
	if gifted[key] then return nil end
	local D = BFF.Desk
	local t = D.FindAny(key)
	local short = (t and t.short) or BFF.FirstName(name or key)
	if not BFF.Group.UnitFor(key) then
		if not provisional then BFF.Print(L["No gift for %s: not in your group any more."]:format(short)) end
		return nil
	end
	local kind = giftKind(t)
	if not kind then return nil end
	local stacks = math.max(1, math.min(M.TRADE_SLOTS, tonumber(c.stacks) or 2))
	local line = { service = kind, qty = stacks, module = "mage", gift = true, state = "ready", provisional = provisional or nil }
	M.freeQuote(line)
	gifted[key] = now()
	if t and t.stage ~= "done" and t.stage ~= "lead" then
		t.lines[#t.lines + 1] = line
	else
		-- served already (the tip came after): a new order for the gift alone, opened without a word
		t = D.AddLine((t and t.name) or name or key, line)
		t.accepted, t.whispered, t.told, t.source = true, true, { invite = true }, "gift"
		if t.stage == "lead" then BFF.queue:setStage(t, "coming", now()) end
	end
	BFF.Print(L["Gift for %s: %d stacks of %s (tip %s)."]:format(short, stacks, L[M.SUPPLY[kind].label]:lower(), BFF.Coins(tip or 0)))
	later(0.1, function() D.Advance(t) end)
	return line, t
end

local function onLedger()
	local e = BFF.db and BFF.db.ledger and BFF.db.ledger[1]
	if not e or seenEntries[e] then return end
	seenEntries[e] = true
	local c = M.cfg().gift
	if not c.on or (e.tip or 0) < (tonumber(c.threshold) or 10000) then return end
	-- the gift promised while the money was still in the window is now earned
	local t = BFF.Desk.FindAny(e.key)
	for _, l in ipairs(t and t.lines or {}) do
		if l.gift and l.provisional then l.provisional = nil return end
	end
	M.giveGift(e.key, e.name, e.tip)
end

-- The money they put in the open trade window already holds the tip: the gift goes into this very trade.
local function onTradeMoney()
	local tr = BFF.Trade and BFF.Trade.Current()
	local c = M.cfg().gift
	if not (c.on and tr and tr.ticket and not tr.giftLine and GetTargetTradeMoney) then return end
	local ok, offered = pcall(GetTargetTradeMoney)
	if not ok or type(offered) ~= "number" then return end
	local tip = offered - BFF.Desk.Owes(tr.ticket)
	if tip < (tonumber(c.threshold) or 10000) then return end
	local line, t = M.giveGift(tr.ticket.key, tr.ticket.name, tip, true)
	if not line then return end
	tr.giftLine, tr.giftTicket = line, t
	-- when the addon fills trades, the gift goes into this very trade; otherwise it waits for the next one
	if BFF.Desk.Auto() >= 3 then
		later(0.2, function()
			if BFF.Trade.Current() ~= tr then return end
			local ids, list = M.usableItems(M[M.SUPPLY[line.service].items], M.customerLevel(t)), {}
			for i = 1, line.qty do list[i] = ids end
			BFF.Trade.Place(list)
		end)
	end
end
-- The trade ended without the tip: a gift that was only promised is taken back.
local function onTradeClosed()
	local tr = BFF.Trade and BFF.Trade.Current()
	local line, t = tr and tr.giftLine, tr and tr.giftTicket
	if not line then return end
	later(1.6, function()
		if line.provisional and not line.done and (line.given or 0) == 0 then
			gifted[t.key] = nil
			BFF.Desk.RemoveLine(t, line)
		end
	end)
end

-- ---------------------------------------------------------------------------------------------
-- Logging out: conjured water and food are gone after 15 minutes offline (warcraft.wiki.gg, "Conjured item").
-- Nothing can be shown at PLAYER_LOGOUT itself, so the line is printed when the logout countdown starts.
local lastWarn = -100
function M.logoutWarning()
	if M.cfg().logoutWarn == false or now() - lastWarn < 20 then return false end
	local n = #BFF.FindStacks(M.WATER_ITEMS) + #BFF.FindStacks(M.FOOD_ITEMS)
	if n == 0 then return false end
	lastWarn = now()
	BFF.Print(L["You hold %d stacks of conjured water and food: they disappear if you stay logged out for more than 15 minutes."]:format(n))
	return true
end

BFF.Listen("READY", function()
	M.cfg()
	for _, e in ipairs(BFF.db.ledger or {}) do seenEntries[e] = true end
	BFF.Listen("LEDGER_CHANGED", onLedger)
	BFF.Listen("DESK_CHANGED", raidSweep)
	-- a new order is judged before the core knows whose it is: judge the share again now that it has an owner,
	-- before anything is said about it
	BFF.Listen("NEW_REQUEST", function(t)
		for _, l in ipairs(t and t.lines or {}) do
			if l.state == "ready" and M.raidJudge(l) then l.state = "allowance" end
		end
	end)
	BFF.On("TRADE_MONEY_CHANGED", onTradeMoney)
	BFF.On("TRADE_PLAYER_ITEM_CHANGED", lookAtTrade)
	BFF.On("TRADE_ACCEPT_UPDATE", lookAtTrade)
	BFF.On("TRADE_SHOW", function() M.lastSlots = nil end)
	BFF.On("TRADE_CLOSED", onTradeClosed)
	-- PLAYER_CAMPING: the 20 second logout countdown has started. Guarded: not every client has the event.
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_CAMPING")
	f:SetScript("OnEvent", function() M.logoutWarning() end)
	if hooksecurefunc then
		for _, name in ipairs({ "Logout", "Quit" }) do
			if type(_G[name]) == "function" then pcall(hooksecurefunc, name, function() M.logoutWarning() end) end
		end
	end
end)

-- ---------------------------------------------------------------------------------------------
-- The Mage tab: the plan, the switches, and what the other files of the module want shown.
local function tip(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function check(parent, y, label, help, get, set, board)
	local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	b:SetSize(22, 22)
	b:SetPoint("TOPLEFT", 0, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", b, "RIGHT", 2, 0)
	fs:SetPoint("RIGHT", parent, "RIGHT", -4, 0)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	fs:SetText(label)
	b:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		BFF.Signal("DESK_CHANGED")
	end)
	tip(b, label, help)
	board[#board + 1] = function() b:SetChecked(get() and true or false) end
	return y - 24
end
-- A button that steps through values: click for the next, right-click for the one before.
local function stepper(parent, x, y, width, text, get, set, values, board)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetPoint("TOPLEFT", x, y)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(_, btn)
		local at = 1
		for i, v in ipairs(values) do
			if v == get() then at = i end
		end
		at = at + (btn == "RightButton" and -1 or 1)
		set(values[(at - 1) % #values + 1])
		BFF.Signal("DESK_CHANGED")
	end)
	tip(b, L["Click for more, right-click for fewer."])
	board[#board + 1] = function() b:SetText(text(get())) end
end

local TIPS = { 2500, 5000, 10000, 20000, 50000, 100000 }
-- left / right = the two columns of the tab, yLeft / yRight = where they are free, board = the refresh list.
function M.buildExtras(left, right, yLeft, yRight, board)
	local c = M.cfg()
	local y = BFF.UI.Section(right, L["Conjure plan"], yRight - 14)
	local planText = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	planText:SetPoint("TOPLEFT", 4, y)
	planText:SetPoint("RIGHT", -4, 0)
	planText:SetJustifyH("LEFT")
	planText:SetJustifyV("TOP")
	planText:SetHeight(52)
	board[#board + 1] = function() planText:SetText(table.concat((M.planLines()), "\n")) end

	y = BFF.UI.Section(right, L["Supply options"], y - 58)
	y = check(right, y, L["Raid supply: free for my guild and raid"],
		L["Water and food cost nothing for members of your guild or raid who are in your group. Each player gets the share below per session, so one player cannot empty you."],
		function() return M.cfg().raid.on end, function(on) M.cfg().raid.on = on end, board)
	stepper(right, 24, y, 170, function(v) return L["Share: %d stacks each"]:format(v) end,
		function() return M.cfg().raid.perPerson end, function(v) M.cfg().raid.perPerson = v end, { 1, 2, 3, 4, 6, 8, 10 }, board)
	y = check(right, y - 26, L["Gift for a big tip"],
		L["A customer in your group who tips this much or more gets extra stacks, in the same trade when the addon fills trades for you, in the next one otherwise."],
		function() return M.cfg().gift.on end, function(on) M.cfg().gift.on = on end, board)
	stepper(right, 24, y, 150, function(v) return L["Tip from %s"]:format(BFF.Coins(v)) end,
		function() return M.cfg().gift.threshold end, function(v) M.cfg().gift.threshold = v end, TIPS, board)
	stepper(right, 180, y, 120, function(v) return L["Gift: %d stacks"]:format(v) end,
		function() return M.cfg().gift.stacks end, function(v) M.cfg().gift.stacks = v end, { 1, 2, 3, 4 }, board)
	y = check(right, y - 26, L["Warn me when I log out holding conjured stock"], L["Conjured water and food disappear after 15 minutes logged out."],
		function() return M.cfg().logoutWarn ~= false end, function(on) M.cfg().logoutWarn = on end, board)
	y = check(right, y, L["Say it in party chat: share reached, how to hand over a lockbox"],
		L["Off by default. Short lines in party or raid chat, at most one per player every two minutes."],
		function() return BFF.db.msgOn.raidLimitParty end,
		function(on) BFF.db.msgOn.raidLimitParty, BFF.db.msgOn.lockboxParty = on or nil, on or nil end, board)
	if M.scrollLines then
		local scrolls = right:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		scrolls:SetPoint("TOPLEFT", 4, y - 4)
		scrolls:SetPoint("RIGHT", -4, 0)
		scrolls:SetJustifyH("LEFT")
		board[#board + 1] = function() scrolls:SetText(table.concat(M.scrollLines(), "\n")) end
	end

	-- left column: what unlocks next (Unlocks.lua) and the per-city prices (Prices.lua), when those files are there
	local yl = BFF.UI.Section(left, L["Coming up"], yLeft - 14)
	local unlocks = left:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	unlocks:SetPoint("TOPLEFT", 4, yl)
	unlocks:SetPoint("RIGHT", -4, 0)
	unlocks:SetJustifyH("LEFT")
	unlocks:SetJustifyV("TOP")
	unlocks:SetHeight(40)
	local prices = CreateFrame("Button", nil, left, "UIPanelButtonTemplate")
	prices:SetSize(150, 22)
	prices:SetPoint("TOPLEFT", 4, yl - 46)
	prices:SetText(L["Prices per city"])
	prices:SetScript("OnClick", function()
		if M.OpenPrices then M.OpenPrices() end
	end)
	board[#board + 1] = function()
		local lines = M.NextUnlocks and M.NextUnlocks() or nil
		if type(lines) == "table" then lines = table.concat(lines, "\n") end
		unlocks:SetText(type(lines) == "string" and lines or "")
		prices:SetShown(M.OpenPrices ~= nil)
	end
	return c
end
