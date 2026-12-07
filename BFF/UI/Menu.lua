-- A small drop-down list of our own: opens under a button, one row per choice, the current one ticked, closes when
-- a row is picked or anything else is clicked. (The game's own drop-down widgets differ between client versions.)
local ADDON, ns = ...
local UI = ns.UI

local ROW_H = 20
local menu, catcher, rows = nil, nil, {}

local function build()
	catcher = CreateFrame("Button", nil, UIParent) -- invisible, full screen: a click anywhere else closes the list
	catcher:SetAllPoints(UIParent)
	catcher:SetFrameStrata("FULLSCREEN")
	catcher:RegisterForClicks("AnyUp")
	catcher:SetScript("OnClick", function() UI.CloseMenu() end)
	catcher:Hide()
	menu = CreateFrame("Frame", "BFFMenu", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	if menu.SetBackdrop then
		menu:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		menu:SetBackdropColor(0.08, 0.07, 0.05, 1)
		menu:SetBackdropBorderColor(1, 0.82, 0, 0.9)
	end
	menu:EnableMouse(true)
	menu:Hide()
end

local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, menu)
	r:SetHeight(ROW_H)
	r:SetPoint("TOPLEFT", 5, -5 - (i - 1) * ROW_H)
	r:SetPoint("RIGHT", -5, 0)
	local hl = r:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 0.82, 0, 0.2)
	r.tick = r:CreateTexture(nil, "ARTWORK")
	r.tick:SetSize(14, 14)
	r.tick:SetPoint("LEFT", 2, 0)
	r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	r.text:SetPoint("LEFT", 20, 0)
	r.text:SetJustifyH("LEFT")
	r:SetScript("OnClick", function(self)
		UI.CloseMenu()
		if self.pick then self.pick() end
	end)
	rows[i] = r
	return r
end

function UI.CloseMenu()
	if menu then menu:Hide() catcher:Hide() end
end

-- options = { { text = "...", checked = bool, pick = function }, ... }. Opens under `anchor`, at least as wide.
function UI.OpenMenu(anchor, options)
	if not menu then build() end
	if menu:IsShown() and menu.anchor == anchor then UI.CloseMenu() return end
	local width = math.max(140, anchor:GetWidth() or 0)
	for i, o in ipairs(options) do
		local r = row(i)
		r.text:SetText(o.text)
		r.tick:SetShown(o.checked and true or false)
		r.pick = o.pick
		r:Show()
		width = math.max(width, (r.text:GetStringWidth() or 0) + 36)
	end
	for i = #options + 1, #rows do rows[i]:Hide() end
	menu.anchor = anchor
	menu:SetSize(width, #options * ROW_H + 10)
	menu:ClearAllPoints()
	menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -1)
	catcher:Show()
	menu:Show()
end

-- A button that shows "label: current" with a small arrow and opens a list. get() -> current value,
-- choices = { { value, text }, ... } (or a function giving that list, for lists that change), set(value) stores it.
function UI.Dropdown(parent, width, label, list, get, set)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	local choices = list
	function b.Update()
		if type(list) == "function" then choices = list() end
		local current = choices[1] or { nil, "" }
		for _, c in ipairs(choices) do
			if c[1] == get() then current = c end
		end
		b:SetText((label and (label .. ": ") or "") .. current[2] .. "  |TInterface\\ChatFrame\\ChatFrameExpandArrow:10|t")
	end
	b:SetScript("OnClick", function(self)
		local options = {}
		if type(list) == "function" then choices = list() end
		for i, c in ipairs(choices) do
			options[i] = { text = c[2], checked = c[1] == get(), pick = function() set(c[1]) self.Update() end }
		end
		UI.OpenMenu(self, options)
	end)
	b:SetScript("OnHide", function() if menu and menu.anchor == b then UI.CloseMenu() end end)
	return b
end
