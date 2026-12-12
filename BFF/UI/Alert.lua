-- A small pop-up when a new request arrives while the main window is closed: who, what was understood, why the addon
-- leaves it to you, what they wrote (the message itself, in white, as many lines as it needs), and Invite / Chat /
-- Dismiss. It goes away on its own. Off in Settings if you do not want it.
local ADDON, ns = ...
local L = ns.L
local f
local W, MAX_LINES = 360, 4

local function build()
	f = CreateFrame("Frame", "BFFAlert", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(W, 100)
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
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0.06, 0.05, 0.04, 1) -- solid: the text stays readable over anything
	end
	local p = ns.db.ui.alert
	if p and p.x then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p.x, p.y) else f:SetPoint("TOP", UIParent, "TOP", 0, -140) end
	f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.name:SetPoint("TOPLEFT", 12, -10)
	f.want = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.want:SetPoint("LEFT", f.name, "RIGHT", 10, 0)
	f.want:SetPoint("RIGHT", f, "TOPRIGHT", -12, -18)
	f.want:SetJustifyH("LEFT")
	f.want:SetWordWrap(false)
	f.why = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.why:SetPoint("TOPLEFT", 12, -32)
	f.why:SetWidth(W - 24)
	f.why:SetJustifyH("LEFT")
	f.why:SetWordWrap(true)
	f.quote = f:CreateTexture(nil, "ARTWORK") -- a bar beside their words, as on their side of a conversation window
	f.quote:SetWidth(3)
	f.quote:SetColorTexture(1, 0.82, 0, 0.9)
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.text:SetWidth(W - 34)
	f.text:SetJustifyH("LEFT")
	f.text:SetJustifyV("TOP")
	f.text:SetWordWrap(true)
	if f.text.SetSpacing then f.text:SetSpacing(2) end
	if f.text.SetMaxLines then f.text:SetMaxLines(MAX_LINES) end
	local function button(label, x, run)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(108, 22)
		b:SetPoint("BOTTOMLEFT", x, 10)
		b:SetText(label)
		b:SetScript("OnClick", function() if f.ticket then run(f.ticket) end f:Hide() end)
		return b
	end
	f.invite = button(L["Invite"], 12, function(t) if t.stage == "lead" then ns.Desk.InviteClick(t) end end)
	f.chat = button(L["Chat"], 126, function(t) ns.ChatWindows.Open(t.name) end)
	f.dismiss = button(L["Dismiss"], 240, function(t) if t.stage == "lead" then ns.Desk.Dismiss(t) end end)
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
	-- they were in your group, left, and repeat what they had asked for: listed, left alone
	if not t.direct and ns.Desk.LeftUs(t) then return end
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
	local function tall(fs) local h = fs:GetStringHeight() return math.ceil(type(h) == "number" and h > 0 and h or 14) end
	f.why:SetText(why or "")
	if f.text.SetFontObject then f.text:SetFontObject(ns.db.ui.chatFont == "large" and "GameFontHighlightLarge" or "GameFontHighlight") end
	local y = -32 - (why and why ~= "" and tall(f.why) + 5 or 0)
	local said = t.text or ""
	f.text:ClearAllPoints()
	f.text:SetPoint("TOPLEFT", 22, y)
	f.text:SetText(said)
	local textH = said ~= "" and tall(f.text) or 0
	f.quote:ClearAllPoints()
	f.quote:SetPoint("TOPLEFT", 12, y + 1)
	f.quote:SetHeight(math.max(1, textH + 2))
	f.quote:SetShown(said ~= "")
	f:SetHeight(-y + textH + 10 + 22 + 10)
	f.invite:SetEnabled(lead)
	f.dismiss:SetEnabled(lead)
	f:Show()
	f.shownAt = GetTime and GetTime() or 0
	local stamp = f.shownAt
	if C_Timer and C_Timer.After then C_Timer.After(12, function() if f.shownAt == stamp then f:Hide() end end) end
end
ns.Alert = show

ns.Listen("READY", function() ns.Listen("NEW_REQUEST", show) end)
