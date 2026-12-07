-- The Mage guide tab: every rank of conjured water and food (when you learn it, who can use it), and the optional
-- things a mage can go and collect, with where each comes from. A click on a row gives the Wowhead link to copy
-- (an addon cannot open a web page).
local ADDON, M = ...
local BFF = BFF
local L = BFF.L
local UI = BFF.UI

local ROW_H = 18
local page = { rows = {} }

local function known(id)
	if not id then return nil end
	if M.spellKnown then return M.spellKnown(id) end
	return nil
end

-- A small window with the link selected, ready for Ctrl+C.
local linkBox
local function showLink(title, url)
	if not url then return end
	if not linkBox then
		linkBox = CreateFrame("Frame", "BFFLinkBox", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		linkBox:SetSize(460, 84)
		linkBox:SetPoint("CENTER", 0, 120)
		linkBox:SetFrameStrata("FULLSCREEN_DIALOG")
		if linkBox.SetBackdrop then
			linkBox:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
			linkBox:SetBackdropColor(0.06, 0.05, 0.04, 1)
		end
		linkBox:EnableMouse(true)
		linkBox.title = linkBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		linkBox.title:SetPoint("TOPLEFT", 14, -12)
		linkBox.hint = linkBox:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		linkBox.hint:SetPoint("BOTTOMLEFT", 14, 12)
		linkBox.hint:SetText(L["Press Ctrl+C to copy, then paste it in your browser. Esc closes."])
		linkBox.edit = CreateFrame("EditBox", nil, linkBox, "InputBoxTemplate")
		linkBox.edit:SetHeight(20)
		linkBox.edit:SetPoint("TOPLEFT", 18, -32)
		linkBox.edit:SetPoint("RIGHT", -14, 0)
		linkBox.edit:SetAutoFocus(true)
		linkBox.edit:SetScript("OnEscapePressed", function() linkBox:Hide() end)
		linkBox.edit:SetScript("OnEnterPressed", function() linkBox:Hide() end)
		linkBox.edit:SetScript("OnTextChanged", function(self) -- keep the link intact whatever is typed
			if self.url and self:GetText() ~= self.url then self:SetText(self.url) self:HighlightText() end
		end)
		local close = CreateFrame("Button", nil, linkBox, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 0, 0)
	end
	linkBox.title:SetText(title)
	linkBox.edit.url = url
	linkBox.edit:SetText(url)
	linkBox:Show()
	linkBox.edit:SetFocus()
	linkBox.edit:HighlightText()
end
M.showLink = showLink

local function makeRow(parent, i)
	local r = UI.Row(parent, ROW_H, i)
	r.tick = r:CreateTexture(nil, "ARTWORK")
	r.tick:SetSize(14, 14)
	r.tick:SetPoint("LEFT", 2, 0)
	r.a = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.a:SetPoint("LEFT", 20, 0)
	r.a:SetJustifyH("LEFT")
	r.a:SetWordWrap(false)
	r.b = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	r.b:SetPoint("RIGHT", -4, 0)
	r.b:SetJustifyH("RIGHT")
	r.b:SetWordWrap(false)
	r.a:SetPoint("RIGHT", r.b, "LEFT", -6, 0)
	r:SetScript("OnMouseUp", function(self) showLink(self.linkTitle, self.url) end)
	return r
end

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f
	local left = CreateFrame("Frame", nil, f)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -10, 0)
	local right = CreateFrame("Frame", nil, f)
	right:SetPoint("TOPLEFT", f, "TOP", 10, 0)
	right:SetPoint("BOTTOMRIGHT")
	local n = 0
	local function list(side, y, entries, paint)
		for _, e in ipairs(entries) do
			n = n + 1
			local r = makeRow(side, n)
			r:SetPoint("TOPLEFT", 0, y)
			r:SetPoint("RIGHT")
			r.entry, r.paint = e, paint
			page.rows[#page.rows + 1] = r
			y = y - ROW_H
		end
		return y
	end
	local function supply(r, e)
		local have = known(e.spell)
		r.a:SetText(e.rank .. ".  " .. (e.item or "") .. "  |cff999999" .. L["learn %d"]:format(e.learn or 0) .. "|r")
		r.b:SetText(L["use from %d"]:format(e.useLevel or 1))
		r.tipTitle = (e.item or "") .. "  (" .. L["Rank %d"]:format(e.rank) .. ")"
		r.tipText = (e.learn and (L["Learned at level %d"]:format(e.learn) .. (e.source and (": " .. e.source) or "") .. "\n") or "")
			.. (e.useLevel and (L["The customer must be level %d to use it."]:format(e.useLevel) .. "\n") or "")
			.. (e.restores and (e.restores .. "\n") or "") .. L["Click for the Wowhead link."]
		return have, e.learn
	end
	local function collect(r, e)
		r.a:SetText(e.name)
		r.b:SetText(e.where or "")
		r.tipTitle = e.name
		r.tipText = (e.source or "") .. (e.level and ("\n" .. L["Requires level %d"]:format(e.level)) or "")
			.. (e.note and ("\n" .. e.note) or "") .. "\n" .. L["Click for the Wowhead link."]
		return known(e.spell), e.level
	end
	local G = M.GUIDE or {}
	local y = UI.Section(left, L["Conjured water"], -2)
	y = list(left, y, G.water or {}, supply)
	y = UI.Section(left, L["Conjured food"], y - 10)
	y = list(left, y, G.food or {}, supply)
	if G.gems and #G.gems > 0 then
		y = UI.Section(left, L["Mana gems"], y - 10)
		list(left, y, G.gems, collect)
	end
	y = UI.Section(right, L["Worth collecting"], -2)
	y = list(right, y, G.collect or {}, collect)
	page.note = right:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.note:SetPoint("TOPLEFT", 4, y - 10)
	page.note:SetPoint("RIGHT", -4, 0)
	page.note:SetJustifyH("LEFT")
	page.note:SetText(G.note or "")
	return f
end

local function refresh()
	if not page.frame then return end
	local level = UnitLevel and UnitLevel("player") or 60
	for _, r in ipairs(page.rows) do
		local have, need = r.paint(r, r.entry)
		r.url, r.linkTitle = r.entry.url, r.tipTitle
		if have then
			r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
			r.a:SetTextColor(0.25, 0.9, 0.35)
		elseif have == false and need and need > level then
			r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
			r.a:SetTextColor(0.6, 0.6, 0.6)
		else
			r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Waiting")
			r.a:SetTextColor(1, 1, 1)
		end
		r.tick:SetShown(have ~= nil)
	end
end

local _, class = UnitClass("player")
if class == "MAGE" then
	UI.AddPage({ minH = 480, id = "mageguide", order = 96, title = L["Mage guide"], build = build, refresh = refresh,
		status = function() return L["Green: you have it. Grey: not at your level yet. Click a row for its Wowhead link."] end })
end
