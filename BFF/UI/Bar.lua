-- The one-key bar: a small movable panel listing what to do next. The first line is what your key does; the lines
-- under it are what comes after, and any of them can be clicked to do it out of turn. The buttons are secure
-- action buttons, so a spell goes through the game's own cast path; a trade or a removal runs in the click
-- handler, which the client accepts because it comes from a key press or click.
local ADDON, ns = ...
local L = ns.L
local D = ns.Desk
local Bar = {}
ns.Bar = Bar

local IDLE_ICON = "Interface\\Icons\\INV_Misc_Book_11"
local ROWS, TOP_H, ROW_H, WIDTH = 4, 56, 26, 360
local bar, rows, actions, lastClick = nil, {}, {}, 0

local function boundKey()
	if not GetBindingKey then return nil end
	local key = GetBindingKey("CLICK " .. ns.actionButton .. ":LeftButton")
	if key and GetBindingText then return GetBindingText(key) end
	return key
end

-- Three sizes. "full": the big button, up to four lines. "small": one slim line. "mini": a little pill with the
-- icon and a count, used on its own while there is nothing to do (unless you switched that off).
local LAYOUT = {
	full = { w = WIDTH, h = TOP_H, button = 40, x = 8, y = -8 },
	small = { w = 250, h = 32, button = 22, x = 5, y = -5 },
	mini = { w = 118, h = 26, button = 18, x = 4, y = -4 },
}
local shownMode
local function modeFor(ready)
	local size = ns.db.ui.barSize == "small" and "small" or "full"
	if not ready and ns.db.ui.barIdleMini ~= false then return "mini" end
	return size
end
local function layout(mode)
	if mode == shownMode then return true end
	if InCombatLockdown and InCombatLockdown() then return false end -- the size changes when the fight ends
	shownMode = mode
	local l = LAYOUT[mode]
	bar:SetWidth(l.w)
	local b = rows[1].button
	b:SetSize(l.button, l.button)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", l.x, l.y)
	rows[1].text:ClearAllPoints()
	bar.sub:ClearAllPoints()
	if mode == "full" then
		rows[1].text:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, -2)
		bar.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 8, 2)
	else
		rows[1].text:SetPoint("LEFT", b, "RIGHT", 6, 0)
		bar.sub:SetPoint("LEFT", b, "RIGHT", 6, 0)
	end
	rows[1].text:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
	rows[1].text:SetFontObject(mode == "full" and "GameFontHighlight" or "GameFontHighlightSmall")
	return true
end

