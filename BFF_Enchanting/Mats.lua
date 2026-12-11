-- Enchanter's BFF, the sums: what an order needs and what the customer has handed over, what materials cost,
-- what to buy, what to tell a customer who asked for more than we can do. No frames are made here.
local ADDON, E = ...
local BFF = BFF
local L = BFF.L
local call, db, recipeOf = E.call, E.db, E.recipeOf
local Pr = BFF.Pricing

BFF.AddStrings("frFR", {
	["All %d enchants"] = "Les %d enchantements", ["Right-click: the materials of one enchant only."] = "Clic droit : les compos d'un seul enchantement.",
	["Send my Enchanting book"] = "Envoyer mon livre d'Enchantement", ["Send the materials"] = "Envoyer les compos",
	["One click: the link of your whole Enchanting book goes to this customer, so they can browse it."] = "Un clic : le lien de tout votre livre d'Enchantement part vers ce client, pour qu'il le parcoure.",
	["One click: the materials for what they ordered go to this customer, as item links. Only what is still missing when part of it arrived."] = "Un clic : les compos de ce qu'il a commandé partent vers ce client, en liens d'objets. Seulement ce qui manque encore si une partie est arrivée.",
	["Nothing to send yet: no enchant is ordered."] = "Rien à envoyer pour l'instant : aucun enchantement n'est commandé.",
	["Not sent: nothing is missing for %s."] = "Rien envoyé : il ne manque rien pour %s.",
	["Asked %s for: %s"] = "Demandé à %s : %s",
	["Not cast: you are missing %s."] = "Pas lancé : il vous manque %s.",
	["Told %s what is missing: %s"] = "Dit à %s ce qu'il manque : %s",
	["Needs"] = "Il faut", ["received"] = "reçu", ["in the trade window"] = "dans la fenêtre d'échange",
	["Customer is told:"] = "On dit au client :", ["Order cost (your materials):"] = "Coût de la commande (vos compos) :",
	["Open your Enchanting book once more so BFF can link it."] = "Ouvrez encore une fois votre livre d'Enchantement pour que BFF puisse le lier.",
	["Book sent to %s."] = "Livre envoyé à %s.",
})

-- ---------------------------------------------------------------------------------------------
-- Where we stand, for the town filter of the matcher.
function E.Zone()
	local zone = call(GetRealZoneText)
	if type(zone) == "string" and zone ~= "" then return zone end
	local map = call(C_Map and C_Map.GetBestMapForUnit, "player")
	local info = map and call(C_Map.GetMapInfo, map)
	return type(info) == "table" and type(info.name) == "string" and info.name or nil
end

-- ---------------------------------------------------------------------------------------------
-- What a reagent costs: Auctionator's last scan when that addon is loaded, else the price the user typed.
-- Auctionator's public API (Auctionator.API.v1): GetAuctionPriceByItemID(callerID, itemID) -> copper or nil;
-- MultiSearch / MultiSearchExact(callerID, { names }) search the open auction house. Everything is guarded: another
-- version of the addon, or none, changes nothing here.
local CALLER = "BFF_Enchanting"
local function auctionator()
	local A = rawget(_G, "Auctionator")
	local v1 = type(A) == "table" and type(A.API) == "table" and A.API.v1
	return type(v1) == "table" and v1 or nil
end
function E.HasAuctionator()
	local A = auctionator()
	return A ~= nil and type(A.GetAuctionPriceByItemID) == "function"
end
-- copper, "ah" | "typed"; nil when nobody knows
function E.PriceOf(id)
	if not id then return nil end
	local A = auctionator()
	if A then
		local p = call(A.GetAuctionPriceByItemID, CALLER, id)
		if type(p) == "number" and p > 0 then return p, "ah" end
	end
	local typed = tonumber(db().matPrice[id])
	if typed and typed > 0 then return typed, "typed" end
	return nil
end
local MAX_PRICES = 80
function E.SetPrice(id, copper)
	local prices = db().matPrice
	prices[id] = (copper and copper > 0) and copper or nil
	local n = 0
	for _ in pairs(prices) do n = n + 1 end
	if n > MAX_PRICES then
		-- keep the prices of reagents the book still uses
		local used = {}
		for _, r in ipairs(E.known()) do
			for _, m in ipairs(r.reagents or {}) do used[m.id or 0] = true end
		end
		for k in pairs(prices) do
			if n > MAX_PRICES and k ~= id and not used[k] then prices[k] = nil n = n - 1 end
		end
		for k in pairs(prices) do
			if n > MAX_PRICES and k ~= id then prices[k] = nil n = n - 1 end
		end
	end
