-- Mage's BFF: plugs portals, water and food into the BFF core. This file is the game layer of the module.
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["Mage"] = "Mage",
	["Portal?"] = "Portail ?",
	["Water"] = "Eau",
	["Food"] = "Nourriture",
	["per stack"] = "par pile",
	["Conjure %s for %s (%d of %d stacks)"] = "Invoquer : %s pour %s (%d sur %d piles)",
	["Conjure %s for stock (%d of %d stacks)"] = "Invoquer : %s pour le stock (%d sur %d piles)",
	["Open trade with %s"] = "Ouvrir un échange avec %s",
	["Portals"] = "Portails",
	["Teleports (yourself only)"] = "Téléportations (vous seul)",
	["Conjuring"] = "Invocation",
	["Portal: %s"] = "Portail : %s",
	["Teleport: %s"] = "Téléportation : %s",
	["Conjure Water"] = "Invocation d'eau",
	["Conjure Food"] = "Invocation de nourriture",
	["rank %d"] = "rang %d",
	["Level %d mage."] = "Mage niveau %d.",
	["Next portal: %s at level %d."] = "Prochain portail : %s au niveau %d.",
	["rank %d"] = "rang %d", ["Runes of Portals"] = "Runes des portails", ["Runes of Teleportation"] = "Runes de téléportation",
	["You are out of %s."] = "Vous n'avez plus de %s.", ["Only %d %s left."] = "Plus que %d %s.",
	["Stock I keep ready"] = "Le stock que je garde prêt", ["%d stacks"] = "%d piles",
	["When you hold fewer stacks than this and nobody is waiting, the one-key button conjures more. Click for more, right-click for fewer, 0 for never."] = "Quand vous avez moins de piles que cela et que personne n'attend, le bouton en invoque. Clic pour plus, clic droit pour moins, 0 pour jamais.",
	["Mage guide"] = "Guide du mage", ["Conjured water"] = "Eau invoquée", ["Conjured food"] = "Nourriture invoquée", ["Mana gems"] = "Gemmes de mana",
	["Worth collecting"] = "À collectionner", ["Rank %d"] = "Rang %d", ["learn %d"] = "appris au %d", ["use from %d"] = "utilisable au %d",
	["Learned at level %d"] = "Appris au niveau %d", ["The customer must be level %d to use it."] = "Le client doit être niveau %d pour l'utiliser.",
	["Requires level %d"] = "Niveau %d requis", ["Click for the Wowhead link."] = "Cliquez pour le lien Wowhead.",
	["Press Ctrl+C to copy, then paste it in your browser. Esc closes."] = "Ctrl+C pour copier, puis collez dans votre navigateur. Échap pour fermer.",
	["Green: you have it. Grey: not at your level yet. Click a row for its Wowhead link."] = "Vert : vous l'avez. Gris : pas encore à votre niveau. Cliquez sur une ligne pour son lien Wowhead.",
	["There is no portal to Dalaran in the game."] = "Il n'existe pas de portail pour Dalaran dans le jeu.",
})

-- ---------------------------------------------------------------------------------------------
-- What the character is and knows, for Availability.lua. Rebuilt when spells, level or bags change.
local spellKnown
function M.spellKnown(id) return spellKnown(id) end
function spellKnown(id)
	local calls = { IsSpellKnown, IsPlayerSpell, C_SpellBook and C_SpellBook.IsSpellKnown }
	for i = 1, 3 do
		local fn = calls[i]
		if fn then
			local ok, known = pcall(fn, id)
			if ok and known then return true end
		end
	end
	return false
end

-- Could the spell be cast now as far as reagents go? "No mana" still counts as yes. Nil when the game does not say.
local function reagentOk(id)
	local fns = { C_Spell and C_Spell.IsSpellUsable, IsUsableSpell }
	for i = 1, 2 do
		local fn = fns[i]
		if fn then
			local ok, usable, noMana = pcall(fn, id)
			if ok and (usable ~= nil or noMana ~= nil) then return (usable or noMana) and true or false end
		end
	end
	return nil
