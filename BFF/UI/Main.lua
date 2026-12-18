-- The window. Built from the game's own frame, inset, tab, button and font templates so it looks like part of WoW.
-- Every template is tried with pcall and has a plain fallback, since template names differ between clients.
-- The window can be dragged by its title and resized by the grip in its bottom right corner; both are remembered.
local ADDON, ns = ...
local L = ns.L
local UI = {}
ns.UI = UI

local DEF_W, DEF_H = 860, 560
local MIN_W, MIN_H, MAX_W, MAX_H = 660, 420, 1500, 1000
local ICON = ns.edition and ns.edition.icon or "Interface\\Icons\\INV_Misc_Book_11"
local main, content, pages, tabs = nil, nil, {}, {}

local function tryFrame(kind, name, parent, template)
	local ok, f = pcall(CreateFrame, kind, name, parent, template)
	if ok and f then return f end
	return nil
end

local function setTitle(f, text)
	if f.SetTitle then f:SetTitle(text) return end
	local fs = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
	if fs and fs.SetText then fs:SetText(text) return end
	fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("TOP", 0, -6)
	fs:SetText(text)
	f.bffTitle = fs
end

local function saved()
	ns.db.ui.main = ns.db.ui.main or {}
	return ns.db.ui.main
end
local function savePlace(f)
	local s = saved()
	local point, _, relPoint, x, y = f:GetPoint(1)
	s.point, s.relPoint, s.x, s.y = point, relPoint, x, y
	s.w, s.h = f:GetWidth(), f:GetHeight()
end

local function buildFrame()
	local f = tryFrame("Frame", "BFFMainFrame", UIParent, "PortraitFrameTemplate")
		or tryFrame("Frame", "BFFMainFrame", UIParent, "ButtonFrameTemplate")
		or tryFrame("Frame", "BFFMainFrame", UIParent, "BasicFrameTemplateWithInset")
	if not f then
		f = CreateFrame("Frame", "BFFMainFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		if f.SetBackdrop then
			f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
				edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 32,
				insets = { left = 11, right = 12, top = 12, bottom = 11 } })
		end
		local close = tryFrame("Button", nil, f, "UIPanelCloseButton")
		if close then close:SetPoint("TOPRIGHT", -4, -4) end
	end
	if f.SetPortraitToAsset then pcall(f.SetPortraitToAsset, f, ICON) end
	if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
	if type(f.Inset) == "table" and f.Inset.Hide then f.Inset:Hide() end -- we place our own inset below

	local s = saved()
	f:SetSize(math.max(MIN_W, math.min(MAX_W, tonumber(s.w) or DEF_W)), math.max(MIN_H, math.min(MAX_H, tonumber(s.h) or DEF_H)))
	if s.point then f:SetPoint(s.point, UIParent, s.relPoint or s.point, s.x or 0, s.y or 0) else f:SetPoint("CENTER") end
	f:SetFrameStrata("HIGH")
	if f.SetToplevel then f:SetToplevel(true) end -- a click brings this window in front of our other one
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		if ns.Look and ns.Look.Locked() then return end -- Settings > Look: the window stays where it is
		self:StartMoving()
	end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() savePlace(self) end)

	-- resize grip
	f:SetResizable(true)
	if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
	elseif f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) f:SetMaxResize(MAX_W, MAX_H) end
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(18, 18)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	grip:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetScript("OnMouseDown", function()
		if ns.Look and ns.Look.Locked() then return end
		f:StartSizing("BOTTOMRIGHT")
	end)
	grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing() savePlace(f) UI.Layout() end)
	grip:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:SetText(L["Drag to resize"])
		GameTooltip:Show()
	end)
	grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f:SetScript("OnSizeChanged", function() UI.Layout() end)

	setTitle(f, ns.edition and ns.productName or "BFF")
	if UISpecialFrames then table.insert(UISpecialFrames, "BFFMainFrame") end -- Esc closes it
	f:Hide()
	return f
end

