-- Slot filters, a searchable list and one selected recipe. The window opens only by local link or slash command.
local ADDON, S = ...
local B, L = S.Book, S.L
local W, H, ROWS = 768, 468, 9
local win, book, slot, page, results, selected, choice, failed
local function label(parent, font, x, y, width, height, align)
	local l = parent:CreateFontString(nil, "OVERLAY", font)
	l:SetPoint("TOPLEFT", x, -y)
	l:SetSize(width, height)
	l:SetJustifyH(align or "LEFT")
	l:SetWordWrap(height > 20)
	return l
end
local function button(f, text, x, y, w, run)
	local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	b:SetPoint("TOPLEFT", x, -y)
	b:SetSize(w, 24)
	b:SetText(text)
	b:SetScript("OnClick", run)
	return b
end
local function row(f, x, y, width, height)
	local b = CreateFrame("Button", nil, f)
	b:SetPoint("TOPLEFT", x, -y)
	b:SetSize(width, height)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	return b
end
local function tint(b, on)
	if on then b.bg:SetColorTexture(0.10, 0.53, 0.45, 0.48)
	else b.bg:SetColorTexture(1, 1, 1, 0.045) end
end
local function icon(f, size, x, y)
	local t = f:CreateTexture(nil, "ARTWORK")
	t:SetPoint("TOPLEFT", x, -y)
	t:SetSize(size, size)
	t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	return t
