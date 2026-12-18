-- Two services from the mage scrolls of WoW Forever. What the scrolls do, from Method's "Mage Comprehension and Study
-- Guide in WoW Forever" (both listed at Comprehension 50) and warcraft.wiki.gg, checked 2026-12-07:
--   Scroll of Liminal Passage (item 213548): "Teleport to a party member. Both you and the target must be resting at
--     an inn or city." It moves the MAGE to the customer; it is not a summon. So the service is "I come to you": a
--     player without a hearthstone who stands in an inn or a city invites us, we go to them and open the portal there.
--   Scroll of Khadgar's Unlocking (item 277492): "Magically open a lock of difficulty 125 or lower." Level 25. Used
--     on a lockbox while it lies in the bottom ("will not be traded") slot of the trade window.
-- Not confirmed for Forever: cooldowns, whether a scroll is used up, and that the unlock can target the trade slot
-- (Portal Forever, MIT, does it the same way). Loaded before Module.lua.
local ADDON, M = ...
local BFF = BFF
local L = BFF.L
local T, P = BFF.Text, BFF.Parser

BFF.AddStrings("frFR", {
	["Lockbox opening"] = "Ouverture de coffres",
	["Come to you"] = "Je viens à vous",
	["Lockbox"] = "Coffre",
	["Come to"] = "Rejoindre",
	["Go to %s with the Scroll of Liminal Passage (%d left)"] = "Rejoindre %s avec le Parchemin de passage liminal (%d restants)",
	["Go into an inn or a city to use the scroll for %s"] = "Entrez dans une auberge ou une ville pour utiliser le parchemin pour %s",
	["Open trade with %s for the lockbox"] = "Ouvrir un échange avec %s pour le coffre",
	["Unlock %s's box: click here, then the box in the bottom slot"] = "Ouvrir le coffre de %s : cliquez ici, puis le coffre dans la case du bas",
	["Go to %s (scroll)"] = "Rejoindre %s (parchemin)",
	["Scroll of Khadgar's Unlocking: %d (lockboxes up to lock level %d)"] = "Parchemin de déverrouillage de Khadgar : %d (coffres jusqu'au niveau de serrure %d)",
	["Scroll of Liminal Passage: %d (go to a party member, both resting)"] = "Parchemin de passage liminal : %d (rejoindre un membre du groupe, tous deux au repos)",
	["Switch these services on in Settings."] = "Activez ces services dans les Réglages.",
})

-- maxLock: the scroll's limit. minLevel: the level its tooltip asks for.
M.SCROLL = {
	lockbox = { item = 277492, name = "Scroll of Khadgar's Unlocking", icon = "Interface\\Icons\\INV_Scroll_06", maxLock = 125, minLevel = 25 },
	cometo = { item = 213548, name = "Scroll of Liminal Passage", icon = "Interface\\Icons\\INV_Scroll_03" },
}
local ORDER = { "lockbox", "cometo" }

local function now() return GetTime and GetTime() or 0 end
function M.scrollCount(kind)
	local s = M.SCROLL[kind]
	local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
	if not (s and fn) then return 0 end
	local ok, n = pcall(fn, s.item)
	return ok and tonumber(n) or 0
end
local function scrollIcon(kind)
	local s = M.SCROLL[kind]
	local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
	local ok, icon = pcall(function() return fn and fn(s.item) end)
	return ok and icon or s.icon
end

-- ---------------------------------------------------------------------------------------------
-- Words
local BOX_WORDS = { "lockbox", "lockboxes", "lock box", "lock boxes", "junkbox", "junkboxes", "lockpick", "lockpicking",
	"lockpicker", "lock pick", "pick lock", "picklock", "unlock box", "unlock my box", "unlock a box", "locked box",
	"locked chest", "open box", "open my box", "open a box",
	"crocheter", "crochetage", "crocheteur", "coffre fort", "coffres forts", "coffret", "coffre verrouille",
	"ouvrir coffre", "ouvrir mon coffre", "ouvrir un coffre", "boite verrouillee", "deverrouiller" }
