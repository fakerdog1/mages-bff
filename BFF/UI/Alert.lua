-- A small pop-up when a new request arrives while the main window is closed: who, what they wrote, what was
-- understood, and Invite / Chat / Dismiss. It goes away on its own. Off in Settings if you do not want it.
local ADDON, ns = ...
local L = ns.L
local f

local function build()
	f = CreateFrame("Frame", "BFFAlert", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(300, 86)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if ns.Look and ns.Look.Locked() then return end self:StartMoving() end)
	if ns.Look then ns.Look.Apply(f) end
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetCenter()
		if x and y then ns.db.ui.alert = { x = x, y = y } end
	end)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0, 0, 0, 0.95)
	end
	local p = ns.db.ui.alert
	if p and p.x then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p.x, p.y) else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
	f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.name:SetPoint("TOPLEFT", 10, -8)
	f.want = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.want:SetPoint("LEFT", f.name, "RIGHT", 8, 0)
	f.want:SetPoint("RIGHT", -10, 0)
	f.want:SetJustifyH("LEFT")
	f.want:SetWordWrap(false)
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.text:SetPoint("TOPLEFT", 10, -26)
	f.text:SetPoint("RIGHT", -10, 0)
	f.text:SetJustifyH("LEFT")
	f.text:SetHeight(24)
	local function button(label, x, run)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(90, 20)
		b:SetPoint("BOTTOMLEFT", x, 8)
		b:SetText(label)
		b:SetScript("OnClick", function() if f.ticket then run(f.ticket) end f:Hide() end)
		return b
	end
	f.invite = button(L["Invite"], 10, function(t) if t.stage == "lead" then ns.Desk.Accept(t, true) end end)
	f.chat = button(L["Chat"], 104, function(t) ns.ChatWindows.Open(t.name) end)
	f.dismiss = button(L["Dismiss"], 198, function(t) if t.stage == "lead" then ns.Desk.Dismiss(t) end end)
	f:Hide()
end

local function show(t)
	if ns.db.ui.alerts == false or not t then return end
	if not ns.db.open and ns.db.ui.closedAlerts ~= true then return end -- shop closed: silent unless asked for
	-- the addon is inviting or answering this one by itself: nothing for you to decide, so no pop-up
	if ns.Desk.Auto() >= 2 and ns.Desk.MayAct(t) then return end
	if BFFMainFrame and BFFMainFrame:IsShown() then return end
	-- asked in public for something you cannot do (an enchant you do not have): nothing to decide, no pop-up
	if not t.direct and #ns.Desk.Open(t) == 0 then return end
	if InCombatLockdown and InCombatLockdown() then return end
	if not f then build() end
	f.ticket = t
	f.name:SetText(t.short)
	local want, lang = {}, ns.Lang()
	for _, line in ipairs(t.lines) do
		local m = ns.modules[line.module]
		local label = line.service
		if m and m.short then label = select(2, m.short(line, lang)) end
		want[#want + 1] = tostring(label)
	end
	local lead = t.stage == "lead"
	f.want:SetText(table.concat(want, ", ") .. (lead and "" or ("  |cff40e659" .. L["invited"] .. "|r")))
	-- why the addon did not deal with it by itself (shop closed, you are AFK, ...), before what they wrote
	local why = lead and ns.Desk.WhyNot and ns.Desk.WhyNot(t) or nil
	f.text:SetText((why and ("|cffffd100" .. why .. "|r  ") or "") .. (t.text or ""))
	f.invite:SetEnabled(lead)
	f.dismiss:SetEnabled(lead)
	f:Show()
	f.shownAt = GetTime and GetTime() or 0
	local stamp = f.shownAt
	if C_Timer and C_Timer.After then C_Timer.After(12, function() if f.shownAt == stamp then f:Hide() end end) end
end
ns.Alert = show

ns.Listen("READY", function() ns.Listen("NEW_REQUEST", show) end)