end
local function setPage(n)
	page = math.max(1, math.min(math.ceil(#results / ROWS), n))
	B.Refresh()
end
local function filter()
	if not (win and book) then return end
	results = B.Search(book, win.search:GetText(), slot)
	page, selected, choice, failed = 1, nil, 1, nil
	B.Refresh()
end
local function selectRow(r, retry)
	if not r then return end
	selected, choice, failed = r, 1, nil
	B.Request(book, r, retry)
	B.Refresh()
end
local function moveBook(step)
	for i, b in ipairs(B.recent) do
		if b == book and B.recent[i + step] then B.Open(B.recent[i + step].handle) return end
	end
end

local function build()
	local f = CreateFrame("Frame", "BFFShopperBookFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(W, H)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0.045, 0.052, 0.06, 0.98)
	end
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	f:EnableMouseWheel(true)
	f:SetScript("OnMouseWheel", function(_, delta) setPage(page + (delta > 0 and -1 or 1)) end)
	if UISpecialFrames then table.insert(UISpecialFrames, "BFFShopperBookFrame") end
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 0, 0)
	icon(f, 28, 16, 13):SetTexture("Interface\\Icons\\INV_Misc_Book_11")
	f.title = label(f, "GameFontNormalLarge", 54, 16, 534, 20)
	f.prev = button(f, "<", 614, 14, 24, function() moveBook(-1) end)
	f.counter = label(f, "GameFontHighlightSmall", 639, 16, 58, 18, "CENTER")
	f.next = button(f, ">", 699, 14, 24, function() moveBook(1) end)

	-- Each slot with an offer gets one button, in the same order as the enchanter's own book.
	label(f, "GameFontNormal", 18, 59, 120, 18):SetText(L["Equipment"])
	f.slots = {}
	for i = 1, #S.BookSlots + 2 do
		local b = row(f, 14, 88 + (i - 1) * 28, 128, 26)
		b.name = label(b, "GameFontHighlightSmall", 6, 4, 90, 18)
		b.count = label(b, "GameFontNormalSmall", 97, 4, 25, 18, "RIGHT")
		b:SetScript("OnClick", function(self) slot = self.slot filter() end)
		f.slots[i] = b
	end
	f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.search:SetPoint("TOPLEFT", 162, -56)
	f.search:SetSize(250, 24)
	f.search:SetMaxLetters(60)
	f.search:SetAutoFocus(false)
	f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	f.search:SetScript("OnTextChanged", filter)
	f.placeholder = label(f.search, "GameFontDisableSmall", 6, 3, 238, 18)
	f.placeholder:SetText(L["Search by name or stat, e.g. 7 agi"])
	f.clear = button(f, "X", 422, 55, 24, function() f.search:SetText("") end)
	f.empty = label(f, "GameFontDisable", 159, 115, 284, 54, "CENTER")
	f.empty:SetText(L["No enchants match this search."])
	f.rows = {}
	for i = 1, ROWS do
		local b = row(f, 154, 88 + (i - 1) * 36, 292, 34)
		b.icon = icon(b, 26, 4, 4)
		b.name = label(b, "GameFontHighlight", 37, 1, 249, 16)
		b.effect = label(b, "GameFontNormalSmall", 37, 17, 249, 15)
		b:SetScript("OnClick", function(self) selectRow(self.recipe) end)
		b:SetScript("OnEnter", function(self)
			if not self.recipe or not GameTooltip.SetSpellByID then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetSpellByID, GameTooltip, self.recipe.id)
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.rows[i] = b
	end
	f.back = button(f, "<", 154, 425, 30, function() setPage(page - 1) end)
	f.page = label(f, "GameFontHighlightSmall", 187, 427, 226, 20, "CENTER")
	f.more = button(f, ">", 416, 425, 30, function() setPage(page + 1) end)

	f.recipe = label(f, "GameFontNormal", 462, 51, 290, 40)
	f.status = label(f, "GameFontHighlightSmall", 462, 90, 290, 28)
	f.quotes = {}
	for i = 1, 2 do
		local b = row(f, 462, 121 + (i - 1) * 24, 290, 22)
		b.text = label(b, "GameFontHighlightSmall", 6, 2, 278, 18)
		b.which = i
		b:SetScript("OnClick", function(self) choice = self.which B.Refresh() end)
		f.quotes[i] = b
	end
	f.materials = label(f, "GameFontNormalSmall", 464, 171, 224, 18)
	f.bags = label(f, "GameFontNormalSmall", 681, 171, 69, 18, "RIGHT")
	f.bags:SetText(L["In bags"])
	f.items = {}
	for i = 1, 12 do
		local b = row(f, 462, 191 + (i - 1) * 19, 290, 18)
		b.icon = icon(b, 16, 1, 1)
		b.name = label(b, "GameFontHighlightSmall", 23, 0, 194, 18)
		b.count = label(b, "GameFontHighlightSmall", 219, 0, 66, 18, "RIGHT")
		b:SetScript("OnEnter", function(self)
			if not self.item then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink("item:" .. self.item.id)
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.items[i] = b
	end
	f.retry = button(f, L["Refresh"], 462, 425, 80, function() selectRow(selected, true) end)
	f.list = button(f, L["Make list"], 545, 425, 84, function()
		if not (selected and selected.detail and #selected.detail.items > 0) then return end
		local copy = {}
		for i, it in ipairs(selected.detail.items) do copy[i] = { id = it.id, count = it.count } end
		local list = S.Add(book.sender, copy, { selected.id }, book.demo and "test" or "book")
		f:Hide()
		S.Open(list)
	end)
	f.order = button(f, L["Whisper order"], 632, 425, 120, function()
		failed = not B.Order(book, selected, choice)
		B.Refresh()
	end)
	f:Hide()
	return f
end

local function drawSlots()
	local n = 0
	local function show(id, title, count)
		n = n + 1
		local b = win.slots[n]
		b.slot = id
		b.name:SetText(title:sub(1, 1):upper() .. title:sub(2))
		b.count:SetText(count)
		tint(b, slot == id)
		b:Show()
	end
	show(nil, L["All"], #book.all)
	local lang = GetLocale and GetLocale() == "frFR" and 2 or 1
	for id, names in ipairs(S.BookSlots) do
		if book.counts[id] then show(id, names[lang], book.counts[id]) end
	end
	if book.counts[0] then show(0, L["Other"], book.counts[0]) end
	for i = n + 1, #win.slots do win.slots[i]:Hide() end
end

local function drawRows()
	local pages = math.max(1, math.ceil(#results / ROWS))
	win.empty:SetShown(#results == 0)
	win.placeholder:SetShown((win.search:GetText() or "") == "")
	win.back:SetEnabled(page > 1)
	win.more:SetEnabled(page < pages)
	win.page:SetText(L["%d enchants   •   %d / %d"]:format(#results, page, pages))
	for i, b in ipairs(win.rows) do
		local r = results[(page - 1) * ROWS + i]
		b.recipe = r
		if r then
			tint(b, selected == r)
			b.name:SetText((r.name:gsub("^Enchant ", ""):gsub("^Enchantement ", "")))
			b.effect:SetText(r.effect)
			local texture = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
			local ok, id = pcall(texture, r.id)
			b.icon:SetTexture(ok and id or "Interface\\Icons\\Trade_Engraving")
		end
		b:SetShown(r ~= nil)
	end
end

local function drawDetails()
	local d = selected and selected.detail
	local valid = B.Valid(book)
	local sent = B.Sent(selected)
	local stale = B.Stale(book, selected)
	local both = d and #d.quotes == 2
	local status = ""
	if not valid then status = L["Book expired. Ask for a new copy."]
	elseif not selected then status = L["Select an enchant to see its price and materials."]
	elseif book.demo then status = selected.hidden and L["Preview only. Hidden from customers."] or L["Preview only. Orders are disabled."]
	elseif selected.pending then status = L["Checking price and materials..."]
	elseif selected.error then status = selected.error
	elseif stale then status = L["Refresh the price before ordering."]
	elseif failed then status = L["Could not send. Whisper the seller directly."]
	elseif sent then status = L["Order whispered."]
	elseif both then status = L["Choose whose materials to use."] end
	win.recipe:SetText(selected and selected.name or L["Price and materials"])
	win.status:SetText(status)
	for i, b in ipairs(win.quotes) do
		local q = d and d.quotes[i]
		if q then
			tint(b, choice == i)
			b.text:SetText((both and (choice == i and "> " or "    ") or "") .. B.Price(q))
		end
		b:SetShown(q ~= nil)
	end
	local haveItems = d and #d.items > 0
	win.materials:SetText(d and (haveItems and L["Materials"] or L["Materials unknown"]) or "")
	win.bags:SetShown(haveItems and true or false)
	for i, b in ipairs(win.items) do
		local it = d and d.items[i]
		b.item = it
		if it then
			local have = S.Have(it.id)
			b.icon:SetTexture(S.ItemIcon(it))
			b.name:SetText(S.ItemName(it) or ("#" .. it.id))
			b.count:SetText(("%d / %d"):format(have, it.count))
			if have >= it.count then b.count:SetTextColor(0.25, 0.9, 0.35) else b.count:SetTextColor(1, 0.82, 0) end
		end
		b:SetShown(it ~= nil)
	end
	win.retry:SetEnabled(valid and not book.demo and selected ~= nil and not selected.pending)
	win.list:SetEnabled(haveItems and true or false)
	win.order:SetEnabled(valid and not book.demo and d ~= nil and not stale and not sent and selected.fallback ~= nil)
end

function B.IsOpen() return win ~= nil and win:IsShown() end
function B.RefreshItems()
	if B.IsOpen() and selected and selected.detail then drawDetails() end
end
function B.Refresh()
	if not (B.IsOpen() and book and results) then return end
	local at
	for i, b in ipairs(B.recent) do if b == book then at = i end end
	local several = at and #B.recent > 1 or false
	win.prev:SetShown(several)
	win.next:SetShown(several)
	win.counter:SetShown(several)
	if several then
		win.prev:SetEnabled(at > 1)
		win.next:SetEnabled(at < #B.recent)
		win.counter:SetText(at .. " / " .. #B.recent)
	end
	drawSlots()
	drawRows()
	drawDetails()
end

function B.Show(b)
	win = win or build()
	book, slot = b, nil
	win.title:SetText(L["Enchanting book"] .. "   |cffffffff" .. b.sender .. "|r")
	win.search:SetText("")
	win.search:ClearFocus()
	filter()
	win:Show()
	B.Refresh()
	if b.demo then selectRow(b.sample and b.byID[20034] or b.all[1]) end
end