end

local snapshot
function M.player()
	if snapshot then return snapshot end
	local p = { known = {}, canCast = {} }
	p.level = UnitLevel and UnitLevel("player") or 1
	p.faction = UnitFactionGroup and UnitFactionGroup("player") or nil
	local function note(id, reagent)
		if id and spellKnown(id) then
			p.known[id] = true
			if reagent then
				local ok = reagentOk(id)
				if ok ~= nil then p.canCast[id] = ok end
			end
		end
	end
	for _, d in pairs(M.DEST) do
		note(d.portal, true)
		note(d.teleport, true)
	end
	for _, id in ipairs(M.CONJURE_WATER) do note(id) end
	for _, id in ipairs(M.CONJURE_FOOD) do note(id) end
	snapshot = p
	return p
end
local function forget()
	snapshot = nil
	if BFF.UI then BFF.UI.Refresh() end
end

-- The capital we stand in (its code), or nil.
local hereKnown, hereMap, hereZone, hereCode
function M.here()
	local id
	if C_Map and C_Map.GetBestMapForUnit then
		local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
		if ok then id = map end
	end
	local zone = GetRealZoneText and GetRealZoneText() or nil
	-- asked for every chat line: the answer for the same map and zone is the same
	if hereKnown and id == hereMap and zone == hereZone then return hereCode end
	local found
	for code, d in pairs(M.DEST) do
		if (id and d.map == id) or (zone and zone:lower() == d.name:lower()) then found = code break end
	end
	hereKnown, hereMap, hereZone, hereCode = true, id, zone, found
	return found
end

-- Words for what we say to customers, in their language (the interface language can differ).
local SAY = {
	en = { portalTo = "a portal to %s", portal = "a portal", water = "water", food = "food", portals = "portals to %s",
		waterFood = "water & food" },
	fr = { portalTo = "un portail pour %s", portal = "un portail", water = "de l'eau", food = "de la nourriture",
		portals = "des portails pour %s", waterFood = "eau & nourriture" },
}
local function say(lang) return SAY[lang] or SAY.en end

local function describe(line, lang)
	local w = say(lang)
	if line.service == "portal" then
		if line.item then return w.portalTo:format(M.destName(line.item, lang)) end
		return w.portal
	end
	if M.SCROLL[line.service] then return M.scrollDescribe(line, lang) end
	local s = line.service == "water" and w.water or w.food
	s = line.qty and (s .. " x" .. line.qty) or s
	if line.gift then s = s .. (lang == "fr" and " (cadeau)" or " (gift)") end
	return s .. M.progress(line, lang) -- "water x20 (6 of 20 given)"
end

local function spellName(id)
	if C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, id)
		if ok and n then return n end
	end
	if GetSpellInfo then
		local ok, n = pcall(GetSpellInfo, id)
		if ok and type(n) == "string" then return n end
	end
	return nil
end
M.spellName = spellName
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local function spellIcon(id)
	local fns = { C_Spell and C_Spell.GetSpellTexture, GetSpellTexture }
	for i = 1, 2 do
		local fn = fns[i]
		if fn and id then
			local ok, tex = pcall(fn, id)
			if ok and tex then return tex end
		end
	end
	return QUESTION
end

-- The short form for the desk: an icon and one or two words ("Darnassus", "Water x2").
local function short(line, lang)
	if line.service == "portal" then
		local d = line.item and M.DEST[line.item]
		return spellIcon(d and (d.portal or d.teleport) or M.DEST.SW.portal), d and M.destName(line.item, lang) or L["Portal?"]
	end
	if M.SCROLL[line.service] then return M.scrollShort(line) end
	local water = line.service == "water"
	local label = water and L["Water"] or L["Food"]
	if M.isBulk(line) then label = label .. " " .. (line.given or 0) .. "/" .. (line.qty or 1) -- "Water 6/20"
	elseif line.qty then label = label .. " x" .. line.qty end
	if line.gift then label = label .. " (" .. L["gift"] .. ")" end
	if line.refused then label = label .. " (" .. L["share used"] .. ")" end
	return spellIcon(water and M.CONJURE_WATER[1] or M.CONJURE_FOOD[1]), label
