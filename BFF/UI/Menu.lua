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
	menu:SetClampedToScreen(true)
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

-- options = { { text = "...", checked = bool, pick = function }, ... }. Opens under `anchor`, at least as wide;
-- with up = true above it, ending at its right edge (for a button at the bottom of a window), "left" = starting at its left.
function UI.OpenMenu(anchor, options, up)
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
	if up == "left" then menu:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 1)
	elseif up then menu:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 1) else menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -1) end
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

-- ---------------------------------------------------------------------------------------------
-- Money is typed in three fields, gold, silver and copper, each followed by its coin. Nobody has to know how to
-- write "1g 20s".
--   local m = UI.MoneyBox(parent, function(copper) ... end)   -- copper is nil when all three fields are empty
--   m:SetCopper(1250)   m:GetCopper()   m:HasFocus()   m:SetEnabled(on)   m:Tip(title, text)
-- Tab moves to the next field, Enter saves, Escape puts back what was there.
UI.MONEY_W = 122
local COINS = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon", "Interface\\MoneyFrame\\UI-CopperIcon" }
local FIELD_W, FIELD_MAX = { 34, 22, 22 }, { 5, 2, 2 }
function UI.MoneyBox(parent, store, cancel)
	local m = CreateFrame("Frame", nil, parent)
	m:SetSize(UI.MONEY_W, 20)
	-- each field is a small dark box of its own with a line under it, gold while it is being typed in
	local function lit(e, on)
		if on then e.line:SetColorTexture(1, 0.82, 0, 1) else e.line:SetColorTexture(0.7, 0.7, 0.7, 0.7) end
	end
	function m:HasFocus()
		for _, e in ipairs(self.fields) do
			if e.HasFocus and e:HasFocus() then return true end
		end
		return false
	end
	function m:GetCopper()
		local total, any = 0, false
		for i, e in ipairs(self.fields) do
			local text = e:GetText() or ""
			if text ~= "" then any = true end
			total = total * 100 + (tonumber(text) or 0)
		end
		return any and total or nil
	end
	function m:SetCopper(copper)
		if self:HasFocus() then return end
		copper = tonumber(copper)
		self.value = copper
		local f = self.fields
		if not copper then f[1]:SetText("") f[2]:SetText("") f[3]:SetText("") return end
		copper = math.max(0, math.floor(copper + 0.5))
		local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
		f[1]:SetText(g > 0 and tostring(g) or "")
		f[2]:SetText(s > 0 and tostring(s) or "")
		f[3]:SetText((c > 0 or copper == 0) and tostring(c) or "")
	end
	function m:ClearFocus()
		for _, e in ipairs(self.fields) do e:ClearFocus() end
	end
	function m:SetFocus(i) self.fields[i or 1]:SetFocus() end
	function m:SetEnabled(on)
		for _, e in ipairs(self.fields) do
			if e.SetEnabled then e:SetEnabled(on and true or false) end
		end
		self:SetAlpha(on and 1 or 0.45)
	end
	function m:Tip(title, text)
		local function show(self)
			GameTooltip:SetOwner(m, "ANCHOR_RIGHT")
			GameTooltip:SetText(title, 1, 0.82, 0, 1, true)
			if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
			GameTooltip:Show()
		end
		local function hide() GameTooltip:Hide() end
		self:EnableMouse(true)
		self:SetScript("OnEnter", show)
		self:SetScript("OnLeave", hide)
		for _, e in ipairs(self.fields) do
			e:SetScript("OnEnter", show)
			e:SetScript("OnLeave", hide)
		end
	end
	local function commit()
		m.dirty = nil
		if store then store(m:GetCopper()) end
	end
	m.Commit = commit

	m.fields = {}
	local x = 0
	for i = 1, 3 do
		local e = CreateFrame("EditBox", nil, m)
		e:SetFontObject(GameFontHighlightSmall or "GameFontHighlightSmall")
		e:SetAutoFocus(false)
		if e.SetNumeric then e:SetNumeric(true) end
		e:SetMaxLetters(FIELD_MAX[i])
		if e.SetTextInsets then e:SetTextInsets(3, 2, 0, 0) end
		e:SetSize(FIELD_W[i], 18)
		e:SetPoint("LEFT", x, 0)
		if e.EnableMouse then e:EnableMouse(true) end
		e.bg = e:CreateTexture(nil, "BACKGROUND")
		e.bg:SetAllPoints()
		e.bg:SetColorTexture(0, 0, 0, 0.6)
		e.line = e:CreateTexture(nil, "BORDER")
		e.line:SetHeight(1)
		e.line:SetPoint("BOTTOMLEFT")
		e.line:SetPoint("BOTTOMRIGHT")
		lit(e, false)
		local coin = m:CreateTexture(nil, "ARTWORK")
		coin:SetSize(12, 12)
		coin:SetPoint("LEFT", e, "RIGHT", 2, 0)
		coin:SetTexture(COINS[i])
		x = x + FIELD_W[i] + 18
		e:SetScript("OnTextChanged", function(_, user) if user then m.dirty = true end end)
		e:SetScript("OnEditFocusGained", function(self)
			lit(self, true)
			if self.HighlightText then self:HighlightText() end
		end)
		e:SetScript("OnEditFocusLost", function(self)
			lit(self, false)
			if self.HighlightText then self:HighlightText(0, 0) end
			if m.dirty then commit() end
			if m.onLeave then m.onLeave() end
		end)
		e:SetScript("OnEnterPressed", function(self)
			commit()
			self:ClearFocus()
			if m.onDone then m.onDone() end
		end)
		e:SetScript("OnEscapePressed", function(self)
			m.dirty = nil
			self:ClearFocus()
			m:SetCopper(m.value)
			if cancel then cancel() end
			if m.onDone then m.onDone() end
		end)
		e:SetScript("OnTabPressed", function()
			local back = IsShiftKeyDown and IsShiftKeyDown()
			local to = m.fields[i + (back and -1 or 1)]
			if to then to:SetFocus() end
		end)
		m.fields[i] = e
	end
	m:EnableMouse(true)
	-- a click on a coin or between the fields goes to the field nearest to the mouse
	m:SetScript("OnMouseDown", function()
		local best, bestD = m.fields[1], nil
		local cx = GetCursorPosition and GetCursorPosition()
		local scale = m.GetEffectiveScale and m:GetEffectiveScale() or 1
		if cx and scale and scale > 0 then
			cx = cx / scale
			for _, e in ipairs(m.fields) do
				local l, r = e.GetLeft and e:GetLeft(), e.GetRight and e:GetRight()
				if l and r then
					local d = math.abs(cx - (l + r) / 2)
					if not bestD or d < bestD then best, bestD = e, d end
				end
			end
		end
		best:SetFocus()
	end)
	return m