-- The dark inset the pages live in, and the status line above it.
local function buildContent(f)
	local inset = tryFrame("Frame", nil, f, "InsetFrameTemplate")
	if not inset then
		inset = CreateFrame("Frame", nil, f)
		local bg = inset:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0, 0, 0, 0.5)
	end
	inset:SetPoint("TOPLEFT", 10, -62)
	inset:SetPoint("BOTTOMRIGHT", -8, 26)
	local c = CreateFrame("Frame", nil, inset)
	c:SetPoint("TOPLEFT", 10, -8)
	c:SetPoint("BOTTOMRIGHT", -10, 8)

	UI.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	UI.status:SetPoint("TOPLEFT", 66, -36)
	UI.status:SetPoint("RIGHT", -40, 0)
	-- one gear for every tab: it opens the part of Settings that belongs to the tab you are on
	local SECTION = { desk = "auto", customers = "data", ledger = "data", adverts = "advert", enchanting = "sell", mage = "sell",
		professions = "sell", mageguide = "sell" }
	local gear = CreateFrame("Button", nil, f)
	UI.gear = gear
	gear:SetSize(18, 18)
	gear:SetPoint("TOPRIGHT", -16, -34)
	gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	gear:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton", "ADD")
	gear:SetScript("OnClick", function()
		local p = UI.CurrentPage and UI.CurrentPage()
		local section = p and SECTION[p.id] or "general"
		UI.ShowPage("settings")
		if UI.SettingsSection then UI.SettingsSection(section) end
	end)
	gear:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(L["Settings for this tab"])
		GameTooltip:Show()
	end)
	gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
	UI.status:SetJustifyH("LEFT")
	UI.status:SetWordWrap(false)
	return c
end

local function showPage(index)
	for i, p in ipairs(pages) do p.frame:SetShown(i == index) end
	if PanelTemplates_SetTab and main.numTabs then pcall(PanelTemplates_SetTab, main, index) end
	for i, b in ipairs(tabs) do
		if b.plain then b:SetEnabled(i ~= index) end
	end
	UI.current = index
	UI.Layout()
end