end
M.spellIcon = spellIcon

-- ---------------------------------------------------------------------------------------------
-- Carrying a ticket out

local SUPPLY, keep, customerLevel = M.SUPPLY, M.keep, M.customerLevel -- Supply.lua

-- The conjure cast for a supply. With a customer level, the best rank that customer can actually drink or eat:
-- a level 20 cannot use level 45 water. A lower rank is cast by its spell ID, the best one by name.
local function conjureAction(kind, text, level)
	local s = SUPPLY[kind]
	local list, p = M[s.spells], M.player()
	local best, rank = M.conjureRank(list, p), M.rankFor(list, p, level)
	if best and rank and rank < best then
		return { kind = "spell", spell = list[rank], spellID = list[rank], icon = spellIcon(list[rank]), text = text .. "  |cff999999" .. L["rank %d"]:format(rank) .. "|r" }
	end
	local id = list[1]
	return { kind = "spell", spell = spellName(id), spellID = best and list[best] or id, icon = spellIcon(id), text = text }
end

-- Reagents: how many runes are in the bags. Shown on the bar and on the Mage tab; a warning when they run low.
local function itemCount(id)
	local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
	if not fn then return nil end
	local ok, n = pcall(fn, id)
	return ok and tonumber(n) or nil
end
local function itemIcon(id, fallback)
	local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local ok, icon = pcall(function() return fn and fn(id) end)
	return ok and icon or fallback