local STUCK_PHRASES = { "no hearthstone", "no hearth", "no hs", "hs on cd", "hs is on cd", "hearth on cd", "hearthstone on cd",
	"come to me", "come get me", "come pick me", "pick me up", "im stuck", "i m stuck", "i am stuck", "stuck in", "stuck at",
	"pas de pierre de foyer", "pas de pierre", "pierre de foyer en cd", "pierre en cd", "viens me chercher",
	"venir me chercher", "viens a moi", "venir a moi", "suis coince", "suis coincee", "suis bloque", "suis bloquee",
	"coince a", "bloque a" }
local STUCK_WORDS = { "stuck", "coince", "coincee", "bloque", "bloquee" }
local MAGE_HINTS = { "mage", "mages", "port", "portal", "portail", "tp", "teleport" }
P.AddFrenchHints({ "coffre", "coffres", "coffret", "crocheter", "crochetage", "coince", "coincee", "bloque", "bloquee", "pierre" })

-- "LF lockpick", "can you open my lockbox?", "crocheter coffre svp" -> a lockbox line.
-- "stuck in Gadgetzan, no hs" (to us), "any mage? stuck at Booty Bay" -> a come-to-you line.
function M.matchScrolls(ctx, lines)
	local t, direct = ctx.t, ctx.direct
	-- "Need someone to open my lockbox for tips" offers payment.
	-- Never relax the rejection for a seller advertising their own service.
	if ctx.rejected and not direct then
		if not (t:find("^ need ") or t:find("^ lf ")) or not t:find(" to open ") then return end
		local rest, removed = t:gsub(" for tips? ", " ", 1)
		if removed == 0 or T.hasAny(rest, P.words.reject) then return end
	end
	-- Mixed English/French requests can put a count between the verb and the box.
	local openBox = t:find(" coffre", 1, true) and (t:find(" open %d* ?coffres? ") or t:find(" ouvrir %d* ?coffres? "))
	if (openBox or T.hasAny(t, BOX_WORDS)) and (direct or ctx.asks) and not (direct and ctx.rejected) then
		lines[#lines + 1] = { service = "lockbox", module = "mage" }
	end
	local stuck = T.hasAny(t, STUCK_PHRASES) or T.hasAny(t, STUCK_WORDS)
	if stuck and not ctx.rejected and (direct or T.hasAny(t, MAGE_HINTS)) then
		lines[#lines + 1] = { service = "cometo", module = "mage" }
	end
end
P.AddMatcher("magescrolls", M.matchScrolls)

-- ---------------------------------------------------------------------------------------------
-- Can I do it: by the scrolls in the bags.
function M.scrollState(line)
	local s = M.SCROLL[line.service]
	if not s then return nil end
	if M.scrollCount(line.service) <= 0 then return "reagent" end
	local level = UnitLevel and UnitLevel("player") or 60
	if s.minLevel and level < s.minLevel then return "level", s.minLevel end
	return "ready"
end

local SAY = {
	en = { lockbox = "lockbox opening", cometo = "coming to you", offerBox = "lockboxes opened, lock level %d or lower (%s)",
		offerCome = "stuck in an inn or city without a hearthstone? I come to you (%s)" },
	fr = { lockbox = "l'ouverture du coffre", cometo = "venir à toi", offerBox = "ouverture de coffres, serrure niveau %d ou moins (%s)",
		offerCome = "coincé dans une auberge ou une ville sans pierre de foyer ? je viens à toi (%s)" },
}
function M.scrollDescribe(line, lang) return (SAY[lang] or SAY.en)[line.service] end
function M.scrollShort(line)
	return scrollIcon(line.service), line.service == "lockbox" and L["Lockbox"] or L["Come to"]
end
function M.scrollOffer(lang, parts)
	local w, D = SAY[lang] or SAY.en, BFF.Desk
	if D.Sells("lockbox") and M.scrollState({ service = "lockbox" }) == "ready" then
		parts[#parts + 1] = w.offerBox:format(M.SCROLL.lockbox.maxLock, BFF.Pricing.phrase(D.Price("lockbox"), lang))
	end
	if D.Sells("cometo") and M.scrollState({ service = "cometo" }) == "ready" then
		parts[#parts + 1] = w.offerCome:format(BFF.Pricing.phrase(D.Price("cometo"), lang))
	end
end

-- The service entries, kept in the module's list only while the scroll is in the bags.
local ENTRY = {
	lockbox = { id = "lockbox", title = L["Lockbox opening"], icon = M.SCROLL.lockbox.icon, price = { mode = "tips" }, modes = { "free", "tips", "fixed", "fixed_tip" } },
	cometo = { id = "cometo", title = L["Come to you"], icon = M.SCROLL.cometo.icon, price = { mode = "tips" }, modes = { "free", "tips", "fixed", "fixed_tip" } },
}
function M.syncScrollServices(services)
	services = services or M.services
	if not services then return false end
	local changed = false
	for _, kind in ipairs(ORDER) do
		local at
		for i, s in ipairs(services) do
			if s.id == kind then at = i end
		end
		local held = M.scrollCount(kind) > 0
		if held and not at then
			services[#services + 1] = ENTRY[kind]
			changed = true
		elseif not held and at then
			table.remove(services, at)
			changed = true
		end
	end
	return changed
end

-- Lines for the Mage tab.
function M.scrollLines()
	local out = {}
	local box, come = M.scrollCount("lockbox"), M.scrollCount("cometo")
	if box > 0 then out[#out + 1] = L["Scroll of Khadgar's Unlocking: %d (lockboxes up to lock level %d)"]:format(box, M.SCROLL.lockbox.maxLock) end
	if come > 0 then out[#out + 1] = L["Scroll of Liminal Passage: %d (go to a party member, both resting)"]:format(come) end
	if #out > 0 and not (BFF.Desk.Sells("lockbox") or BFF.Desk.Sells("cometo")) then out[#out + 1] = "|cff999999" .. L["Switch these services on in Settings."] .. "|r" end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Carrying them out
local function openLine(t, service)
	for _, l in ipairs(BFF.Desk.Open(t)) do
		if l.service == service then return l end
	end
	return nil
end
M.openLine = openLine

local function near(unit)
	if not (unit and CheckInteractDistance) or (InCombatLockdown and InCombatLockdown()) then return false end
	local ok, close = pcall(CheckInteractDistance, unit, 4)
	return ok and close == true
end
local function resting()
	if not IsResting then return true end
	local ok, r = pcall(IsResting)
	return not ok or r and true or false
end

local function served(t, line)
	line.done = true
	local day = BFF.Customers.Day()
	day[line.service] = (day[line.service] or 0) + 1
	if C_Timer and C_Timer.After then C_Timer.After(0, function() BFF.Desk.Advance(t) end) else BFF.Desk.Advance(t) end
end

-- The step for a come-to-you line: use the scroll on the customer (they are in our group). Standing next to them
-- already means we have arrived. kind = "item": itemUse and unit are for a secure button of type "item".
function M.scrollStep(t)
	local l = openLine(t, "cometo")
	if not l then return nil end
	if near(t.unit) then
		served(t, l)
		return nil
	end
	local icon = scrollIcon("cometo")
	if not resting() then
		return { kind = "idle", blocked = true, icon = icon, text = L["Go into an inn or a city to use the scroll for %s"]:format(t.short) }
	end
	return { kind = "item", itemUse = "item:" .. M.SCROLL.cometo.item, unit = t.unit, icon = icon, service = "cometo",
		text = L["Go to %s with the Scroll of Liminal Passage (%d left)"]:format(t.short, M.scrollCount("cometo")) }
end
-- Does this ticket need the trade window for a lockbox?
function M.wantsBoxTrade(t) return openLine(t, "lockbox") ~= nil end

-- A scroll was used: the line it served is done. One ticket only (the trade partner for a lockbox).
local lastUsed = {}
function M.scrollUsed(kind)
	if now() - (lastUsed[kind] or -100) < 3 then return end
	lastUsed[kind] = now()
	local tr = BFF.Trade and BFF.Trade.Current()
	local pick = kind == "lockbox" and tr and tr.ticket and openLine(tr.ticket, kind) and tr.ticket or nil
	for _, t in ipairs(not pick and BFF.queue and BFF.Desk.Queue() or {}) do
		if t.unit and openLine(t, kind) then pick = t break end
	end
	if pick then served(pick, openLine(pick, kind)) end
	return pick
end

-- The spell a scroll casts, to recognise it in UNIT_SPELLCAST_SUCCEEDED.
local function scrollSpell(kind)
	local fn = (C_Item and C_Item.GetItemSpell) or GetItemSpell
	if not fn then return nil end
	local ok, name, id = pcall(fn, M.SCROLL[kind].item)
	return ok and id or nil, ok and name or nil
end
function M.onScrollSpell(spellID)
	for _, kind in ipairs(ORDER) do
		if spellID and scrollSpell(kind) == spellID then return M.scrollUsed(kind) end
	end
end

-- ---------------------------------------------------------------------------------------------
-- A secure button of our own for the scrolls: the core bar casts spells only. It sits under the trade window for a
-- lockbox, at the top of the screen for a come-to-you. Shown, hidden and aimed out of combat only.
local button
function M.scrollWant()
	local tr = BFF.Trade and BFF.Trade.Current()
	if tr and tr.ticket and TradeFrame and TradeFrame:IsShown() then
		if openLine(tr.ticket, "lockbox") and M.scrollCount("lockbox") > 0 then
			return { itemUse = "item:" .. M.SCROLL.lockbox.item, trade = true, ticket = tr.ticket,
				text = L["Unlock %s's box: click here, then the box in the bottom slot"]:format(tr.ticket.short) }
		end
		return nil
	end
	for _, t in ipairs(BFF.queue and BFF.Desk.Queue() or {}) do
		if t.stage == "ready" and not t.held and openLine(t, "cometo") then
			local a = M.scrollStep(t)
			if a and a.kind == "item" then return { itemUse = a.itemUse, unit = a.unit, ticket = t, text = L["Go to %s (scroll)"]:format(t.short) } end
		end
	end
	return nil
end
local toldBox = {}
function M.scrollButtonUpdate()
	if InCombatLockdown and InCombatLockdown() then return end
	local want = M.scrollWant()
	if not want then
		if button then button:Hide() end
		return
	end
	if not button then
		button = CreateFrame("Button", "BFFMageScrollButton", UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
		button:SetSize(380, 24)
		button:RegisterForClicks("AnyUp", "AnyDown")
		M.scrollButton = button
	end
	button:SetAttribute("type", "item")
	button:SetAttribute("item", want.itemUse)
	button:SetAttribute("unit", want.unit)
	button:SetText(want.text)
	button:ClearAllPoints()
	if want.trade then button:SetPoint("TOP", TradeFrame, "BOTTOM", 0, -4) else button:SetPoint("TOP", UIParent, "TOP", 0, -160) end
	button:Show()
	-- opt-in: tell them once where the box goes
	local t = want.ticket
	if want.trade and BFF.db.msgOn.lockboxParty and BFF.Desk.Auto() >= 2 and now() - (toldBox[t.key] or -1000) > 120 then
		toldBox[t.key] = now()
		BFF.GroupSay(BFF.Fill(BFF.Msg("lockboxParty", t.lang), { name = t.short }), t.name)
	end
end

local counts = {}
BFF.Listen("READY", function()
	-- off until the user switches them on (the core seeds every new service as on)
	local c = M.cfg()
	if not c.scrollsSeeded then
		c.scrollsSeeded = true
		BFF.db.sell.lockbox, BFF.db.sell.cometo = false, false
	end
	for _, kind in ipairs(ORDER) do
		if BFF.db.prices[kind] == nil then BFF.db.prices[kind] = { mode = "tips" } end
	end
	BFF.Listen("DESK_CHANGED", M.scrollButtonUpdate)
	BFF.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
		if unit == "player" then M.onScrollSpell(spellID) end
	end)
	local function bags()
		-- a scroll left the bags while its line was open: it was used (for clients that do not name the spell)
		for _, kind in ipairs(ORDER) do
			local n = M.scrollCount(kind)
			if counts[kind] and n == counts[kind] - 1 then M.scrollUsed(kind) end
			counts[kind] = n
		end
		if M.syncScrollServices() then BFF.Signal("MODULES_CHANGED") end
	end
	BFF.On("BAG_UPDATE_DELAYED", bags)
	BFF.On("PLAYER_ENTERING_WORLD", bags)
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_UPDATE_RESTING")
	f:SetScript("OnEvent", function() if not BFF.off then BFF.Signal("DESK_CHANGED") end end)
end)
