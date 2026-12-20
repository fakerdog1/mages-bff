-- Enchanter's BFF, the sums: what an order needs and what the customer has handed over, what materials cost,
-- what to buy, what to tell a customer who asked for more than we can do. No frames are made here.
local ADDON, E = ...
local BFF = BFF
local L = BFF.L
local call, db, recipeOf = E.call, E.db, E.recipeOf
local Pr = BFF.Pricing

BFF.AddStrings("frFR", {
	["Send my Enchanting book"] = "Envoyer mon livre d'Enchantement",
	["Left-click to send your whole Enchanting book."] = "Faites un clic gauche pour envoyer tout votre livre d'Enchantement.",
	["Not cast: you are missing %s."] = "Pas lancé : il vous manque %s.",
	["Told %s what is missing: %s"] = "Dit à %s ce qu'il manque : %s",
	["Needs"] = "Il faut", ["received"] = "reçu", ["in the trade window"] = "dans la fenêtre d'échange",
	["Customer is told:"] = "On dit au client :", ["Order cost (your materials):"] = "Coût de la commande (vos compos) :",
	["Open your Enchanting book once more so BFF can link it."] = "Ouvrez encore une fois votre livre d'Enchantement pour que BFF puisse le lier.",
	["Book sent to %s."] = "Livre envoyé à %s.",
	["Send only the Shopper's BFF book"] = "Envoyer seulement le livre de Shopper's BFF",
	["No Shopper's BFF book could be sent. Check your available enchants and try again."] =
		"Impossible d'envoyer le livre de Shopper's BFF. Vérifiez vos enchantements disponibles et réessayez.",
	["Left-click for the game link and a private copy for Shopper's BFF."] =
		"Clic gauche pour le lien du jeu et une copie privée pour Shopper's BFF.",
	["Right-click to send a section or just the private book."] =
		"Clic droit pour envoyer une section ou seulement le livre privé.",
})

-- ---------------------------------------------------------------------------------------------
-- What a reagent costs: Auctionator's last scan when that addon is loaded, else the price the user typed.
-- Auctionator's public API (Auctionator.API.v1): GetAuctionPriceByItemID(callerID, itemID) -> copper or nil;
-- MultiSearch / MultiSearchExact(callerID, { names }) search the open auction house. Everything is guarded: another
-- version of the addon, or none, changes nothing here.
local CALLER = ADDON or "BFF_Enchanting"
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
-- Material maths per order: the core does it for every module (BFF/Core/Mats.lua), from this module's matsFor.
-- What follows keeps the names the bar, the views and the core used to reach here.
local Mats = BFF.Mats
function E.OnTradeOpened()
	Mats.OnTradeOpened()
	if E.BarSoon then E.BarSoon() end
end
-- The items in the window changed (accepting = one side pressed Trade: the last look before they change hands).
function E.OnTradeItems(accepting)
	Mats.OnTradeItems(accepting)
	if E.BarSoon then E.BarSoon() end
	if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
end
function E.OnTradeClosed()
	if E.BarHide then E.BarHide() end
end
-- The trade completed (called before the enchants cast in it are counted): what they handed over is kept.
function E.onReceived(t) Mats.Received(t) end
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
	Mats.Use(t, recipe.reagents, 1)
end
E.OrderMats = function(t) return Mats.Order(t) end
E.ItemLink = function(id) return Mats.ItemLink(id) end
E.MatsText = function(list, links) return Mats.Text(list, links) end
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
		BFF.Print(L["Not cast: you are missing %s."]:format(Mats.Text(list, true)))
		return Mats.Text(list, true), "print"
	end
	local text = (lang == "fr" and "pour %s il me manque : %s" or "for %s i still need: %s"):format(what, Mats.Text(list, true))
	local how = Mats.Tell(t, text, nil, E.SERVICE)
	Mats.SendList(t, list, { recipe.id })
	BFF.Print(L["Told %s what is missing: %s"]:format(tostring(t.short), Mats.Text(list, true)))
	return text, how
end
E.SendList = function(t, list, spells) return Mats.SendList(t, list, spells) end
E.AskLine = function(t, lang) return Mats.AskLine(t, lang) end
E.AskMats = function(t) return Mats.Ask(t) end

