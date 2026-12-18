-- The Log window: what the addon did, newest first, with a filter by kind. Opened from Settings and /bff log.
local ADDON, ns = ...
local L = ns.L
local W = {}
ns.LogWindow = W

local ROWS, ROW_H = 16, 16
local KIND_NAME = { invite = "Invites", whisper = "Whispers", party = "Group chat", trade = "Trades", cast = "Spells",
	blocked = "Blocked", error = "Errors" }
local COLOR = { invite = "ff7fd4ff", whisper = "ffff80ff", party = "ffaaaaff", trade = "ffffd100", cast = "ff80ff80",
	blocked = "ffff9040", error = "ffff4c4c" }
local frame, filter, offset = nil, nil, 0

local function refresh()
	if not (frame and frame:IsShown()) then return end
	local Lg = ns.LogBook
	local list = Lg and Lg.List(filter) or {}
	offset = math.max(0, math.min(offset, math.max(0, #list - ROWS)))
	for i = 1, ROWS do
		local e = list[i + offset]
		local row = frame.rows[i]
		if e then
			row:SetText(("|cff808080%s|r  |c%s%s|r  %s"):format(e.clock or "", COLOR[e.kind] or "ffffffff", L[KIND_NAME[e.kind] or e.kind], e.text))
		else
			row:SetText("")
		end
	end
	frame.empty:SetShown(#list == 0)
	frame.empty:SetText(filter and L["Nothing of this kind yet. Choose 'Everything' to see the rest."]
		or L["Nothing yet. Invites, whispers, group chat, trades, spells and blocks done by the addon are listed here as they happen."])
	frame.count:SetText(#list > 0 and L["%d-%d of %d"]:format(offset + 1, math.min(#list, offset + ROWS), #list) or "")
	frame.kind.Update()
	frame.keep:SetChecked(ns.db.logKeep and true or false)
end
W.Refresh = refresh

local function build()
	local f = CreateFrame("Frame", "BFFLogFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(560, 370)
	f:SetPoint("CENTER", 0, 40)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if not (ns.Look and ns.Look.Locked()) then self:StartMoving() end end)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	f.bffTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.bffTitle:SetPoint("TOPLEFT", 18, -16)
	f.bffTitle:SetText(L["BFF: what the addon did"])
	local ok, close = pcall(CreateFrame, "Button", nil, f, "UIPanelCloseButton")
	if ok and close then close:SetPoint("TOPRIGHT", -4, -4) end

	local choices = { { "all", L["Everything"] } }
	for _, k in ipairs(ns.LogBook and ns.LogBook.KINDS or {}) do choices[#choices + 1] = { k, L[KIND_NAME[k] or k] } end
	f.kind = ns.UI.Dropdown(f, 190, L["Show"], choices, function() return filter or "all" end, function(v)
		filter = v ~= "all" and v or nil
		offset = 0
		refresh()
	end)
	f.kind:SetPoint("TOPLEFT", 16, -44)
	f.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.count:SetPoint("LEFT", f.kind, "RIGHT", 12, 0)

	f.rows = {}
	for i = 1, ROWS do
		local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("TOPLEFT", 18, -74 - (i - 1) * ROW_H)
		fs:SetPoint("RIGHT", -18, 0)
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		f.rows[i] = fs
	end
	f.empty = ns.UI.Empty and ns.UI.Empty(f, "", -150) or f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	-- "Copy": the game gives an addon no way to the clipboard, so the lines are put in a box, all selected, and
	-- Ctrl+C copies them.
	local box = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
	box:SetPoint("TOPLEFT", 12, -70)
	box:SetPoint("BOTTOMRIGHT", -12, 42)
	box:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
	box:EnableMouse(true)
	if box.SetBackdrop then
		box:SetBackdrop({ bgFile = "Interface\\ChatFrame\\ChatFrameBackground", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		box:SetBackdropColor(0, 0, 0, 0.95)
	end
	box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	box.hint:SetPoint("TOPLEFT", 8, -6)
	box.hint:SetText(L["Press Ctrl+C to copy, then Esc."])
	local scroll = CreateFrame("ScrollFrame", "BFFLogCopyScroll", box, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 8, -22)
	scroll:SetPoint("BOTTOMRIGHT", -28, 6)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
	edit:SetWidth(490)
	edit:SetScript("OnEscapePressed", function() box:Hide() end)
	scroll:SetScrollChild(edit)
	box.edit = edit
	box:SetScript("OnHide", function() edit:ClearFocus() if f.copy then f.copy:SetText(L["Copy"]) end end)
	box:Hide()
	f.box = box
	f.copy = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.copy:SetSize(90, 22)
	f.copy:SetPoint("TOPRIGHT", -36, -42)
	f.copy:SetText(L["Copy"])
	f.copy:SetScript("OnClick", function() W.Copy() end)
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta)
		offset = offset - (delta or 0) * 4
		refresh()
	end)

	local function button(text, width, x, run)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(width, 22)
		b:SetPoint("BOTTOMLEFT", x, 14)
		b:SetText(text)
		b:SetScript("OnClick", run)
		return b
	end
	f.older = button(L["Older"], 80, 16, function() offset = offset + ROWS refresh() end)
	f.newer = button(L["Newer"], 80, 100, function() offset = offset - ROWS refresh() end)
	f.clear = button(L["Empty the log"], 120, 184, function() ns.LogBook.Clear() end)
	f.keep = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	f.keep:SetSize(24, 24)
	f.keep:SetPoint("BOTTOMLEFT", 316, 13)
	f.keep:SetScript("OnClick", function(self) ns.LogBook.SetKeep(self:GetChecked() and true or false) end)
	local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", f.keep, "RIGHT", 2, 0)
	label:SetText(L["Keep the last 100 lines when I log out"])
	if UISpecialFrames then table.insert(UISpecialFrames, "BFFLogFrame") end
	if ns.Look then ns.Look.Apply(f) end
	f:Hide()
	frame = f
end

function W.Open(kind)
	if not frame then build() end
	if kind then filter = kind ~= "all" and kind or nil end
	offset = 0
	frame:Show()
	refresh()
end
-- Shows the lines of the kind that is listed as text to copy, all selected; a second click puts the list back.
function W.Copy()
	if not frame then return end
	local box = frame.box
	if box:IsShown() then box:Hide() return end
	box.edit:SetText(ns.LogBook.Text(filter))
	box:Show()
	frame.copy:SetText(L["Back"])
	box.edit:SetFocus()
	box.edit:HighlightText()
	if box.edit.SetCursorPosition then box.edit:SetCursorPosition(0) end
end
function W.Toggle()
	if frame and frame:IsShown() then frame:Hide() else W.Open() end
end
function W.Filter() return filter end

ns.Listen("LOG_CHANGED", refresh)

-- A busy channel can scroll a chat notice off screen in seconds. Keep this one until dismissed.
local auditNotice
ns.Listen("AUDIT_NOTICE", function(message)
	if not message then
		if auditNotice then auditNotice:Hide() end
		return
	end
	if not auditNotice then
		local f = CreateFrame("Button", "BFFAuditNotice", UIParent)
		f:SetSize(400, 54)
		f:SetPoint("TOP", UIParent, "TOP", 0, -90)
		f:SetFrameStrata("HIGH")
		local bg = f:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0.03, 0.08, 0.12, 0.94)
		f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		f.text:SetPoint("TOPLEFT", 8, -5)
		f.text:SetPoint("BOTTOMRIGHT", -8, 5)
		f:SetScript("OnClick", function(self) self:Hide() end)
		auditNotice = f
	end
	auditNotice.text:SetText("|cff3fc7ebBFF|r  " .. message .. "\n|cffffffff" .. L["Click to dismiss"] .. "|r")
	auditNotice:Show()
end)

ns.AddStrings("frFR", {
	["Click to dismiss"] = "Cliquer pour fermer",
	["Invites"] = "Invitations", ["Whispers"] = "Chuchotements", ["Group chat"] = "Discussion de groupe", ["Trades"] = "Échanges",
	["Spells"] = "Sorts", ["Blocked"] = "Bloqués", ["Errors"] = "Erreurs", ["Everything"] = "Tout", ["Show"] = "Afficher",
	["Nothing of this kind yet. Choose 'Everything' to see the rest."] = "Rien de ce type pour l'instant. Choisissez « Tout » pour voir le reste.",
	["Nothing yet. Invites, whispers, group chat, trades, spells and blocks done by the addon are listed here as they happen."] = "Rien pour l'instant. Les invitations, chuchotements, messages de groupe, échanges, sorts et blocages faits par l'addon s'affichent ici au fur et à mesure.",
	["%d-%d of %d"] = "%d-%d sur %d",
	["BFF: what the addon did"] = "BFF : ce que l'addon a fait",
	["Copy"] = "Copier", ["Back"] = "Retour", ["Press Ctrl+C to copy, then Esc."] = "Appuyez sur Ctrl+C pour copier, puis Échap.",
	["Older"] = "Plus ancien", ["Newer"] = "Plus récent", ["Empty the log"] = "Vider le journal",
	["Keep the last 100 lines when I log out"] = "Garder les 100 dernières lignes à la déconnexion",
})
