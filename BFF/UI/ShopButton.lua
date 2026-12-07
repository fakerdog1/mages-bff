-- The shop switch: one small button that is always on screen and says whether the shop is open. Click to open or
-- close; drag to move; right-click for the window. It can be hidden in Settings > Look (or /bff shop).
local ADDON, ns = ...
local L = ns.L
local Shop = {}
ns.ShopButton = Shop
ns.AddStrings("frFR", {
	["OPEN"] = "OUVERT", ["CLOSED"] = "FERMÉ",
	["Shop open: the addon listens and answers customers."] = "Boutique ouverte : l'addon écoute et répond aux clients.",
	["Shop closed: nobody is invited or answered."] = "Boutique fermée : personne n'est invité ni ne reçoit de réponse.",
	["Click to open or close the shop. Drag to move. Right-click opens the window."] = "Cliquez pour ouvrir ou fermer la boutique. Glissez pour déplacer. Clic droit : ouvrir la fenêtre.",
	["Shop button hidden. /bff shop brings it back; so does Settings."] = "Bouton de boutique masqué. /bff shop le ramène ; les Réglages aussi.",
})

local ICON_OPEN, ICON_CLOSED = "Interface\\Icons\\INV_Misc_Coin_02", "Interface\\Icons\\INV_Misc_Key_03"
local b

function Shop.Refresh()
	if not b then return end
	local open = ns.db.open and true or false
	b.icon:SetTexture(open and ICON_OPEN or ICON_CLOSED)
	if b.icon.SetDesaturated then b.icon:SetDesaturated(not open) end
	b.ring:SetColorTexture(open and 0.25 or 0.8, open and 0.9 or 0.2, open and 0.35 or 0.2, 0.9)
	b.label:SetText(open and ("|cff40e659" .. L["OPEN"] .. "|r") or ("|cffff5555" .. L["CLOSED"] .. "|r"))
	local n = #ns.Desk.Queue() + #ns.Desk.Leads()
	b.count:SetText((open and n > 0) and tostring(n) or "")
end

local function build()
	b = CreateFrame("Button", "BFFShopButton", UIParent)
	b:SetSize(36, 36)
	b:SetFrameStrata("MEDIUM")
	b:SetClampedToScreen(true)
	b:SetMovable(true)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:RegisterForDrag("LeftButton")
	b.ring = b:CreateTexture(nil, "BACKGROUND")
	b.ring:SetPoint("TOPLEFT", -2, 2)
	b.ring:SetPoint("BOTTOMRIGHT", 2, -2)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	b.label:SetPoint("TOP", b, "BOTTOM", 0, -3)
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	b.count:SetPoint("BOTTOMRIGHT", -1, 1)
	local s = ns.db.ui.shopButton
	if type(s) == "table" and s.point then b:SetPoint(s.point, UIParent, s.relPoint or s.point, s.x or 0, s.y or 0)
	else b:SetPoint("TOP", UIParent, "TOP", 0, -90) end
	b:SetScript("OnDragStart", function(self) if ns.Look and ns.Look.Locked() then return end self:StartMoving() end)
	b:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relPoint, x, y = self:GetPoint(1)
		ns.db.ui.shopButton = { point = point, relPoint = relPoint, x = x, y = y }
	end)
	b:SetScript("OnClick", function(_, button)
		if button == "RightButton" then ns.ToggleWindow() return end
		ns.Desk.SetOpen(not ns.db.open)
		Shop.Refresh()
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(ns.db.open and L["Shop open: the addon listens and answers customers."] or L["Shop closed: nobody is invited or answered."])
		GameTooltip:AddLine(L["Click to open or close the shop. Drag to move. Right-click opens the window."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Shop.Apply()
	local want = ns.db.ui.shopButtonOff ~= true
	if want and not b then build() end
	if b then b:SetShown(want) end
	Shop.Refresh()
end
function Shop.Toggle()
	ns.db.ui.shopButtonOff = (ns.db.ui.shopButtonOff ~= true) or nil
	Shop.Apply()
	if ns.db.ui.shopButtonOff then ns.Print(L["Shop button hidden. /bff shop brings it back; so does Settings."]) end
end

ns.Listen("READY", function()
	Shop.Apply()
	ns.Listen("DESK_CHANGED", Shop.Refresh)
end)