end
-- What the materials of one cast cost, or nil when a reagent has no price (or the reagents are not read yet).
function E.Cost(recipe)
	if not recipe or #(recipe.reagents or {}) == 0 then return nil end
	local total = 0
	for _, r in ipairs(recipe.reagents) do
		local p = E.PriceOf(r.id)
		if not p then return nil end
		total = total + p * (r.count or 1)
	end
	return total
end
-- Every reagent the book uses, by name: { id = , name = , price = , source = , have = }.
function E.Reagents()
	local seen, out = {}, {}
	for _, recipe in ipairs(E.known()) do
		for _, r in ipairs(recipe.reagents or {}) do
			if r.id and not seen[r.id] then
				seen[r.id] = true
				local p, source = E.PriceOf(r.id)
				out[#out + 1] = { id = r.id, name = r.name or E.itemName(r.id) or ("#" .. r.id), price = p, source = source,
					have = E.itemCount(r.id) or 0 }
			end
		end
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Material maths per order.
--   t.enchGot = { [itemID] = n }: what this customer handed over in finished trades, less what the enchants we
--   then cast for them used. Lives on the ticket, so it goes when the ticket goes.
local window = { items = {} } -- what the other side has put in the trade window now
local function readWindow()
	local items = {}
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local link = call(GetTradeTargetItemLink, i)
		local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
		if id then
			local _, _, n = call(GetTradeTargetItemInfo, i)
			items[id] = (items[id] or 0) + (tonumber(n) or 1)
		end
	end
	return items
end
local function tradeTicket()
	local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
	return tr and tr.ticket or nil
end
function E.OnTradeOpened()
	window.items, window.kept = {}, nil
	if E.BarSoon then E.BarSoon() end
end
-- The items in the window changed (accepting = one side pressed Trade: the last look before they change hands).
function E.OnTradeItems(accepting)
	local items = readWindow()
	window.items = items
	if accepting and next(items) then window.kept = items end
	if E.BarSoon then E.BarSoon() end
	if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
end
function E.OnTradeClosed()
	if E.BarHide then E.BarHide() end
end
-- The trade completed (called before the enchants cast in it are counted).
function E.onReceived(t)
	local items = window.kept or window.items
	window.items, window.kept = {}, nil
	if not next(items) then return end
	-- only what their open enchants use is kept: the rest is payment in kind, not our sum
	local used = {}
	for _, l in ipairs(t.lines) do
		local recipe = l.service == E.SERVICE and not l.done and recipeOf(l.item)
		for _, r in ipairs(recipe and recipe.reagents or {}) do used[r.id or 0] = true end
	end
	for id, n in pairs(items) do
		if used[id] then
			t.enchGot = t.enchGot or {}
			t.enchGot[id] = (t.enchGot[id] or 0) + n
		end
	end
end
-- An enchant was cast for this line: its materials are used up. On our own materials, what they cost goes to the
-- core's costs (Earnings shows net income), when a price is known for every reagent.
function E.consume(t, line)
	local recipe = recipeOf(line.item)
	if not recipe then return end
	if not E.customerBrings(line) then
		local cost = E.Cost(recipe)
		if cost and BFF.Customers and BFF.Customers.Cost then BFF.Customers.Cost(cost, "materials", E.SERVICE) end
		return
	end
	if not t.enchGot then return end
	for _, r in ipairs(recipe.reagents or {}) do
		if r.id and t.enchGot[r.id] then
			local left = t.enchGot[r.id] - (r.count or 1)
			t.enchGot[r.id] = left > 0 and left or nil
		end
	end
end

