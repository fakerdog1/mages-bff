-- Scam guards. While a trade window is open we watch the other side and warn YOU (a red line above the trade
-- window and a raid-warning style text; nothing is ever said to the customer) when:
--   money     the gold they offer goes down after it was higher
--   items     they change their items after one of you had already accepted, or swap an item that had been lying there
--   mats      the materials they placed are the wrong item, or too few for the order
--   stranger  the trade partner has no order with you
-- Each can be switched off: db.guards[id] = false. Also here: the range hint for the next customer to trade.
local ADDON, ns = ...
local L = ns.L
local G = {}
ns.Guards = G

ns.AddStrings("frFR", {
	["%s lowered the gold: %s, it was %s."] = "%s a baissé l'or : %s, c'était %s.",
	["%s changed their items after the trade was accepted. Look again before you accept."] = "%s a changé ses objets après l'acceptation. Regardez de nouveau avant d'accepter.",
	["%s swapped an item in the trade window: %s."] = "%s a échangé un objet dans la fenêtre : %s.",
	["%s has no order with you."] = "%s n'a aucune commande chez vous.",
	["Wrong material from %s: %s is not needed for the order."] = "Mauvais composant de %s : %s ne sert pas pour la commande.",
	["Too few materials from %s: %s %d of %d."] = "Pas assez de composants de %s : %s %d sur %d.",
	["Gold offered goes down"] = "L'or proposé baisse",
	["Items changed after accepting"] = "Objets changés après acceptation",
	["Wrong or missing materials"] = "Composants faux ou manquants",
	["Trade partner without an order"] = "Partenaire d'échange sans commande",
})

G.LIST = { { "money", "Gold offered goes down" }, { "items", "Items changed after accepting" },
	{ "mats", "Wrong or missing materials" }, { "stranger", "Trade partner without an order" } }
G.log = {} -- the warnings of the current (or last) trade, oldest first: { id = , text = }

function G.Enabled(id)
	local g = ns.db and ns.db.guards
	return not (type(g) == "table" and g[id] == false)
end
function G.Set(id, on)
	if type(ns.db.guards) ~= "table" then ns.db.guards = {} end
	if on then ns.db.guards[id] = nil else ns.db.guards[id] = false end
end

local line
local function show(text)
	if not (CreateFrame and UIParent) then return end
	if not line then
		line = CreateFrame("Frame", "BFFGuardLine", UIParent)
		line:SetSize(360, 34)
		line:SetFrameStrata("DIALOG")
		line.bg = line:CreateTexture(nil, "BACKGROUND")
		line.bg:SetAllPoints()
		line.bg:SetColorTexture(0.35, 0, 0, 0.85)
		line.text = line:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		line.text:SetPoint("TOPLEFT", 6, -3)
		line.text:SetPoint("BOTTOMRIGHT", -6, 3)
		line.text:SetTextColor(1, 0.3, 0.3)
	end
	line:ClearAllPoints()
	if TradeFrame then line:SetPoint("BOTTOM", TradeFrame, "TOP", 0, 4) else line:SetPoint("TOP", UIParent, "TOP", 0, -120) end
	line.text:SetText(text)
	line:Show()
end
local function hide() if line then line:Hide() end end

-- Warn the player. once = only the first time per trade for this id.
function G.Warn(tr, id, text, once)
	if not G.Enabled(id) then return false end
	tr.warned = tr.warned or {}
	if once and tr.warned[id] then return false end
	tr.warned[id] = (tr.warned[id] or 0) + 1
	G.log[#G.log + 1] = { id = id, text = text }
	while #G.log > 20 do table.remove(G.log, 1) end
	show(text)
	if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] then
		pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
	end
	if PlaySound and ns.db.sound ~= false then pcall(PlaySound, 8959) end -- SOUNDKIT.RAID_WARNING
	ns.Print("|cffff4c4c" .. text .. "|r")
	return true
end

local function who(tr) return ns.FirstName(tr.name or "") ~= "" and ns.FirstName(tr.name) or "?" end

-- Their side of the window: { [slot] = { id = , count = , name = } } and totals per item ID.
local function theirItems()
	local slots, totals = {}, {}
	if not GetTradeTargetItemLink then return slots, totals end
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local ok, link = pcall(GetTradeTargetItemLink, i)
		local id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
		if id then
			local name, count = link:match("%[(.-)%]"), 1
			if GetTradeTargetItemInfo then
				local ok2, n, _, c = pcall(GetTradeTargetItemInfo, i)
				if ok2 then name, count = (type(n) == "string" and n ~= "" and n) or name, tonumber(c) or 1 end
			end
			slots[i] = { id = id, count = count, name = name or ("item " .. id) }
			totals[id] = (totals[id] or 0) + count
		end
	end
	return slots, totals
end