-- The row of tabs. Up to ten pages (core tabs plus the modules'): when one row would make the window wider than
-- ROW_MAX, the titles are first cut short (the full title stays in the tooltip), and if that is not enough the tabs
-- go on two rows. Returns the width the window needs.
local ROW_MAX, SHORT = DEF_W, 9
local function short(text)
	text = tostring(text or "")
	if #text <= SHORT + 1 then return text end
	local cut = text:sub(1, SHORT)
	cut = cut:gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") -- never half an accented letter
	return cut .. "."
end
UI.ShortTitle = short
local function tabWidth(b) return (tonumber(b:GetWidth()) or 90) end
local function rowWidths(perRow, gap)
	local widest, w = 0, 0
	for i, b in ipairs(tabs) do
		if (i - 1) % perRow == 0 then w = 0 end
		w = w + tabWidth(b) + gap
		widest = math.max(widest, w)
	end
	return widest + 24
end
local function placeTabs(perRow, gap, native)
	for i, b in ipairs(tabs) do
		b:ClearAllPoints()
		local row = math.floor((i - 1) / perRow)
		if (i - 1) % perRow == 0 then
			if native then b:SetPoint("TOPLEFT", main, "BOTTOMLEFT", 12, 2 - row * 28)
			else b:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", 12, 3 - row * 24) end
		else
			b:SetPoint("LEFT", tabs[i - 1], "RIGHT", gap, 0)
		end
	end
	UI.tabRows = math.ceil(#tabs / perRow)
end
local function fitTabs(native)
	local gap = native and 2 or 4
	local function resize(b)
		if native then
			if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 0) end
		else
			local fs = b.GetFontString and b:GetFontString()
			b:SetWidth(math.max(60, (tonumber(fs and fs:GetStringWidth()) or 80) + 24))
		end
	end
	for _, b in ipairs(tabs) do resize(b) end
	local perRow = math.max(1, #tabs)
	if rowWidths(perRow, gap) > ROW_MAX then
		for i, b in ipairs(tabs) do
			b:SetText(short(pages[i].title))
			resize(b)
		end
		UI.tabsShort = true
		if rowWidths(perRow, gap) > ROW_MAX then perRow = math.ceil(#tabs / 2) end
	end
	placeTabs(perRow, gap, native)
	return rowWidths(perRow, gap)
end
local function tabTip(b, i)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(pages[i].title)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function buildTabs()
	local native = true
	for i, p in ipairs(pages) do
		local b = tryFrame("Button", "BFFMainFrameTab" .. i, main, "PanelTabButtonTemplate")
		if not b then native = false break end
		b:SetID(i)
		b:SetText(p.title)
		b:SetScript("OnClick", function(self) showPage(self:GetID()) end)
		tabTip(b, i)
		tabs[i] = b
	end
	if native then
		if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, main, #pages) end
		return fitTabs(true)
	end
	for _, b in ipairs(tabs) do b:Hide() end
	tabs = {}
	for i, p in ipairs(pages) do
		local b = CreateFrame("Button", nil, main, "UIPanelButtonTemplate")
		b.plain = true
		b:SetSize(120, 22)
		b:SetText(p.title)
		b:SetScript("OnClick", function() showPage(i) end)
		tabTip(b, i)
		tabs[i] = b
	end
	return fitTabs(false)
end

-- ---------------------------------------------------------------------------------------------
-- Shared pieces for pages (modules use them too, so every tab looks alike).

-- A gold section title with a thin rule under it, across `parent` at height y. Returns the y below it.
function UI.Section(parent, text, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("TOPLEFT", 2, y)
	fs:SetText(text)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", 0, y - 17)
	line:SetPoint("TOPRIGHT", 0, y - 17)
	line:SetColorTexture(1, 0.82, 0, 0.35)
	if ns.Look then ns.Look.Tint(fs) ns.Look.Tint(line, 0.35) end -- the accent colour chosen in Settings > Look
	return y - 24
end

-- A list row: striped background, highlight under the mouse, optional tooltip (row.tipTitle, row.tipText).
function UI.Row(parent, height, index)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(height)
	if index % 2 == 0 then
		local bg = row:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(1, 1, 1, 0.035)
	end
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	hl:SetBlendMode("ADD")
	hl:SetAlpha(0.35)
	row:EnableMouse(true)
	row:SetScript("OnEnter", function(self)
		if not self.tipTitle then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(self.tipTitle)
		if self.tipText then GameTooltip:AddLine(self.tipText, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return row
end

-- What a tab shows when it has nothing to list: a short grey text in the middle saying what will appear here and
-- how to get it. Show or hide it as the list fills.
function UI.Empty(parent, text, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	fs:SetPoint("TOP", parent, "TOP", 0, y or -60)
	fs:SetWidth(420)
	fs:SetJustifyH("CENTER")
	fs:SetText(text or "")
	return fs
end

-- ---------------------------------------------------------------------------------------------
-- Pages. Our own files add theirs with UI.AddPage; the tabs of the service modules come after the Desk.
--   { id = , order = 1, title = , build = function(parent) return frame end, refresh = fn, status = fn -> text }
local defs = {}
function UI.AddPage(def) defs[#defs + 1] = def end

local function build()
	main = buildFrame()
	content = buildContent(main)
	for _, m in ipairs(ns.DisplayModules()) do
		if m.buildPage then
			defs[#defs + 1] = { id = m.id, minH = m.pageMinH, order = m.pageOrder or 50, title = m.title or m.id, refresh = m.refreshPage, status = m.pageStatus,
				build = function(parent)
					local holder = CreateFrame("Frame", nil, parent)
					holder:SetAllPoints()
					m.buildPage(holder)
					return holder
				end }
		end
	end
	table.sort(defs, function(a, b) return (a.order or 99) < (b.order or 99) end)
	for _, d in ipairs(defs) do
		local ok, frame = pcall(d.build, content)
		if ok and frame then
			-- Every page sits in its own scroll area: when the window is shorter than the page needs (d.minH), the
			-- page keeps its height and a scroll bar appears, so nothing spills out of the window.
			local n = #pages + 1
			local scroll = tryFrame("ScrollFrame", "BFFPageScroll" .. n, content, "UIPanelScrollFrameTemplate") or CreateFrame("ScrollFrame", nil, content)
			scroll:SetPoint("TOPLEFT")
			scroll:SetPoint("BOTTOMRIGHT")
			if scroll.SetClipsChildren then scroll:SetClipsChildren(true) end
			frame:SetParent(scroll)
			frame:ClearAllPoints()
			frame:SetSize(600, 400)
			scroll:SetScrollChild(frame)
			pages[n] = { title = ns.Tr and ns.Tr(d.title) or d.title, frame = scroll, page = frame, scroll = scroll, minH = d.minH or 360, refresh = d.refresh,
				status = d.status, id = d.id }
		elseif not ok then
			if ns.Log then ns.Log("error", tostring(d.id) .. ": " .. tostring(frame)) end
			if geterrorhandler then geterrorhandler()(frame) end
		end
	end
	if #pages == 0 then -- nothing could be built: say so instead of an empty frame
		UI.Empty(content, L["No page could be shown. Type /bff log to see what went wrong."], -80)
	end
	-- the window may not be narrower than its (widest) row of tabs
	local need = math.max(MIN_W, math.min(MAX_W, buildTabs()))
	if main.SetResizeBounds then main:SetResizeBounds(need, MIN_H, MAX_W, MAX_H)
	elseif main.SetMinResize then main:SetMinResize(need, MIN_H) end
	if (main:GetWidth() or 0) < need then main:SetWidth(need) end
	if ns.Look then ns.Look.Apply(main) end
	if #pages > 0 then showPage(1) end
end

-- Lays out and redraws the page on screen (after a resize, a tab change, or when what it shows has changed).
function UI.Layout()
	if not (main and main:IsShown() and UI.current) then return end
	local p = pages[UI.current]
	if not p then return end
	if UI.status then
		local ok, text = pcall(p.status or function() return "" end)
		UI.status:SetText(ok and text or "")
	end
	-- size the page inside its scroll area: as wide as the window allows, never shorter than it needs
	if p.scroll and content then
		local w, h = tonumber(content:GetWidth()) or 0, tonumber(content:GetHeight()) or 0
		if w > 0 and h > 0 then
			local need = h + 1 < p.minH
			local bar = p.scroll.ScrollBar or (p.scroll.GetName and p.scroll:GetName() and _G[p.scroll:GetName() .. "ScrollBar"])
			p.scroll:ClearAllPoints()
			p.scroll:SetPoint("TOPLEFT")
			p.scroll:SetPoint("BOTTOMRIGHT", need and -24 or 0, 0)
			if type(bar) == "table" and bar.SetShown then bar:SetShown(need) end
			p.page:SetSize(math.max(100, w - (need and 24 or 0)), need and p.minH or h)
			if not need and p.scroll.SetVerticalScroll then p.scroll:SetVerticalScroll(0) end
		end
	end
	if p.refresh then p.refresh() end
end
UI.Refresh = UI.Layout

function UI.CurrentPage() return UI.current and pages[UI.current] or nil end
function UI.ShowPage(id)
	if id == "messages" and ns.Texts then return ns.Texts.Open() end -- the texts have a window of their own
	if not main then build() end
	main:Show()
	UI.hiddenForCombat = nil
	for i, p in ipairs(pages) do
		if p.id == id then showPage(i) return end
	end
end

function ns.ToggleWindow()
	if ns.off then -- switched off on this character (the key binding lands here)
		if ns.Switch.Ask then ns.Switch.Ask() end
		return
	end
	if not main then build() end
	main:SetShown(not main:IsShown())
	UI.hiddenForCombat = nil
	if main:IsShown() then
		if not ns.db.setupDone then UI.ShowPage("settings") else UI.Layout() end
	end
end

-- /bff reset: back to the default size, in the middle of the screen.
function UI.ResetPlace()
	ns.db.ui.main = {}
	ns.db.ui.chat = nil
	if not main then return end
	main:ClearAllPoints()
	main:SetPoint("CENTER")
	main:SetSize(DEF_W, DEF_H)
	UI.Layout()
end

ns.Listen("DESK_CHANGED", function() UI.Layout() end)
ns.Listen("LEDGER_CHANGED", function() UI.Layout() end)

-- Hidden in combat (Settings > General, off by default): the window goes away when a fight starts and comes back
-- after it. The window itself holds no protected button, so hiding and showing it in combat is allowed.
function UI.Combat(entering)
	if not main then return end
	if entering then
		if ns.db.ui.hideCombat and main:IsShown() then
			main:Hide()
			UI.hiddenForCombat = true
		end
	elseif UI.hiddenForCombat then
		UI.hiddenForCombat = nil
		main:Show()
		UI.Layout()
	end
end
ns.On("PLAYER_REGEN_DISABLED", function() UI.Combat(true) end)
ns.On("PLAYER_REGEN_ENABLED", function() UI.Combat(false) end)

ns.AddStrings("frFR", {
	["No page could be shown. Type /bff log to see what went wrong."] = "Aucune page n'a pu être affichée. Tapez /bff log pour voir ce qui n'a pas marché.",
})