-- ---------------------------------------------------------------------------------------------
-- The send icons of a conversation window (the core draws them at the end of the typing line): the book, and the
-- materials of what this customer ordered (the core's, shared with the other professions). The book
-- follows the channel selected in this conversation, just like sending one section.
function E.ChatBook(name, t)
	if type(name) ~= "string" or name == "" then return nil end
	local text = E.BookText((t and t.lang) or BFF.Lang())
	local via = BFF.Chats and BFF.Chats.Route and BFF.Chats.Route(name)
	local how = Mats.Tell(t or { name = name, key = BFF.KeyOf and BFF.KeyOf(name) }, text, via, E.SERVICE)
	if E.ShareBook then E.ShareBook(name) end
	return text, how
end
E.ChatMatsLine = function(t) return Mats.ChatLine(t) end
E.ChatMats = function(_, t) return Mats.Chat(t) end
E.ChatMatsLineOf = function(t, line) return Mats.ChatLineOf(t, line) end
E.ChatMatsOf = function(_, t, line) return Mats.ChatOf(t, line) end
local function bookMenu(name, t)
	local list = {}
	for _, r in pairs(db().bookExtras) do list[#list + 1] = r end
	table.sort(list, function(a, b) return a.name < b.name end)
	local recipes = {}
	for _, r in ipairs(E.known()) do recipes[#recipes + 1] = r end
	for _, r in ipairs(list) do recipes[#recipes + 1] = r end
	local options = Mats.BookMenu(name, t, recipes, function(r) return r.section or E.SlotTitle(r) end, E.SERVICE)
	if E.ShareBook and #E.known() > 0 then
		options[#options + 1] = { text = L["Send only the Shopper's BFF book"], pick = function()
			if E.ShareBook(name) then BFF.Print(L["Book sent to %s."]:format(BFF.FirstName(name) or name))
			else BFF.Print(L["No Shopper's BFF book could be sent. Check your available enchants and try again."]) end
		end }
	end
	return options
end
function E.ChatSends(name, t)
	if #E.known() == 0 and not next(db().bookExtras) then return nil end
	return {
		{ id = "enchBook", icon = "Interface\\Icons\\INV_Misc_Book_11", title = L["Send my Enchanting book"],
			tip = L["Left-click for the game link and a private copy for Shopper's BFF."],
			menuTip = L["Right-click to send a section or just the private book."],
			menu = function() return bookMenu(name, t) end,
			run = function() E.ChatBook(name, t) end },
		Mats.SendIcon(name, t),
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
			local r = known and l.guess and l.amount and recipeOf(l.item)
			local have = r and (r.amount or E.AMOUNT[l.item])
			if have and have ~= l.amount then
				-- they named a number and ours is another ("8% speed on boots", we have 4%): said, so nobody is
				-- invited thinking they get theirs
				cannot[#cannot + 1] = E.describe(l.item, lang, l.amount, r.percent)
					.. (lang == "fr" and " (j'ai " or " (I have ") .. E.say(l.item, lang) .. ")"
			-- what we only guess they mean is not promised
			elseif not (known and l.guess) then list[#list + 1] = E.say(l.item, lang) end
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
-- Price each choice as the Desk will when they order, including customer and location adjustments.
function E.twoWays(line, t)
	if not (line and line.item) or line.mats then return nil end
	if E.price().mode == "free" or not E.Cost(recipeOf(line.item)) then return nil end
	local theirs = BFF.Desk.PriceOf(E.line(line.item, "customer"), t)
	local mine = BFF.Desk.PriceOf(E.line(line.item, "seller"), t)
	if not Pr.customerMats(theirs) or mine.mode ~= "fixed" then return nil end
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
		local theirs, own = E.twoWays(l, t)
		if not theirs then return nil end
		fees = fees + (theirs.mode == "mats_fee" and Pr.required(theirs, 1) or 0)
		mine = mine + Pr.required(own, 1)
	end
	local theirs = fees > 0 and { mode = "mats_fee", amount = fees, placed = true } or { mode = "mats_tip" }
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
	if t and t.cart and E.Cart then E.Cart.Quote(out, t, lang) end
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
local function wantedMaterials(prune)
	local at, list, wanted = {}, {}, 0
	for key, n in pairs(db().want) do
		local recipe = recipeOf(key)
		if not recipe then
			if prune then db().want[key] = nil end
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
	return list, wanted
end
function E.Shopping()
	local list, wanted = wantedMaterials(true)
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
	if not link and E.Browse and E.Browse.Enabled() and #E.known() > 0 then
		link = E.BookText(BFF.Lang())
	elseif not link then
		BFF.Print(L["Open your Enchanting book once more so BFF can link it."])
		return false
	elseif E.Browse then
		link = link .. E.Browse.Hint(BFF.Lang(), true, BFF.Text.MAX_CHAT - #link)
	end
	if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then ChatEdit_InsertLink(link)
	elseif ChatFrame_OpenChat then ChatFrame_OpenChat(link)
	else BFF.Print(link) end
	return true
end
-- Manual shares from a conversation or the player menu. Keep the command visible
-- even if the link needs its own line (the chat queue keeps links intact).
function E.BookText(lang)
	local link, count = E.BookLink(), #E.known()
	local fr = lang == "fr"
	local browse = E.Browse and E.Browse.Enabled() and count > 0
	if link then
		local room = BFF.Text.MAX_CHAT - #link
		if browse then
			local prompt = fr and "Chuchotez !ench pour parcourir le livre ou cliquez sur " or "Whisper !ench to browse or click "
			if #prompt > room then prompt = fr and "Chuchotez !ench " or "Whisper !ench " end
			return prompt .. link
		end
		local prefix = fr and "mes enchantements : " or "my enchants: "
		return #prefix <= room and prefix .. link or link
	end
	local text = fr and ("je fais " .. count .. " enchantements") or ("I do " .. count .. " enchants")
	if browse then
		text = fr and ("Chuchotez !ench pour voir mes " .. count .. " enchantements") or ("Whisper !ench to browse my " .. count .. " enchants")
	end
	local n = 0
	for _, r in ipairs(E.Featured()) do
		local with = text .. (n == 0 and ": " or " ") .. (E.Link(r.id) or ("[" .. r.name .. "]"))
		if #with <= BFF.Text.MAX_CHAT then text, n = with, n + 1 end
		if n == 4 then break end
	end
	return text
end
function E.SendBook(name)
	if type(name) ~= "string" or name == "" then return nil end
	local text = E.BookText(BFF.Lang())
	BFF.Whisper(name, text)
	if E.ShareBook then E.ShareBook(name) end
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
	mod.stockTargets = function() return wantedMaterials(false) end
	mod.SendBook, mod.LinkBook, mod.Shopping, mod.Cost = E.SendBook, E.LinkBook, E.Shopping, E.Cost
end