-- What the open lines of the ticket still need from the customer: { [itemID] = { count = , name = } }, or nil when
-- no module can tell. The core's materials (Mats.lua) know every module that describes its lines (matsFor), less
-- what the customer handed over in an earlier trade: an enchant cast in the trade window uses the materials in YOUR
-- bags, so the trade the enchant is done in usually has no materials in it at all. A module without matsFor can
-- still say reagentsFor(line) -> { { id = , count = , name = } } per item and reagentsHeld(t) -> { [itemID] = n }.
-- A material fully covered stays in the list with count 0, so more of it is not called a wrong item.
function G.Needed(t)
	-- the core's materials know every line of a module that describes them (matsFor)
	local need, any = {}, false
	for id, e in pairs(ns.Mats and ns.Mats.Needed(t) or {}) do need[id] = { count = e.count, name = e.name } any = true end
	for _, l in ipairs(t and t.lines or {}) do
		local m = ns.modules[l.module or ""]
		if not l.done and m and m.reagentsFor and not m.matsFor then
			local ok, list = pcall(m.reagentsFor, l)
			if ok and type(list) == "table" then
				for _, r in ipairs(list) do
					if type(r) == "table" and r.id then
						local e = need[r.id] or { count = 0, name = r.name }
						e.count = e.count + (tonumber(r.count) or 1) * (l.qty or 1)
						need[r.id] = e
						any = true
					end
				end
			end
		end
	end
	if not any then return nil end
	for _, m in pairs(ns.modules or {}) do
		if type(m) == "table" and m.reagentsHeld then
			local ok, held = pcall(m.reagentsHeld, t)
			for id, n in pairs(ok and type(held) == "table" and held or {}) do
				local e = need[id]
				if e then e.count = math.max(0, e.count - (tonumber(n) or 0)) end
			end
		end
	end
	return need
end

-- Wrong items are told as soon as they are placed; "too few" only once they accept (until then they may still
-- be putting things in).
local function checkMats(tr, final)
	if not tr.ticket or not G.Enabled("mats") then return end
	local need = G.Needed(tr.ticket)
	if not need then return end
	local _, totals = theirItems()
	local slots = tr.theirs or {}
	for _, it in pairs(slots) do
		if not need[it.id] then
			tr.wrong = tr.wrong or {}
			if not tr.wrong[it.id] then
				tr.wrong[it.id] = true
				G.Warn(tr, "mats", L["Wrong material from %s: %s is not needed for the order."]:format(who(tr), it.name))
			end
		end
	end
	if final and not tr.fewSaid then
		for id, e in pairs(need) do
			if (totals[id] or 0) < e.count then
				tr.fewSaid = true
				G.Warn(tr, "mats", L["Too few materials from %s: %s %d of %d."]:format(who(tr), e.name or ("item " .. id), totals[id] or 0, e.count))
				break
			end
		end
	end
end

function G.OnShow(tr)
	G.log = {}
	hide()
	if not tr then return end
	tr.top, tr.theirs, tr.accepted = 0, {}, false
	if not tr.ticket and tr.name and ns.db.open and not ns.IsMe(tr.name) then
		G.Warn(tr, "stranger", L["%s has no order with you."]:format(who(tr)), true)
	end
end
function G.OnMoney(tr)
	local ok, money = pcall(GetTargetTradeMoney)
	money = ok and tonumber(money) or tr.money or 0
	local top = tr.top or 0
	if money < top then
		G.Warn(tr, "money", L["%s lowered the gold: %s, it was %s."]:format(who(tr), ns.Coins(money), ns.Coins(top)))
	end
	tr.top = money -- a later rise is fine; a further drop is told again
end
function G.OnAccept(tr, mine, theirs)
	if mine == 1 or theirs == 1 then tr.accepted = true end
	if theirs == 1 then checkMats(tr, true) end
end
function G.OnTargetItems(tr)
	local slots = theirItems()
	local before = tr.theirs or {}
	local now = GetTime and GetTime() or 0
	if tr.accepted then
		G.Warn(tr, "items", L["%s changed their items after the trade was accepted. Look again before you accept."]:format(who(tr)))
		tr.accepted = false
	else
		for i, old in pairs(before) do
			local new = slots[i]
			-- an item that had been lying there for a moment is replaced by another one, or by fewer of it
			if now - (old.at or now) >= 2 and (not new or new.id ~= old.id or new.count < old.count) then
				G.Warn(tr, "items", L["%s swapped an item in the trade window: %s."]:format(who(tr), old.name))
				break
			end
		end
	end
	for i, it in pairs(slots) do
		local old = before[i]
		it.at = (old and old.id == it.id and old.count == it.count) and old.at or now
	end
	tr.theirs = slots
	checkMats(tr, false)
end
function G.OnClose() hide() end

-- Is this unit close enough to trade with? true / false, nil when it cannot be known (no such unit, or the client
-- refuses the question, as it does in combat).
function G.InTradeRange(unit)
	if not (CheckInteractDistance and unit) then return nil end
	if UnitExists then
		local ok, exists = pcall(UnitExists, unit)
		if not ok or not exists then return nil end
	end
	if InCombatLockdown and InCombatLockdown() then return nil end
	local ok, near = pcall(CheckInteractDistance, unit, 2)
	if not ok or near == nil then return nil end
	return near and true or false
end
-- The same for a ticket, as a short coloured text for the bar and the Desk row ("" when unknown).
ns.AddStrings("frFR", { ["in range"] = "à portée", ["too far to trade"] = "trop loin pour échanger" })
function G.RangeText(t)
	local near = G.InTradeRange(t and t.unit)
	if near == nil then return "" end
	return near and ("|cff40e659" .. L["in range"] .. "|r") or ("|cffff9933" .. L["too far to trade"] .. "|r")
end