function Bar.Refresh()
	if not bar then return end
	local probe = D.NextActions(1)
	local mode = modeFor(probe[1].kind ~= "idle")
	if not layout(mode) then mode = shownMode or "full" end
	actions = D.NextActions(mode == "full" and ROWS or 1)
	local first = actions[1]
	local ready = first.kind ~= "idle"
	local key = boundKey()
	for i, row in ipairs(rows) do
		local a = actions[i]
		if a then
			row.icon:SetTexture(a.icon or IDLE_ICON)
			if row.icon.SetDesaturated then row.icon:SetDesaturated(a.kind == "idle") end
			row.text:SetText((i > 1 and a.kind ~= "idle" and ("|cff999999" .. i .. ".|r ") or "") .. (a.text or "") .. ((a.kind == "trade" and ns.Guards and ns.Guards.RangeText and a.ticket) and ("  " .. (ns.Guards.RangeText(a.ticket) or "")) or ""))
		end
	end
	local gauge = ""
	for _, m in ipairs(ns.ActiveModules()) do
		if m.gauges then
			local ok, list = pcall(m.gauges)
			for _, g in ipairs(ok and list or {}) do
				gauge = gauge .. "   |T" .. tostring(g.icon) .. ":12|t " .. (g.low and "|cffff4c4c" or "|cffffffff") .. g.count .. "|r"
			end
		end
	end
	bar.gauge:SetText(mode == "full" and gauge or "")
	if mode == "mini" then
		-- the pill: just how many people are waiting or asking
		local n = #D.Queue() + #D.Leads()
		bar.sub:SetText(n > 0 and ("|cffffd100" .. n .. "|r " .. L["waiting"]) or ("|cff999999" .. L["listening"] .. "|r"))
	elseif mode == "small" then
		bar.sub:SetText("")
	elseif ready then
		bar.sub:SetText("|cff40e659" .. (key and L["Press %s"]:format(key) or L["Click the button"]) .. "|r")
	else
		bar.sub:SetText(L["%d in queue, %d requests"]:format(#D.Queue(), #D.Leads()))
	end
	-- "Open anyway" for the first portal that is waiting for someone's payment
	local held
	for _, a in ipairs(actions) do
		if a.collect and a.item then held = a.item break end
	end
	bar.anyway.item = held
	bar.anyway:SetShown(held ~= nil and mode == "full")

	if InCombatLockdown and InCombatLockdown() then return end -- secure buttons cannot change in combat
	bar:SetHeight(LAYOUT[mode].h + math.max(0, #actions - 1) * ROW_H + (#actions > 1 and 6 or 0))
	for i, row in ipairs(rows) do
		local a = actions[i]
		row.button:SetShown(a ~= nil)
		row.text:SetShown(a ~= nil and mode ~= "mini")
		local kind = (a and a.kind == "spell" and a.spell) and "spell" or nil
		local spell = kind and a.spell or nil
		-- using an item (drink your own water, a mage scroll) is a secure click too
		local item, unit
		if a and a.kind == "item" and a.itemUse then kind, item, unit = "item", a.itemUse, a.unit end
		local macro = a and a.macro or nil -- an enchant cast inside the open trade
		if macro then kind = "macro" end
		if row.button:GetAttribute("type") ~= kind or row.button:GetAttribute("spell") ~= spell
			or row.button:GetAttribute("item") ~= item or row.button:GetAttribute("unit") ~= unit
			or row.button:GetAttribute("macrotext") ~= macro then
			row.button:SetAttribute("macrotext", macro)
			row.button:SetAttribute("type", kind)
			row.button:SetAttribute("spell", spell)
			row.button:SetAttribute("item", item)
			row.button:SetAttribute("unit", unit)
		end
	end
end

local function build()
	bar = CreateFrame("Frame", "BFFBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	bar:SetSize(WIDTH, TOP_H)
	if bar.SetBackdrop then
		bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		bar:SetBackdropColor(0.06, 0.05, 0.04, 0.95)
		bar:SetBackdropBorderColor(1, 0.82, 0, 0.9)
	end
	local s = ns.db.ui.barPlace
	-- anchored by its top edge, so it grows downwards when there is more to do
	if s and s.x and s.top then bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", s.x, s.top)
	else bar:SetPoint("TOP", UIParent, "CENTER", 0, -190) end
	bar:SetClampedToScreen(true)
	bar:SetMovable(true)
	bar:EnableMouse(true)
	if ns.Look then ns.Look.Apply(bar) end
	local function startMove()
		if InCombatLockdown and InCombatLockdown() then return end
		if ns.Look and ns.Look.Locked() then return end
		bar.moving = true
		bar:StartMoving()
	end
	local function stopMove()
		if not bar.moving then return end
		bar.moving = false
		bar:StopMovingOrSizing()
		local x, top = bar:GetLeft(), bar:GetTop()
		if x and top then
			ns.db.ui.barPlace = { x = x, top = top }
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
		end
	end
	bar:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then startMove() end end)
	bar:SetScript("OnMouseUp", function(_, btn)
		if btn == "RightButton" then Bar.Menu() else stopMove() end
	end)
	bar:SetScript("OnHide", stopMove)

	for i = 1, ROWS do
		local size = i == 1 and 40 or 22
		local b = CreateFrame("Button", i == 1 and ns.actionButton or (ns.actionButton .. i), bar, "SecureActionButtonTemplate")
		b:SetSize(size, size)
		if i == 1 then b:SetPoint("TOPLEFT", 8, -8) else b:SetPoint("TOPLEFT", 17, -TOP_H - (i - 2) * ROW_H) end
		b:RegisterForClicks("AnyUp", "AnyDown") -- works with either "cast on key down" setting
		local icon = b:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
		b:RegisterForDrag("LeftButton")
		b:SetScript("OnDragStart", startMove)
		b:SetScript("OnDragStop", stopMove)
		-- "open the trade" with "Mark the customer when I open the trade" on: the icon goes on with the same press
		b:SetScript("PreClick", function(self, _, down)
			local a = actions[i]
			-- (a cast, an item or a macro is the button's own protected step: nothing is added to it)
			if not (a and ns.Marks) or a.macro or (a.kind == "spell" and a.spell) or (a.kind == "item" and a.itemUse) then return end
			local set
			if a.kind == "trade" and a.ticket and ns.Marks.Auto() then set = ns.Marks.Arm(self, a.ticket.key, down, false) end
			-- an icon set a minute ago goes with this press
			if not set then ns.Marks.ArmDue(self, down) end
		end)
		b:SetScript("PostClick", function(_, _, down)
			if actions[i] and actions[i].afterClick then
				if not down then pcall(actions[i].afterClick, actions[i]) end
				return
			end
			-- a key press clicks twice (down and up): act once
			local t = GetTime()
			if t - lastClick < 0.5 then return end
			lastClick = t
			D.ClickAction(actions[i])
			Bar.Refresh()
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(actions[i] and actions[i].text or "BFF")
			GameTooltip:AddLine(i == 1 and L["Drag to move. Bind a key in Options > Keybindings > BFF. Right-click the bar for its size and to hide it."]
				or L["Click to do this now, ahead of the line above."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		local text = bar:CreateFontString(nil, "OVERLAY", i == 1 and "GameFontHighlight" or "GameFontHighlightSmall")
		if i == 1 then text:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, -2) else text:SetPoint("LEFT", b, "RIGHT", 8, 0) end
		text:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
		text:SetJustifyH("LEFT")
		text:SetWordWrap(false)
		rows[i] = { button = b, icon = icon, text = text }
	end
	bar.sub = bar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	bar.sub:SetPoint("BOTTOMLEFT", rows[1].button, "BOTTOMRIGHT", 8, 2)
	bar.sub:SetJustifyH("LEFT")
	bar.gauge = bar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	bar.gauge:SetPoint("LEFT", bar.sub, "RIGHT", 4, 0)
	bar.anyway = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
	bar.anyway:SetSize(100, 18)
	bar.anyway:SetPoint("TOPRIGHT", -6, -32)
	bar.anyway:SetText(L["Open anyway"])
	bar.anyway:SetScript("OnClick", function(self)
		if self.item then D.OpenAnyway(self.item) end
	end)
	bar.anyway:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Open anyway"])
		GameTooltip:AddLine(L["Stop waiting for the payments and offer the portal now. Whoever has not paid is marked as owing."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	bar.anyway:SetScript("OnLeave", function() GameTooltip:Hide() end)
	bar.anyway:Hide()
end

-- Shows or hides the bar from the setting. In combat the game does not let a frame with a secure button be
-- shown or hidden by addon code: it is done when combat ends.
function Bar.Mode() return shownMode end
function Bar.Wanted()
	if ns.db.ui.bar == false then return false end
	-- with the shop closed there is nothing to do next: the bar goes away, unless you want it to stay
	if not ns.db.open and ns.db.ui.barWhenClosed ~= true then return false end
	return true
end
function Bar.Apply()
	if not bar then return end
	if InCombatLockdown and InCombatLockdown() then return end
	local want = Bar.Wanted()
	if bar:IsShown() ~= want then bar:SetShown(want) end
	Bar.Refresh()
end
-- Right-click on the bar: its size, when it shows, and the way to the window.
function Bar.Menu()
	local ui = ns.db.ui
	local function set(key, value) ui[key] = value Bar.Apply() end
	ns.UI.OpenMenu(bar, {
		{ text = L["Open the BFF window"], pick = function() ns.ToggleWindow() end },
		{ text = L["Full size"], checked = ui.barSize ~= "small", pick = function() set("barSize", "full") end },
		{ text = L["Small (one line)"], checked = ui.barSize == "small", pick = function() set("barSize", "small") end },
		{ text = L["Shrink while there is nothing to do"], checked = ui.barIdleMini ~= false, pick = function() set("barIdleMini", ui.barIdleMini == false) end },
		{ text = L["Stay on screen when the shop is closed"], checked = ui.barWhenClosed == true, pick = function() set("barWhenClosed", ui.barWhenClosed ~= true) end },
		{ text = L["Hide this bar"], pick = function()
			set("bar", false)
			ns.Print(L["Bar hidden. /bff bar brings it back; so does Settings."])
		end },
	})
end
function Bar.Toggle()
	ns.db.ui.bar = (ns.db.ui.bar == false)
	Bar.Apply()
end

ns.Listen("READY", function()
	build()
	Bar.Apply()
	ns.Listen("DESK_CHANGED", Bar.Apply)
	ns.On("PLAYER_REGEN_ENABLED", Bar.Apply)
	ns.On("UPDATE_BINDINGS", Bar.Refresh)
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1, Bar.Refresh) end
end)
