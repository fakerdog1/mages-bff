-- A minimap button: left click opens the window, right click opens Settings, drag moves it round the minimap.
-- Shows a small number when requests are waiting. Can be switched off in Settings.
local ADDON, ns = ...
local L = ns.L
local button

local function place()
	local angle = math.rad(tonumber(ns.db.ui.minimapAngle) or 215)
	local r = ((Minimap and Minimap:GetWidth()) or 140) / 2 + 6
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function build()
	if not Minimap then return end
	button = CreateFrame("Button", "BFFMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	local icon = button:CreateTexture(nil, "BACKGROUND")
	icon:SetSize(20, 20)
	icon:SetPoint("CENTER", 0, 1)
	icon:SetTexture(ns.edition and ns.edition.icon or "Interface\\Icons\\Spell_Arcane_PortalStormwind")
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	button.count:SetPoint("BOTTOMRIGHT", -2, 2)
	button:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" then
			if not (BFFMainFrame and BFFMainFrame:IsShown()) then ns.ToggleWindow() end
			ns.UI.ShowPage("settings")
		else
			ns.ToggleWindow()
		end
	end)
	button:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			ns.db.ui.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
			place()
		end)
	end)
	button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(ns.edition and ns.productName or "BFF")
		local a = ns.Desk.NextAction()
		GameTooltip:AddLine(a.text or "", 1, 1, 1, true)
		GameTooltip:AddLine(L["Left click: open. Right click: settings. Drag: move."], 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	place()
end

local function refresh()
	if not button then return end
	button:SetShown(ns.db.ui.minimap ~= false)
	local n = #ns.Desk.Leads() + #ns.Desk.Queue()
	button.count:SetText(n > 0 and n or "")
end
ns.MinimapRefresh = refresh

ns.Listen("READY", function()
	build()
	refresh()
	ns.Listen("DESK_CHANGED", refresh)
end)
