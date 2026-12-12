-- The enchant picker: a searchable list of the enchants you know, opened from a customer's conversation. Type what
-- they said ("4% speed", "crus", "15 agi 2h") or scroll; a click puts the enchant on their order. It stays open so
-- several can be added; the order's lines are listed at the bottom, each removable.
local ADDON, ns = ...
local L = ns.L
local P = {}
ns.Picker = P

local ROWS, ROW_H, W = 11, 22, 300
local f

local function ticket()
	local t = f.name and ns.Desk.FindByUnitName(ns.KeyOf(f.name))
	if t and t.stage == "done" then return nil end
	return t
end

local function refresh()
	if not (f and f:IsShown()) then return end
	local E = ns.Enchanting
	local list = E and E.Search(f.search:GetText() or "", 200) or {}
	f.list = list
	f.offset = math.max(0, math.min(f.offset or 0, #list - ROWS))
	for i, row in ipairs(f.rows) do
		local e = list[f.offset + i]
		row:SetShown(e ~= nil)
		if e then
			row.entry = e
			row.icon:SetTexture(e.icon or "Interface\\Icons\\Trade_Engraving")
			row.text:SetText(e.label)
			row.slot:SetText(e.slotTitle or "")
		end
	end
	if #list == 0 then
		f.empty:SetText(#(E and E.All() or {}) == 0 and L["Open your Enchanting book once so BFF can read your recipes."] or L["No enchant you know fits that."])
	else
		f.empty:SetText("")
	end
	f.count:SetText(#list > ROWS and ("%d-%d / %d"):format(f.offset + 1, math.min(#list, f.offset + ROWS), #list) or "")
	-- their order so far
	local t, n = ticket(), 0
	for _, line in ipairs(t and t.lines or {}) do
		if not line.done and n < #f.order then
			n = n + 1
			local o, m = f.order[n], ns.modules[line.module]
			local icon, label = "Interface\\Icons\\INV_Misc_QuestionMark", line.service
			if m and m.short then icon, label = m.short(line, ns.Lang()) end
			o.line = line
			o.text:SetText("|T" .. tostring(icon) .. ":14|t " .. tostring(label))
			o:Show()
		end
	end
	for i = n + 1, #f.order do f.order[i]:Hide() end
	f.orderTitle:SetText(n > 0 and L["On their order (click to remove):"] or L["Nothing on their order yet."])
end
P.Refresh = refresh

local function build()
	f = CreateFrame("Frame", "BFFPicker", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(W, 96 + ROWS * ROW_H + 100)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if ns.Look and ns.Look.Locked() then return end self:StartMoving() end)
	if ns.Look then ns.Look.Apply(f) end
	f:SetScript("OnDragStop", function(self) self.placed = true self:StopMovingOrSizing() end) -- where you put it, it stays
	f:SetClampedToScreen(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		f:SetBackdropColor(0, 0, 0, 1)
	end
	local solid = f:CreateTexture(nil, "BACKGROUND")
	solid:SetPoint("TOPLEFT", 6, -6)
	solid:SetPoint("BOTTOMRIGHT", -6, 6)
	solid:SetColorTexture(0.05, 0.05, 0.06, 1)
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 14, -14)
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.search:SetSize(W - 40, 20)
	f.search:SetPoint("TOPLEFT", 20, -38)
	f.search:SetAutoFocus(false)
	f.search:SetScript("OnTextChanged", function() f.offset = 0 refresh() end)
	f.search:SetScript("OnEscapePressed", function() f:Hide() end)
	f.search:SetScript("OnEnterPressed", function()
		if f.list and f.list[1] then P.Pick(f.list[1]) end
	end)
	f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.hint:SetPoint("TOPLEFT", 14, -62)
	f.hint:SetText(L["Type what they said: 4% speed, crus, 15 agi 2h. Enter takes the first."])
	f.rows = {}
	for i = 1, ROWS do
		local row = CreateFrame("Button", nil, f)
		row:SetSize(W - 28, ROW_H)
		row:SetPoint("TOPLEFT", 14, -78 - (i - 1) * ROW_H)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(18, 18)
		row.icon:SetPoint("LEFT", 2, 0)
		row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.text:SetPoint("LEFT", 26, 0)
		row.slot = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		row.slot:SetPoint("RIGHT", -4, 0)
		row.text:SetPoint("RIGHT", row.slot, "LEFT", -6, 0)
		row.text:SetJustifyH("LEFT")
		row.text:SetWordWrap(false)
		row:SetScript("OnClick", function(self) if self.entry then P.Pick(self.entry) end end)
		row:SetScript("OnEnter", function(self)
			local e = self.entry
			if not e then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(e.name or e.label)
			if e.description then GameTooltip:AddLine(e.description, 1, 1, 1, true) end
			for _, r in ipairs(e.reagents or {}) do
				GameTooltip:AddLine((r.count or 1) .. " x " .. tostring(r.name or r.id), 0.7, 0.9, 0.7)
			end
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.rows[i] = row
	end
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta) f.offset = (f.offset or 0) - delta * 3 refresh() end)
	f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	f.empty:SetPoint("TOPLEFT", 16, -90)
	f.empty:SetPoint("RIGHT", -16, 0)
	f.empty:SetJustifyH("LEFT")
	f.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.count:SetPoint("TOPRIGHT", -16, -80 - ROWS * ROW_H)
	f.orderTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.orderTitle:SetPoint("TOPLEFT", 14, -80 - ROWS * ROW_H)
	f.order = {}
	for i = 1, 4 do
		local o = CreateFrame("Button", nil, f)
		o:SetSize(W - 28, 18)
		o:SetPoint("TOPLEFT", 14, -96 - ROWS * ROW_H - (i - 1) * 18)
		o:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		o.text = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		o.text:SetPoint("LEFT", 2, 0)
		o:SetScript("OnClick", function(self)
			local t = ticket()
			if t and self.line then ns.Desk.RemoveLine(t, self.line) end
		end)
		f.order[i] = o
	end
	if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BFFPicker" end
	ns.Listen("DESK_CHANGED", refresh)
	ns.Listen("MODULES_CHANGED", refresh)
end

function P.Pick(entry)
	if not (f and f.name and ns.Enchanting) then return end
	ns.Desk.Pick(f.name, ns.Enchanting.Line(entry.key)) -- on the order, and with them in the group the next thing to do
	f.search:SetText("")
	refresh()
end

function P.Open(name, anchor)
	if not f then build() end
	f.name = name
	f.title:SetText(L["Enchant for %s"]:format(ns.FirstName(name)))
	f.offset = 0
	f.search:SetText("")
	if anchor and not f.placed then
		-- beside the conversation window, on the side with room for it: it must not cover what it fills
		local es, ps = anchor.GetEffectiveScale and anchor:GetEffectiveScale() or 1, UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
		local right, wide = anchor.GetRight and anchor:GetRight(), UIParent.GetWidth and UIParent:GetWidth()
		local fs = f.GetEffectiveScale and f:GetEffectiveScale() or 1
		f:ClearAllPoints()
		if tonumber(right) and tonumber(wide) and right * (tonumber(es) or 1) + (W + 4) * (tonumber(fs) or 1) > wide * (tonumber(ps) or 1) then
			f:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -4, 0)
		else
			f:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
		end
	end
	f:Show()
	if f.Raise then f:Raise() end
	f.search:SetFocus()
	refresh()
end