end
local LOW_RUNES, warned = 3, {}
local function gauges()
	local p, out = M.player(), {}
	local anyPortal, anyTeleport = false, false
	for _, d in pairs(M.DEST) do
		anyPortal = anyPortal or (d.portal and p.known[d.portal])
		anyTeleport = anyTeleport or (d.teleport and p.known[d.teleport])
	end
	local function add(known, id, label, fallback)
		local n = known and itemCount(id)
		if not n then return end
		out[#out + 1] = { icon = itemIcon(id, fallback), count = n, label = L[label], low = n <= LOW_RUNES }
		if n <= LOW_RUNES and (warned[id] or 99) > n then
			BFF.Print(n == 0 and L["You are out of %s."]:format(L[label]) or L["Only %d %s left."]:format(n, L[label]))
		end
		warned[id] = n
	end
	add(anyPortal and BFF.Desk.Sells("portal"), M.RUNE_PORTALS, "Runes of Portals", "Interface\\Icons\\INV_Misc_Rune_06")
	add(anyTeleport, M.RUNE_TELEPORT, "Runes of Teleportation", "Interface\\Icons\\INV_Misc_Rune_07")
	return out
end

-- The next step for this ticket: go to them if they are stuck, conjure what is missing, hand it over (six stacks a
-- trade; a larger order takes several), then the portal (they leave through it).
local function step(t)
	local scroll = M.scrollStep(t)
	if scroll then return scroll end
	local level, batch = customerLevel(t), M.batch(t)
	local want, gifts, bulk = {}, #batch > 0, nil
	for _, b in ipairs(batch) do
		want[b.line.service] = (want[b.line.service] or 0) + b.n
		gifts = gifts and b.line.gift and true or false
		if M.isBulk(b.line) then bulk = b.line end
	end
	for _, kind in ipairs({ "water", "food" }) do
		if want[kind] then
			local s = SUPPLY[kind]
			local have = #BFF.FindStacks(M.usableItems(M[s.items], level))
			if have < want[kind] then
				local a = conjureAction(kind, L["Conjure %s for %s (%d of %d stacks)"]:format(L[s.label]:lower(), t.short, have, want[kind]), level)
				local block = M.castBlock(a.spellID)
				-- bags full with something to hand over: give that first, it makes room
				if not (block and block.bagsFull and have > 0) then return block or a end
			end
		end
	end
	if #batch > 0 or M.wantsBoxTrade(t) then
		local text = L["Open trade with %s"]:format(t.short)
		if gifts then
			local b = batch[1]
			text = L["Gift: %d %s for %s"]:format(b.n, L[SUPPLY[b.line.service].label]:lower(), t.short)
		elseif #batch == 0 then
			text = L["Open trade with %s for the lockbox"]:format(t.short)
		elseif bulk then
			text = text .. "  |cff999999" .. L["%d of %d given"]:format(bulk.given or 0, bulk.qty or 1) .. "|r"
		end
		return { kind = "trade", icon = "Interface\\Icons\\INV_Misc_Coin_02", text = text, gift = gifts or nil }
	end
	for _, l in ipairs(BFF.Desk.Open(t)) do
		if l.service == "portal" and l.item then
			local d = M.DEST[l.item]
			return { kind = "spell", spell = spellName(d.portal), icon = spellIcon(d.portal), service = "portal", item = l.item,
				shareName = M.destName(l.item, BFF.Lang()),
				text = L["Portal: %s"]:format(M.destName(l.item, BFF.Lang())) .. "  -  " .. t.short }
		end
	end
	return nil
end

local PORTAL_OF = {}
for code, d in pairs(M.DEST) do
	if d.portal then PORTAL_OF[d.portal] = code end
end

-- The teleport and portal spells of a city (code "SW", "IF", ...): spell ID, spell name, known. For bars and macros.
function M.TeleportSpell(code)
	local d = M.DEST[code]
	if not (d and d.teleport) then return nil end
	return d.teleport, spellName(d.teleport), spellKnown(d.teleport)
end
function M.PortalSpell(code)
	local d = M.DEST[code]
	if not (d and d.portal) then return nil end
	return d.portal, spellName(d.portal), spellKnown(d.portal)
end

-- Rune of Portals: 20 silver at a reagent vendor. That is the Classic price: wowhead.com/forever item=17032 lists
-- the vendors but no price, and the game API gives no buy price away from a merchant. Confirmed 2026-12-07: 20s in Classic (warcraft.wiki.gg, which lists the rune for Classic and Forever alike).
M.RUNE_PORTALS_PRICE = 2000
local function onSpell(spellID)
	local code = PORTAL_OF[spellID]
	if not code then return nil end
	-- a portal opened for a customer cost us a rune: booked for the net income
	if BFF.Customers and BFF.Customers.Cost and BFF.Desk.Sharers and #BFF.Desk.Sharers("portal", code) > 0 then
		BFF.Customers.Cost(M.RUNE_PORTALS_PRICE, "rune", "portal")
	end
	-- lasts: the portal stays open a minute; who joins meanwhile is covered, who misses it gets it again
	return { service = "portal", item = code, lasts = M.PORTAL_LASTS or 60 }
end

-- Nobody to serve right now: conjure ahead for the orders on their way and keep the stock up (the plan of
-- Supply.lua), drinking first when the mana does not pay for the next cast.
local function idleStep()
	local plan = M.plan()
	for _, kind in ipairs({ "water", "food" }) do
		local k, s = plan.kinds[kind], SUPPLY[kind]
		if k and k.casts > 0 and BFF.Desk.Sells(kind) then
			local a = conjureAction(kind, L["Conjure %s for stock (%d of %d stacks)"]:format(L[s.label]:lower(), k.have, k.have + k.casts))
			return M.castBlock(a.spellID) or a
		end
	end
	return nil
end

-- What a line costs, when it is not simply the service's price: the per-city price of Prices.lua, a gift, or free
-- supply for the guild and raid.
local FREE = { mode = "free" }
local function priceOf(line, t)
	local own = M.PriceOverride and M.PriceOverride(line, t)
	if type(own) == "table" then return own end
	if line.gift or (line.raidFree and M.cfg().raid.on) then return FREE end
	return nil
end
M.priceOf = priceOf

-- Every city we can open a portal to right now. The one we stand in is included: the person asking may be
-- somewhere else, and where we stand changes all the time.
function M.openDests(lang)
	local p, names = M.player(), {}
	for _, code in ipairs(M.DEST_ORDER) do
		if M.portalState(code, p) == "ready" then names[#names + 1] = M.destName(code, lang) end
	end
	return names
end

-- Chat links of the portal spells we can cast now, plain names where the game gives no link: for {portals}.
function M.portalLinks(lang)
	local p, out = M.player(), {}
	for _, code in ipairs(M.DEST_ORDER) do
		if M.portalState(code, p) == "ready" then
			local id, link = M.DEST[code].portal, nil
			local fns = { C_Spell and C_Spell.GetSpellLink, GetSpellLink }
			for i = 1, 2 do
				if fns[i] and not link then
					local ok, l = pcall(fns[i], id)
					if ok and type(l) == "string" and l ~= "" then link = l end
				end
			end
			out[#out + 1] = link or spellName(id) or M.destName(code, lang)
		end
	end
	return out
end

-- "portals to Stormwind / Ironforge (20s + tip if you like), water & food (tips welcome)"
local function offer(lang)
	local w, Pr, D, parts = say(lang), BFF.Pricing, BFF.Desk, {}
	local p = M.player()
	if D.Sells("portal") then
		local names = M.openDests(lang)
		if #names > 0 then
			parts[#parts + 1] = w.portals:format(table.concat(names, " / ")) .. " (" .. Pr.phrase(D.Price("portal"), lang) .. ")"
		end
	end
	local water = D.Sells("water") and M.conjureRank(M.CONJURE_WATER, p)
	local food = D.Sells("food") and M.conjureRank(M.CONJURE_FOOD, p)
	local pw, pf = Pr.phrase(D.Price("water"), lang), Pr.phrase(D.Price("food"), lang)
	if water and food and pw == pf then
		parts[#parts + 1] = w.waterFood .. " (" .. pw .. ")"
	else
		if water then parts[#parts + 1] = w.water .. " (" .. pw .. ")" end
		if food then parts[#parts + 1] = w.food .. " (" .. pf .. ")" end
	end
	M.scrollOffer(lang, parts)
	return table.concat(parts, ", ")
end

-- ---------------------------------------------------------------------------------------------
-- The Mage tab: the availability board. Two columns that follow the window's width.
local board = {}
-- One row: spell icon, name, and the state at the right edge. get() -> label, state, unlock level, note, spell ID.
local function addRow(col, y, get)
	local index = #board + 1
	local row = BFF.UI.Row(col, 28, index)
	row:SetPoint("TOPLEFT", 0, y)
	row:SetPoint("RIGHT")
	local icon = row:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("LEFT", 4, 0)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local state = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	state:SetPoint("RIGHT", -8, 0)
	state:SetJustifyH("RIGHT")
	local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	name:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	name:SetPoint("RIGHT", state, "LEFT", -8, 0)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	board[index] = function()
		local label, st, unlock, note, spell = get()
		local ready = st == "ready"
		name:SetText(label .. (note and ("  |cff999999" .. note .. "|r") or ""))
		state:SetText(BFF.Radar.StateColored(st, unlock))
		icon:SetTexture(spellIcon(spell))
		if icon.SetDesaturated then icon:SetDesaturated(not ready) end
		icon:SetAlpha(ready and 1 or 0.55)
		name:SetAlpha(ready and 1 or 0.75)
		row.tipTitle = label
		row.tipText = (BFF.Radar.StateText(st, unlock)) .. (note and ("\n" .. note) or "")
	end
	return y - 28
end

local function buildPage(f)
	local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
	local left = CreateFrame("Frame", nil, f)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -10, 0)
	local right = CreateFrame("Frame", nil, f)
	right:SetPoint("TOPLEFT", f, "TOP", 10, 0)
	right:SetPoint("BOTTOMRIGHT")

	local y = BFF.UI.Section(left, L["Portals"], -2)
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		if d.noPortal or not d.faction or d.faction == faction then
			y = addRow(left, y, function()
				local st, unlock = M.portalState(code, M.player())
				return L["Portal: %s"]:format(M.destName(code, BFF.Lang())), st, unlock,
					d.noPortal and L["There is no portal to Dalaran in the game."] or nil, d.portal or d.teleport
			end)
		end
	end
	y = BFF.UI.Section(left, L["Conjuring"], y - 14)
	local function conjure(label, list, first)
		y = addRow(left, y, function()
			local p = M.player()
			local st, unlock = M.conjureState(list, first, p)
			local rank = M.conjureRank(list, p)
			return L[label], st, unlock, rank and L["rank %d"]:format(rank) or nil, list[rank or 1]
		end)
	end
	conjure("Conjure Water", M.CONJURE_WATER, M.WATER_FIRST_LEVEL)
	conjure("Conjure Food", M.CONJURE_FOOD, M.FOOD_FIRST_LEVEL)

	y = BFF.UI.Section(left, L["Stock I keep ready"], y - 12)
	local x = 4
	for _, kind in ipairs({ "water", "food" }) do
		local s = SUPPLY[kind]
		local b = CreateFrame("Button", nil, left, "UIPanelButtonTemplate")
		b:SetSize(150, 22)
		b:SetPoint("TOPLEFT", x, y)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(_, btn)
			BFF.db.mage = BFF.db.mage or {}
			BFF.db.mage[s.keep] = (keep(s.keep) + (btn == "RightButton" and -1 or 1)) % 7
			BFF.Signal("DESK_CHANGED")
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(L["Stock I keep ready"])
			GameTooltip:AddLine(L["When you hold fewer stacks than this and nobody is waiting, the one-key button conjures more. Click for more, right-click for fewer, 0 for never."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		board[#board + 1] = function() b:SetText(L[s.label] .. ": " .. L["%d stacks"]:format(keep(s.keep))) end
		x = x + 158
	end
	local yLeft = y - 26

	y = BFF.UI.Section(right, L["Teleports (yourself only)"], -2)
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		if not d.faction or d.faction == faction then
			y = addRow(right, y, function()
				local st, unlock = M.teleportState(code, M.player())
				return L["Teleport: %s"]:format(M.destName(code, BFF.Lang())), st, unlock, nil, d.teleport
			end)
		end
	end
	M.buildExtras(left, right, yLeft, y, board) -- the plan, the switches, unlocks and prices (Supply.lua)
end

local function refreshPage()
	for _, fn in ipairs(board) do fn() end
	if M.RefreshTabExtras then M.RefreshTabExtras() end
end

-- The line above the page: "Level 43 Alliance mage. Next: Portal: Darnassus at level 50."
local function pageStatus()
	local p = M.player()
	local best, bestCode
	for _, code in ipairs(M.DEST_ORDER) do
		local st, unlock = M.portalState(code, p)
		if st == "level" and (not best or unlock < best) then best, bestCode = unlock, code end
	end
	local s = L["Level %d mage."]:format(p.level or 0)
	for _, g in ipairs(gauges()) do
		s = s .. "  " .. (g.low and "|cffff4c4c" or "") .. g.label .. ": " .. g.count .. (g.low and "|r" or "")
	end
	if best then
		s = s .. " " .. L["Next portal: %s at level %d."]:format(M.destName(bestCode, BFF.Lang()), best)
	end
	return s
end

local MODES = { "free", "tips", "fixed", "fixed_tip" }
-- what this module sells: shown in Settings with a switch and a price each. The scroll services join the list
-- while their scroll is in the bags (Scrolls.lua).
M.services = {
	{ id = "portal", title = L["Portals"], icon = spellIcon(M.DEST.SW.portal), price = { mode = "tips" }, modes = MODES, unclear = true },
	{ id = "water", title = L["Water"], icon = spellIcon(M.CONJURE_WATER[1]), price = { mode = "tips" }, modes = MODES, per = L["per stack"] },
	{ id = "food", title = L["Food"], icon = spellIcon(M.CONJURE_FOOD[1]), price = { mode = "tips" }, modes = MODES, per = L["per stack"] },
}
BFF.RegisterModule({
	id = "mage",
	title = L["Mage"],
	usable = function()
		local _, class = UnitClass("player")
		return class == "MAGE"
	end,
	services = M.services,
	-- the raid icon "Find me" puts over our own head: never given to a customer (core, Marks.lua)
	ownMark = function() return tonumber(M.FindMeCfg().icon) end,
	-- every service a mage sells, for a community's "what we cover" (whoever is playing now)
	catalogue = { M.services[1], M.services[2], M.services[3] },
	parseOpts = function()
		return { here = M.here(), canOpen = function(code) return M.portalState(code, M.player()) == "ready" end }
	end,
	verdict = function(line)
		if M.SCROLL[line.service] then return M.scrollState(line) end
		local state, unlock = M.lineState(line, M.player())
		if state == "ready" and M.raidJudge(line) then return "allowance" end -- their share of the raid supply is used up
		return state, unlock
	end,
	needsAnswer = function(line) return line.service == "portal" and not line.item end,
	effort = function(line)
		if M.SCROLL[line.service] then return line.service == "cometo" and 30 or 15 end
		return line.service == "portal" and 15 or 20 * math.min(M.TRADE_SLOTS, M.left(line))
	end,
	priceOf = priceOf,
	describe = describe,
	short = short,
	step = step,
	whereFrom = function(text, line) return M.whereFrom(text, line) end,
	-- a customer of the group is in another city and we go to them: our own teleport there, when we know it
	travelStep = function(place, text)
		for _, d in pairs(M.DEST) do
			if d.map == place and d.teleport and spellKnown(d.teleport) then
				return { kind = "spell", spell = spellName(d.teleport), spellID = d.teleport, icon = spellIcon(d.teleport), text = text }
			end
		end
		return nil
	end,
	idleStep = idleStep,
	tradeItems = M.tradeItems,
	onSpell = onSpell,
	gauges = gauges,
	onCastStart = function(spellID)
		local code = PORTAL_OF[spellID]
		return code and { dest = M.destName(code, BFF.Lang()) } or nil
	end,
	onTradeGiven = M.onTradeGiven,
	offer = offer,
	-- {dests} the cities we can open, {portals} the same as spell links, {where} where to find us (FindMe.lua)
	tokens = function(lang)
		return { dests = table.concat(M.openDests(lang), ", "), portals = table.concat(M.portalLinks(lang), " "),
			where = M.WhereToken and M.WhereToken(lang) or nil }
	end,
	buildPage = buildPage,
	-- with the trade open and their lockbox in it: the unlock scroll is the next thing to click
	tradeStep = function(t)
		local gift = M.giftStep and M.giftStep(t)
		if gift then return gift end
		if not (M.wantsBoxTrade and M.wantsBoxTrade(t) and M.scrollCount and M.scrollCount("lockbox") > 0) then return nil end
		return { kind = "item", itemUse = "item:" .. M.SCROLL.lockbox.item, icon = M.SCROLL.lockbox.icon, service = "lockbox",
			text = L["Unlock %s's box: click here, then the box in the bottom slot"]:format(t.short) }
	end,
	openOptions = function() if M.OpenOptions then M.OpenOptions() end end,
	optionsText = L["Portal bar and mage extras (show, hide, size, restock)"],
	optionsTip = L["Opens the mage options: the portal bar, rune restocking, find-me. Also /magebff."],
	pageOrder = 95, pageMinH = 520, -- reference tabs sit behind Settings
	refreshPage = refreshPage,
	pageStatus = pageStatus,
})

BFF.On("SPELLS_CHANGED", forget)
BFF.On("PLAYER_LEVEL_UP", forget)
BFF.On("BAG_UPDATE_DELAYED", forget)
BFF.On("PLAYER_ENTERING_WORLD", forget)
