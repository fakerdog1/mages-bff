-- The one trade warning: the customer puts LESS money in the trade window than they had offered. It is told to YOU
-- only (a red line above the trade window, the raid-warning text and sound); nothing is ever said to the customer.
-- Items being moved around, swapped or missing is no reason for an alarm: people make mistakes while they fill a
-- trade window, and what is still missing shows in their conversation window (Materials).
-- Off in the Customer rules: db.guards.money = false. Also here: the range hint for the next customer to trade.
local ADDON, ns = ...
local L = ns.L
local G = {}
ns.Guards = G

ns.AddStrings("frFR", {
	["%s lowered the gold: %s, it was %s."] = "%s a baissé l'or : %s, c'était %s.",
	["The customer lowers the money they offer"] = "Le client baisse l'argent qu'il propose",
})

G.LIST = { { "money", "The customer lowers the money they offer" } }
G.log = {} -- the warnings of the current (or last) trade, oldest first: { id = , text = }
-- Typing a new amount goes through smaller ones ("5" is cleared before "10" is typed): the lower amount has to
-- stand this long before it is told. When they press Trade on it, it is told at once.
G.SETTLE = 1.5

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

function G.Warn(id, text)
	if not G.Enabled(id) then return false end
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
local function offered(tr)
	local ok, money = pcall(GetTargetTradeMoney)
	return ok and tonumber(money) or tr.money or 0
end

local open -- the trade being watched
-- Less than the most they had offered, and it stands: told once, and that amount is the one to compare with next.
local function settle(tr)
	if not tr or open ~= tr then return end
	local money, top = offered(tr), tr.top or 0
	if money < top then
		G.Warn("money", L["%s lowered the gold: %s, it was %s."]:format(who(tr), ns.Coins(money), ns.Coins(top)))
		tr.top = money
	end
end
function G.OnShow(tr)
	G.log, open = {}, tr
	hide()
	if tr then tr.top = 0 end
end
function G.OnMoney(tr)
	local money = offered(tr)
	if money >= (tr.top or 0) then
		tr.top = money
		return
	end
	tr.lowered = (tr.lowered or 0) + 1
	local mark = tr.lowered
	if C_Timer and C_Timer.After then
		C_Timer.After(G.SETTLE, function() if tr.lowered == mark then settle(tr) end end)
	else settle(tr) end
end
function G.OnAccept(tr, mine, theirs)
	if mine == 1 or theirs == 1 then settle(tr) end
end
function G.OnClose() open = nil hide() end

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