-- The sum for a ticket. Received materials (and what lies in the trade window with them now) are shared out over
-- their open enchants in order; our own bags the same way for the enchants on our materials.
--   lines[line] = { theirs = bool, need = { { id, name, count, got } }, short = { { id, name, count } }, cost = }
--   short = everything still missing from the customer, need = everything they must bring, received = bool,
--   cost = our material cost for the lines on our materials (nil when a price is missing)
function E.OrderMats(t)
	local pool, bags, received = {}, {}, false
	for id, n in pairs(t.enchGot or {}) do pool[id] = n received = true end
	if tradeTicket() == t then
		for id, n in pairs(window.items) do pool[id] = (pool[id] or 0) + n end
	end
	local out = { lines = {}, short = {}, need = {}, received = received, cost = 0 }
	local shortAt, needAt = {}, {}
	local function sum(list, at, r, name, n)
		local k = r.id or name
		if not at[k] then
			at[k] = { id = r.id, name = name, count = 0 }
			list[#list + 1] = at[k]
		end
		at[k].count = at[k].count + n
	end
	for _, l in ipairs(t.lines) do
		local recipe = l.service == E.SERVICE and not l.done and l.item and recipeOf(l.item)
		if recipe then
			local theirs = E.customerBrings(l)
			local info = { theirs = theirs, need = {}, short = {}, cost = E.Cost(recipe) }
			for _, r in ipairs(recipe.reagents or {}) do
				local count = r.count or 1
				local name = r.name or (r.id and E.itemName(r.id)) or ("#" .. tostring(r.id))
				local from = pool
				if not theirs then
					from = bags
					if r.id and bags[r.id] == nil then bags[r.id] = E.itemCount(r.id) or 0 end
				end
				local got = math.min(count, r.id and from[r.id] or 0)
				if r.id then from[r.id] = (from[r.id] or 0) - got end
				info.need[#info.need + 1] = { id = r.id, name = name, count = count, got = got }
				if got < count then info.short[#info.short + 1] = { id = r.id, name = name, count = count - got } end
				if theirs then
					sum(out.need, needAt, r, name, count)
					if got < count then sum(out.short, shortAt, r, name, count - got) end
				end
			end
			if not theirs and out.cost then out.cost = info.cost and (out.cost + info.cost) or nil end
			out.lines[l] = info
		end
	end
	return out
end
-- The chat link of an item, or nil while the game has not loaded it.
function E.ItemLink(id)
	if not id then return nil end
	local _, link = E.call((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
	return (type(link) == "string" and link:find("|H", 1, true)) and link or nil
end
-- "2 Large Brilliant Shard, 1 Righteous Orb"; with links = true each material is its chat link when the game has it.
-- With links = true (what the customer is told) it reads the way players write it: "2x[Large Brilliant Shard]
-- 1x[Righteous Orb]", a material without a link yet as "2x Large Brilliant Shard".
function E.MatsText(list, links)
	local parts = {}
	for _, m in ipairs(list) do
		local link = links and E.ItemLink(m.id)
		local name = tostring(m.name or (m.id and E.itemName(m.id)) or "?")
		if links then parts[#parts + 1] = m.count .. "x" .. (link or (" " .. name))
		else parts[#parts + 1] = m.count .. " " .. name end
	end
	return table.concat(parts, links and " " or ", ")
end
-- You pressed an enchant you have no materials for. The customer is told what is missing, as item links: in party
-- chat when they are in the group, in a whisper otherwise; without a customer it is only printed. Once per
-- enchant every 20 seconds. Returns the text and "party" | "whisper" | "print", or nil when nothing was said.
local toldAt = {}
function E.SayMissing(recipe, t)
	local missing = E.missing(recipe)
	if #missing == 0 then return nil end
	local list = {}
	for i, m in ipairs(missing) do list[i] = { id = m.id, name = m.name, count = m.count - (m.have or 0) } end
	local lang = t and t.lang or BFF.Lang()
	local what = E.Link(recipe.id) or E.say(recipe.key, lang)
	local key = tostring(t and t.key or "") .. ":" .. tostring(recipe.key)
	local now = GetTime and GetTime() or 0
	if toldAt[key] and now - toldAt[key] < 20 then return nil end
	toldAt[key] = now
	if not t then
		BFF.Print(L["Not cast: you are missing %s."]:format(E.MatsText(list, true)))
		return E.MatsText(list, true), "print"
	end
	local text = (lang == "fr" and "pour %s il me manque : %s" or "for %s i still need: %s"):format(what, E.MatsText(list, true))
	local how = "whisper"
	if BFF.Group and BFF.Group.UnitFor and BFF.Group.UnitFor(t.key) then
		how = "party"
		BFF.GroupSay(text, t.name)
	else
		BFF.Whisper(t.name or t.short or t.key, text)
	end
	E.SendList(t, list, { recipe.id })
	BFF.Print(L["Told %s what is missing: %s"]:format(tostring(t.short), E.MatsText(list, true)))
	return text, how
end
-- The recipes of the open enchants the customer brings the materials for (what a shopping list is for).
local function openSpells(t)
	local out = {}
	for _, l in ipairs(t.lines or {}) do
		local recipe = l.service == E.SERVICE and not l.done and l.item and recipeOf(l.item)
		if recipe and recipe.id and E.customerBrings(l) then out[#out + 1] = recipe.id end
	end
	return out
end
-- The same list for their Shopper's BFF, when they run it (core ShopList.lua): with the amounts, in their language.
function E.SendList(t, list, spells)
	if t and BFF.ShopList and BFF.ShopList.Send then pcall(BFF.ShopList.Send, t.name or t.short or t.key, list, spells) end
end
-- The one line that asks for materials, or nil when nothing is missing: only what is still short. Also returns
-- that list and the recipes it is for, for the customer's shopping list.
function E.AskLine(t, lang)
	local m = E.OrderMats(t)
	if #m.short == 0 then return nil end
	local head
	if lang == "fr" then head = m.received and "il manque encore : " or "compos à apporter : "
	else head = m.received and "still missing: " or "mats to bring: " end
	return head .. E.MatsText(m.short, true), m.short, openSpells(t) -- as item links; a long line is cut between links by the sender
end
-- The "Ask for mats" button: party chat when the customer is in the group (the one-whisper rule), else a whisper.
-- Returns the text and "party" | "whisper", or nil when there was nothing to ask.
function E.AskMats(t)
	local text, list, spells = E.AskLine(t, t.lang)
	if not text then
		BFF.Print(L["Not sent: nothing is missing for %s."]:format(tostring(t.short)))
		return nil
	end
	local how = "whisper"
	if BFF.Group and BFF.Group.UnitFor and BFF.Group.UnitFor(t.key) then
		how = "party"
		BFF.GroupSay(text, t.name)
	else
		BFF.Whisper(t.name, text)
	end
	E.SendList(t, list, spells)
	BFF.Print(L["Asked %s for: %s"]:format(tostring(t.short), text))
	return text, how
end

-- ---------------------------------------------------------------------------------------------
-- The two send icons of a conversation window (the core draws them at the end of the typing line): the book, and
-- the materials of what this customer ordered. Party chat when they are in the group, a whisper otherwise.
local function tell(name, key, text)
	if BFF.Group and BFF.Group.UnitFor and key and BFF.Group.UnitFor(key) then
		BFF.GroupSay(text, name)
		return "party"
	end
	BFF.Whisper(name, text)
	return "whisper"
end
function E.ChatBook(name, t)
	if type(name) ~= "string" or name == "" then return nil end
	local text = E.BookText((t and t.lang) or BFF.Lang())
	return text, tell(name, (t and t.key) or (BFF.KeyOf and BFF.KeyOf(name)), text)
end
-- What is still to bring when something is; else the whole list of what their enchants take.
function E.ChatMatsLine(t)
	local text, list, spells = E.AskLine(t, t.lang)
	if text then return text, list, spells end
	local all, at = {}, {}
	for _, l in ipairs(t.lines or {}) do
		local recipe = l.service == E.SERVICE and not l.done and l.item and recipeOf(l.item)
		for _, r in ipairs(recipe and recipe.reagents or {}) do
			local k = r.id or r.name
			if not at[k] then
				at[k] = { id = r.id, name = r.name, count = 0 }
				all[#all + 1] = at[k]
			end
			at[k].count = at[k].count + (r.count or 1)
		end
	end
	if #all == 0 then return nil end
	return (t.lang == "fr" and "compos : " or "mats: ") .. E.MatsText(all, true), all, openSpells(t)
end
function E.ChatMats(name, t)
	if not t then return nil end
	local text, list, spells = E.ChatMatsLine(t)
	if not text then return nil end
	local how = tell(t.name or name, t.key, text)
	E.SendList(t, list, spells)
	return text, how
end
-- The same for one enchant of the order: what is still missing for it once part arrived, else all it takes.
function E.ChatMatsLineOf(t, line)
	local recipe = line and line.item and recipeOf(line.item)
	if not recipe then return nil end
	local info = E.OrderMats(t).lines[line]
	local list, part = {}, info ~= nil and info.theirs and #info.short > 0 and #info.short < #info.need
	if not part and info and info.theirs then
		for i, n in ipairs(info.need) do part = part or (info.short[i] and info.short[i].count < n.count) end
	end
	if part then
		list = info.short
	else
		for _, r in ipairs(recipe.reagents or {}) do list[#list + 1] = { id = r.id, name = r.name, count = r.count or 1 } end
	end
	if #list == 0 then return nil end
	local what = E.say(line.item, t.lang)
	local head
	if t.lang == "fr" then head = (part and "il manque encore pour %s : " or "compos pour %s : "):format(what)
	else head = (part and "still missing for %s: " or "mats for %s: "):format(what) end
	return head .. E.MatsText(list, true), list, { recipe.id }
end
function E.ChatMatsOf(name, t, line)
	if not t then return nil end
	local text, list, spells = E.ChatMatsLineOf(t, line)
	if not text then return nil end
	local how = tell(t.name or name, t.key, text)
	E.SendList(t, list, spells)
	return text, how
end
function E.ChatSends(name, t)
	if #E.known() == 0 then return nil end
	local has, open = false, {}
	for _, l in ipairs(t and t.lines or {}) do
		if l.service == E.SERVICE and not l.done and l.item and recipeOf(l.item) then
			has = true
			open[#open + 1] = l
		end
	end
	-- several enchants ordered: a right-click lists them, to send the materials of one only
	local menu
	if #open > 1 then
		menu = function()
			local options = { { text = L["All %d enchants"]:format(#open), pick = function() E.ChatMats(name, t) end } }
			for _, l in ipairs(open) do
				local label = E.say(l.item, BFF.Lang())
				options[#options + 1] = { text = label:sub(1, 1):upper() .. label:sub(2), pick = function() E.ChatMatsOf(name, t, l) end }
			end
			return options
		end
	end
	return {
		{ icon = "Interface\\Icons\\INV_Misc_Book_11", title = L["Send my Enchanting book"],
			tip = L["One click: the link of your whole Enchanting book goes to this customer, so they can browse it."],
			run = function() E.ChatBook(name, t) end },
		{ icon = "Interface\\Icons\\INV_Enchant_ShardBrilliantLarge", title = L["Send the materials"], off = not has,
			tip = has and L["One click: the materials for what they ordered go to this customer, as item links. Only what is still missing when part of it arrived."]
				or L["Nothing to send yet: no enchant is ordered."],
			menu = menu, menuTip = L["Right-click: the materials of one enchant only."],
			run = function() E.ChatMats(name, t) end },
	}
end

-- ---------------------------------------------------------------------------------------------
-- Partial answers: they asked for several enchants and only some are in our book.
-- "I can do the bracer +7 strength, not the cloak +5 resistance". Nil when it is all or nothing.
function E.partial(t, lang)
	lang = lang == "fr" and "fr" or "en"
	local can, cannot = {}, {}
	for _, l in ipairs(t and t.lines or {}) do
		if l.service == E.SERVICE and not l.done and l.item then
			local known = recipeOf(l.item) and not db().off[l.item]
			local list = known and can or cannot
			list[#list + 1] = E.say(l.item, lang)
		end
	end
	if #can == 0 or #cannot == 0 then return nil end
	local andWord = lang == "fr" and " et " or " and "
	if lang == "fr" then
		return "je peux faire " .. table.concat(can, andWord) .. ", pas " .. table.concat(cannot, " ni ")
	end
	return "I can do the " .. table.concat(can, andWord .. "the ") .. ", not the " .. table.concat(cannot, " or the ")
end

-- ---------------------------------------------------------------------------------------------
-- Two offers at once: "your mats, tips welcome. my mats: 4g 50s". For an enchant whose material cost is known,
-- when the customer has not said who brings the materials and the option is on.
-- Returns their-materials price cfg and our-materials copper for one line, or nil.
local function twoWays(line)
	if not (line and line.item) or line.mats then return nil end
	local recipe = recipeOf(line.item)
	local cost = recipe and E.Cost(recipe)
	local p = E.price()
	if not cost or p.mode == "free" then return nil end
	local fee, own = db().fee[line.item], db().price[line.item]
	local theirs = (fee and fee > 0 and { mode = "mats_fee", amount = fee }) or (p.mode == "mats_fee" and p) or { mode = "mats_tip" }
	local mine = (own and own > 0 and own) or (cost + (p.mode == "own_mats" and tonumber(p.amount) or tonumber(E.opt("ownFee")) or 0))
	return theirs, mine
end
-- The sentence for the open enchants of a ticket (or for `lines`), or nil when a cost is missing or the option is off.
function E.bothWays(t, lang, lines)
	if not E.opt("twoOffers") then return nil end
	lang = lang == "fr" and "fr" or "en"
	lines = lines or E.OpenOrdersOf(t)
	if #lines == 0 then return nil end
	local fees, mine = 0, 0
	for _, l in ipairs(lines) do
		local theirs, own = twoWays(l)
		if not theirs then return nil end
		fees = fees + (theirs.mode == "mats_fee" and Pr.required(theirs, 1) or 0)
		mine = mine + own
	end
	local theirs = fees > 0 and { mode = "mats_fee", amount = fees } or { mode = "mats_tip" }
	return Pr.phrase(theirs, lang) .. ". " .. (lang == "fr" and "mes compos" or "my mats") .. ": " .. Pr.money(mine, lang)
end
-- The open, servable enchant lines of a ticket.
function E.OpenOrdersOf(t)
	local out = {}
	for _, l in ipairs(t and BFF.Desk.Open(t) or {}) do
		if l.service == E.SERVICE and l.module == E.MODULE then out[#out + 1] = l end
	end
	return out
end
-- More tokens for the message templates: {partial}, {bothways}; and {price} itself says both ways when every open
-- line of the ticket is an enchant it can be said for (the core fills {price} first, a module's tokens win).
function E.MoreTokens(out, lang, t)
	out.partial = t and E.partial(t, lang) or ""
	local both = t and E.bothWays(t, lang)
	out.bothways = both or ""
	if both and #E.OpenOrdersOf(t) == #BFF.Desk.Open(t) then out.price = both end
end

-- ---------------------------------------------------------------------------------------------
-- Shopping list: want[key] = how many casts to gather materials for.
function E.Want(key, n)
	if n == nil then return db().want[key] or 0 end
	n = math.max(0, math.min(99, math.floor(tonumber(n) or 0)))
	db().want[key] = n > 0 and n or nil
	return n
end
-- What to buy: { { id, name, need, have, buy, price, cost } } for the wanted enchants, the total to pay (nil when
-- a price is missing) and how many casts are wanted. A want for an enchant no longer in the book is dropped.
function E.Shopping()
	local at, list, wanted = {}, {}, 0
	for key, n in pairs(db().want) do
		local recipe = recipeOf(key)
		if not recipe then db().want[key] = nil
		else
			wanted = wanted + n
			for _, r in ipairs(recipe.reagents or {}) do
				local k = r.id or r.name
				if k and not at[k] then
					at[k] = { id = r.id, name = r.name or (r.id and E.itemName(r.id)) or ("#" .. tostring(r.id)), need = 0 }
					list[#list + 1] = at[k]
				end
				if k then at[k].need = at[k].need + n * (r.count or 1) end
			end
		end
	end
	local total = 0
	for _, m in ipairs(list) do
		m.have = m.id and E.itemCount(m.id) or 0
		m.buy = math.max(0, m.need - m.have)
		m.price = E.PriceOf(m.id)
		m.cost = m.price and m.price * m.buy or nil
		if m.buy > 0 and total then total = m.cost and (total + m.cost) or nil end
	end
	table.sort(list, function(a, b)
		if (a.buy > 0) ~= (b.buy > 0) then return a.buy > 0 end
		return tostring(a.name) < tostring(b.name)
	end)
	return list, total, wanted
end

local function shown(name)
	local f = rawget(_G, name)
	return type(f) == "table" and f.IsShown and f:IsShown() and f or nil
end
function E.AHOpen() return (shown("AuctionHouseFrame") or shown("AuctionFrame")) ~= nil end
-- Searches the open auction house for these item names: through Auctionator when it is there, else the first name
-- goes into the browse box. Returns "auctionator", "browse" or nil (no auction house open, or no way in).
function E.SearchAH(names)
	if #names == 0 or not E.AHOpen() then return nil end
	local A = auctionator()
	local multi = A and (A.MultiSearchExact or A.MultiSearch)
	if type(multi) == "function" and pcall(multi, CALLER, names) then return "auctionator" end
	local box = rawget(_G, "BrowseName")
	if type(box) == "table" and box.SetText then
		box:SetText(names[1])
		call(rawget(_G, "AuctionFrameBrowse_Search"))
		return "browse"
	end
	local ah = shown("AuctionHouseFrame")
	local bar = ah and ah.SearchBar
	if type(bar) == "table" and type(bar.SearchBox) == "table" and bar.SearchBox.SetText then
		bar.SearchBox:SetText(names[1])
		call(bar.StartSearch, bar)
		return "browse"
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- The link of the whole book.
function E.BookLinkNow()
	if E.enchantingOpen() ~= true then return nil end
	local link = call(C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillListLink) or call(GetTradeSkillListLink)
	return type(link) == "string" and link ~= "" and link or nil
end
function E.BookLink()
	local link = E.BookLinkNow()
	if link then db().bookLink = link end
	return link or db().bookLink
end
-- "Link my book": into the chat line being typed (or a new one).
function E.LinkBook()
	local link = E.BookLink()
	if not link then
		BFF.Print(L["Open your Enchanting book once more so BFF can link it."])
		return false
	end
	if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then ChatEdit_InsertLink(link)
	elseif ChatFrame_OpenChat then ChatFrame_OpenChat(link)
	else BFF.Print(link) end
	return true
end
-- "BFF: send my book" on a player: one whisper, sent by the user's click. Without a book link (this client may
-- have none) the starred enchants go as links instead.
function E.BookText(lang)
	local link = E.BookLink()
	if link then return (lang == "fr" and "mes enchantements : " or "my enchants: ") .. link end
	local names = {}
	for _, r in ipairs(E.Featured()) do
		if #names < 4 then names[#names + 1] = E.Link(r.id) or ("[" .. r.name .. "]") end
	end
	local head = lang == "fr" and ("je fais " .. #E.known() .. " enchantements") or ("I do " .. #E.known() .. " enchants")
	return head .. (#names > 0 and (": " .. table.concat(names, " ")) or "")
end
function E.SendBook(name)
	if type(name) ~= "string" or name == "" then return nil end
	local text = E.BookText(BFF.Lang())
	BFF.Whisper(name, text)
	BFF.Print(L["Book sent to %s."]:format(BFF.FirstName(name) or name))
	return text
end

-- ---------------------------------------------------------------------------------------------
-- The order row under the mouse: needed, received, missing, cost, and what the customer is told.
function E.OrderTip(owner, o)
	local t, line = o.t, o.line
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(tostring(t.short) .. ": " .. E.say(line.item, BFF.Lang()))
	local m = E.OrderMats(t)
	local info = m.lines[line]
	if info then
		for _, r in ipairs(info.need) do
			local done = r.got >= r.count
			GameTooltip:AddDoubleLine(r.count .. " " .. tostring(r.name), r.got .. " / " .. r.count, 1, 1, 1, done and 0.25 or 1, done and 0.9 or 0.6,
				done and 0.35 or 0.1)
		end
		if info.cost then GameTooltip:AddLine(L["Material cost:"] .. " " .. BFF.Coins(info.cost), 1, 0.82, 0) end
	end
	if m.cost and m.cost > 0 then GameTooltip:AddLine(L["Order cost (your materials):"] .. " " .. BFF.Coins(m.cost), 1, 0.82, 0) end
	local told = E.partial(t, t.lang) or E.bothWays(t, t.lang)
	if told then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L["Customer is told:"] .. " \"" .. told .. "\"", 0.7, 0.7, 0.7, true)
	end
	GameTooltip:Show()
end

-- Reached by the core as BFF.Enchanting.partial(ticket, lang) and friends.
local mod = BFF.modules[E.MODULE]
if mod then
	mod.partial, mod.bothWays, mod.OrderMats, mod.AskMats, mod.AskLine = E.partial, E.bothWays, E.OrderMats, E.AskMats, E.AskLine
	mod.chatSends = E.ChatSends
	mod.SendBook, mod.LinkBook, mod.Shopping, mod.Cost = E.SendBook, E.LinkBook, E.Shopping, E.Cost
end