end

-- Where a row has no room for three fields, the amount is shown with its coins and a click opens the three fields
-- right on top of it.
--   local b = UI.MoneyButton(parent, width, function(copper) ... end)   b:SetCopper(n)   b:GetCopper()
local popup
local function closePopup()
	if popup and popup:IsShown() then popup:Hide() end
end
local function openPopup(owner)
	if not popup then
		popup = CreateFrame("Frame", "BFFMoneyPopup", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		popup:SetSize(UI.MONEY_W + 12, 30)
		popup:SetFrameStrata("FULLSCREEN_DIALOG")
		if popup.SetBackdrop then
			popup:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
				edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
			popup:SetBackdropColor(0.05, 0.05, 0.07, 0.98)
		end
		popup.box = UI.MoneyBox(popup, function(copper)
			local o = popup.owner
			if not o then return end
			o:SetCopper(copper)
			if o.store then o.store(copper) end
		end)
		popup.box:SetPoint("CENTER")
		popup.box.onDone = closePopup
		-- leaving the three fields altogether (a click elsewhere) closes it; moving between them does not
		popup.box.onLeave = function()
			local function check() if popup:IsShown() and not popup.box:HasFocus() then popup:Hide() end end
			if C_Timer and C_Timer.After then C_Timer.After(0.05, check) end
		end
		popup:SetScript("OnHide", function(self) self.owner = nil end)
		popup:Hide()
	end
	popup.box:ClearFocus()
	popup.owner = owner
	popup:ClearAllPoints()
	popup:SetPoint("LEFT", owner, "LEFT", -6, 0)
	popup:Show()
	popup.box:SetCopper(owner.value)
	-- start in the first field that holds something; silver when the amount is empty, as most prices are silver
	local v = owner.value
	popup.box:SetFocus((not v or v == 0) and 2 or (v >= 10000 and 1 or (v >= 100 and 2 or 3)))
end
UI.CloseMoney = closePopup
function UI.MoneyButton(parent, width, store)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(width, 18)
	b.store = store
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(0, 0, 0, 0.45)
	b.line = b:CreateTexture(nil, "BORDER")
	b.line:SetColorTexture(0.6, 0.6, 0.6, 0.6)
	b.line:SetHeight(1)
	b.line:SetPoint("BOTTOMLEFT")
	b.line:SetPoint("BOTTOMRIGHT")
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 0.82, 0, 0.12)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", 3, 0)
	b.text:SetPoint("RIGHT", -2, 0)
	b.text:SetJustifyH("RIGHT")
	b.text:SetWordWrap(false)
	function b:SetCopper(copper)
		copper = tonumber(copper)
		self.value = copper
		self.text:SetText(copper and ns.Coins(copper) or "")
	end
	function b:GetCopper() return self.value end
	b.Show_ = function(copper) b:SetCopper(copper) end -- the name the module pages use
	b:SetScript("OnClick", function(self) openPopup(self) end)
	b:SetScript("OnHide", function(self) if popup and popup.owner == self then popup:Hide() end end)
	return b
end
