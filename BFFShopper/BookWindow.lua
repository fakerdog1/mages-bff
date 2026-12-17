-- Search, recipe details and cart review share a window so switching views preserves the buyer's place.
local ADDON, S = ...
local B, L, C = S.Book, S.L, S.Cart
local W, H, ROWS = 768, 496, 9
local win, book, slot, page, results, selected, choice, failed
local reviewing, materialPage = false, 1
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
	if not r or book.refreshing then return end
	local v = C.Entry(book, r)
	selected, choice, failed = r, v and C.Supplied(v) and 2 or 1, nil
	B.Request(book, r, retry)
	B.Refresh()
end
local function moveBook(step)
	for i, b in ipairs(B.recent) do
		if b == book and B.recent[i + step] then B.Open(B.recent[i + step].handle) return end
	end
end

local function viewCart(open)
	reviewing, materialPage = open, 1
	win.search:ClearFocus()
	if open and not book.demo and #book.cart > 0 and C.Stale(book) then C.Refresh(book) end
	B.Refresh()
end

local function buildCart(f)
	local p = CreateFrame("Frame", nil, f)
	f.cartView = p
	p:SetPoint("TOPLEFT", 0, -46)
	p:SetPoint("BOTTOMRIGHT")
	p.heading = label(p, "GameFontNormal", 17, 5, 270, 20)
	label(p, "GameFontNormalSmall", 426, 5, 158, 20):SetText(L["Materials"])
	for i, title in ipairs({ L["Total"], L["Bring"], L["Bags"] }) do
		label(p, "GameFontNormalSmall", 584 + (i - 1) * 55, 5, 55, 20, "CENTER"):SetText(title)
	end
	p.lines, p.items = {}, {}
	for i = 1, C.LIMIT do
		local y = 31 + (i - 1) * 26
		local b = row(p, 14, y, 397, 24)
		b.icon = icon(b, 20, 2, 2)
		b.name = label(b, "GameFontHighlightSmall", 28, 2, 197, 20)
		b.price = label(b, "GameFontNormalSmall", 226, 2, 65, 20, "RIGHT")
		b.less = button(b, "-", 295, 0, 24, function() C.Adjust(book, b.entry, -1) end)
		b.count = label(b, "GameFontHighlight", 319, 2, 24, 20, "CENTER")
		b.more = button(b, "+", 343, 0, 24, function() C.Adjust(book, b.entry, 1) end)
		b.remove = button(b, "X", 371, 0, 24, function() C.Adjust(book, b.entry, -b.entry.n) end)
		b:SetScript("OnEnter", function(self)
			if not self.entry then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.entry.name)
			if self.entry.quote then GameTooltip:AddLine(B.Price(self.entry.quote), 1, 0.82, 0) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		p.lines[i] = b
		local m = row(p, 421, y, 331, 24)
		m.icon = icon(m, 20, 2, 2)
		m.name = label(m, "GameFontHighlightSmall", 27, 2, 136, 20)
		m.total = label(m, "GameFontHighlightSmall", 163, 2, 55, 20, "CENTER")
		m.bring = label(m, "GameFontHighlightSmall", 218, 2, 55, 20, "CENTER")
		m.bags = label(m, "GameFontHighlightSmall", 273, 2, 55, 20, "CENTER")
		m:SetScript("OnEnter", function(self)
			if not self.item then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.item.id)
		end)
		m:SetScript("OnLeave", function() GameTooltip:Hide() end)
		m:SetScript("OnClick", function(self) if self.item and S.AtAH() then S.Search(self.item) end end)
		p.items[i] = m
	end
	p.empty = label(p, "GameFontHighlight", 120, 132, 528, 58, "CENTER")
	p.empty:SetText(L["Your cart is empty. Select an enchant and click Add to cart."])
	p.total = label(p, "GameFontNormal", 17, 347, 389, 24)
	p.prev = button(p, "<", 421, 347, 27, function() materialPage = materialPage - 1 B.Refresh() end)
	p.page = label(p, "GameFontHighlightSmall", 453, 349, 266, 20, "CENTER")
	p.next = button(p, ">", 725, 347, 27, function() materialPage = materialPage + 1 B.Refresh() end)
	p.status = label(p, "GameFontHighlight", 17, 372, 732, 32)
	p.back = button(p, L["Keep browsing"], 14, 408, 133, function() viewCart(false) end)
	p.clear = button(p, L["Clear cart"], 151, 408, 110, function() C.Clear(book) end)
	p.refresh = button(p, L["Refresh prices"], 265, 408, 135, function() C.Refresh(book) end)
	p.list = button(p, L["Shopping list"], 421, 408, 145, function() if book.list then S.Open(book.list) end end)
	p.checkout = button(p, L["Checkout"], 570, 408, 182, function() C.Checkout(book) end)
end

local function drawCart()
	local p = win.cartView
	local receipt = book.receipt
	local entries = receipt and receipt.cart or book.cart
	local view = { cart = entries }
	local items, total, incomplete, cost, tips = C.Totals(view)
	local count = C.Count(view)
	local editable = not receipt and B.Valid(book) and not book.ordering and not book.refreshing
	p.empty:SetShown(count == 0)
	p.heading:SetText((receipt and L["Ordered"] or L["Selected enchants"]) .. " (" .. count .. ")")
	for i, b in ipairs(p.lines) do
		local v = entries[i]
		b.entry = v
		if v then
			local texture = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
			local ok, id = pcall(texture, v.id)
			b.icon:SetTexture(ok and id or "Interface\\Icons\\Trade_Engraving")
			b.name:SetText((v.name:gsub("^Enchant ", ""):gsub("^Enchantement ", "")))
			b.price:SetText(not v.quote and "?" or (C.Supplied(v) and L["Seller"] or L["My mats"]))
			b.count:SetText(v.n)
			b.less:SetEnabled(editable)
			b.more:SetEnabled(editable and count < C.LIMIT)
			b.remove:SetEnabled(editable)
		end
		b:SetShown(v ~= nil)
	end
	local pages = math.max(1, math.ceil(#items / #p.items))
	materialPage = math.min(pages, math.max(1, materialPage))
	for i, m in ipairs(p.items) do
		local it = items[(materialPage - 1) * #p.items + i]
		m.item = it
		if it then
			local have = S.Have(it.id)
			m.icon:SetTexture(S.ItemIcon(it))
			m.name:SetText(S.ItemName(it) or ("#" .. it.id))
			m.total:SetText(it.count)
			m.bring:SetText(it.bring)
			m.bags:SetText(have)
			if have >= it.bring then m.bags:SetTextColor(0.25, 0.9, 0.35) else m.bags:SetTextColor(1, 0.82, 0) end
		end
		m:SetShown(it ~= nil)
	end
	p.prev:SetShown(pages > 1)
	p.next:SetShown(pages > 1)
	p.prev:SetEnabled(materialPage > 1)
	p.next:SetEnabled(materialPage < pages)
	p.page:SetText(pages > 1 and (materialPage .. " / " .. pages) or "")
	local stale = not receipt and C.Stale(book)
	local amount = cost and L["Material cost + %s"]:format(B.Money(total)) or B.Money(total)
	if not cost and total == 0 then amount = tips and L["Tips welcome"] or L["Free"] end
	p.total:SetText(count > 0 and (L["Total"] .. "   " .. (stale and "—" or amount)) or "")
	local status
	if receipt then status = L["Order received. Your shopping list is saved."]
	elseif not B.Valid(book) then status = L["Book expired. Ask for a new copy."]
	elseif book.demo then status = L["Preview only. Orders are disabled."]
	elseif book.ordering then status = L["Waiting for the seller to confirm your order..."]
	elseif book.saving then status = L["Saving cart..."]
	elseif book.refreshing then status = L["Checking price and materials..."]
	elseif book.cartError then status = book.cartError
	elseif count == 0 then status = ""
	elseif stale or not C.Ready(book) then status = L["Refresh the price before ordering."]
	else status = L["Checkout whispers the seller for one group invite."] end
	if incomplete then status = L["Some materials are unknown."] .. " " .. status end
	p.status:SetText(status)
	p.clear:SetEnabled(editable and count > 0)
	p.list:SetEnabled(book.list ~= nil and count > 0)
	p.refresh:SetEnabled(editable and not book.demo and not book.saving and (count > 0 or book.cartError ~= nil))
	p.checkout:SetEnabled(C.Ready(book))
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
	f:SetScript("OnMouseWheel", function(_, delta)
		local step = delta > 0 and -1 or 1
		if reviewing then materialPage = materialPage + step B.Refresh() else setPage(page + step) end
	end)
	if UISpecialFrames then table.insert(UISpecialFrames, "BFFShopperBookFrame") end
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 0, 0)
	icon(f, 28, 16, 13):SetTexture("Interface\\Icons\\INV_Misc_Book_11")
	f.title = label(f, "GameFontNormalLarge", 54, 16, 402, 20)
	f.prev = button(f, "<", 614, 14, 24, function() moveBook(-1) end)
	f.counter = label(f, "GameFontHighlightSmall", 639, 16, 58, 18, "CENTER")
	f.next = button(f, ">", 699, 14, 24, function() moveBook(1) end)

	f.cart = button(f, L["Cart"], 463, 14, 132, function() viewCart(not reviewing) end)
	local panel = CreateFrame("Frame", nil, f)
	panel:SetAllPoints()
	f.browse = panel
	-- Each slot with an offer gets one button, in the same order as the enchanter's own book.
	label(panel, "GameFontNormal", 18, 59, 120, 18):SetText(L["Equipment"])
	f.slots = {}
	for i = 1, #S.BookSlots + 2 do
		local b = row(panel, 14, 88 + (i - 1) * 28, 128, 26)
		b.name = label(b, "GameFontHighlightSmall", 6, 4, 90, 18)
		b.count = label(b, "GameFontNormalSmall", 97, 4, 25, 18, "RIGHT")
		b:SetScript("OnClick", function(self) slot = self.slot filter() end)
		f.slots[i] = b
	end
	f.search = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
	f.search:SetPoint("TOPLEFT", 162, -56)
	f.search:SetSize(250, 24)
	f.search:SetMaxLetters(60)
	f.search:SetAutoFocus(false)
	f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	f.search:SetScript("OnTextChanged", filter)
	f.placeholder = label(f.search, "GameFontDisableSmall", 6, 3, 238, 18)
	f.placeholder:SetText(L["Search by name or stat, e.g. 7 agi"])
	f.clear = button(panel, "X", 422, 55, 24, function() f.search:SetText("") end)
	f.empty = label(panel, "GameFontDisable", 159, 115, 284, 54, "CENTER")
	f.empty:SetText(L["No enchants match this search."])
	f.rows = {}
	for i = 1, ROWS do
		local b = row(panel, 154, 88 + (i - 1) * 36, 292, 34)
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
	f.back = button(panel, "<", 154, 425, 30, function() setPage(page - 1) end)
	f.page = label(panel, "GameFontHighlightSmall", 187, 427, 226, 20, "CENTER")
	f.more = button(panel, ">", 416, 425, 30, function() setPage(page + 1) end)

	f.recipe = label(panel, "GameFontNormal", 462, 51, 290, 40)
	f.status = label(panel, "GameFontHighlightSmall", 462, 90, 290, 28)
	f.quotes = {}
	for i = 1, 2 do
		local b = row(panel, 462, 121 + (i - 1) * 24, 290, 22)
		b.text = label(b, "GameFontHighlightSmall", 6, 2, 278, 18)
		b.which = i
		b:SetScript("OnClick", function(self) choice = self.which B.Refresh() end)
		f.quotes[i] = b
	end
	f.materials = label(panel, "GameFontNormalSmall", 464, 171, 224, 18)
	f.bags = label(panel, "GameFontNormalSmall", 681, 171, 69, 18, "RIGHT")
	f.bags:SetText(L["In bags"])
	f.items = {}
	for i = 1, 12 do
		local b = row(panel, 462, 191 + (i - 1) * 19, 290, 18)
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
	f.retry = button(panel, L["Refresh"], 462, 425, 78, function() selectRow(selected, true) end)
	f.list = button(panel, L["Add to cart"], 543, 425, 111, function()
		C.Add(book, selected, choice)
	end)
	f.order = button(panel, L["Order now"], 657, 425, 95, function()
		failed = not B.Order(book, selected, choice)
		B.Refresh()
	end)
	f.review = button(panel, L["View cart"], 657, 425, 95, function() viewCart(true) end)
	f.hint = label(panel, "GameFontHighlightSmall", 16, 460, 736, 21, "CENTER")
	buildCart(f)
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
			local inCart = C.Entry(book, r)
			b.effect:SetText((inCart and ("|cff70e6be" .. L["Cart"] .. " x" .. inCart.n .. "|r   ") or "") .. r.effect)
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
	local count = C.Count(book)
	win.list:SetEnabled(valid and d ~= nil and not stale and not selected.pending and not book.refreshing
		and not book.ordering and count < C.LIMIT)
	local quick = count == 0
	win.order:SetShown(quick)
	win.review:SetShown(not quick)
	if count >= C.LIMIT then win.hint:SetText(L["Cart full. Review your selection to remove an enchant."])
	elseif count > 0 then win.hint:SetText(L["%d in cart. Keep browsing or review your enchants and materials."]:format(count))
	elseif book.receipt then win.hint:SetText(L["Order received. Your shopping list is saved."])
	else win.hint:SetText(L["Add enchants to your cart to see all the materials together."]) end
	win.order:SetEnabled(quick and valid and not book.demo and d ~= nil and not stale and not sent and selected.fallback ~= nil)
end

function B.IsOpen() return win ~= nil and win:IsShown() end
function B.RefreshItems()
	if B.IsOpen() then B.Refresh() end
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
	win.cart:SetText(reviewing and L["Back to book"] or (L["Cart"] .. " (" .. C.Count(book) .. ")"))
	win.browse:SetShown(not reviewing)
	win.cartView:SetShown(reviewing)
	if reviewing then drawCart() return end
	drawSlots()
	drawRows()
	drawDetails()
end

function B.Show(b)
	if not C then
		if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(L["Restart WoW to finish updating Shopper's BFF."]) end
		return
	end
	win = win or build()
	book, slot, reviewing, materialPage = b, nil, false, 1
	if not b.all then B.Search(b) end
	C.Attach(b)
	if b.pendingCart then
		local data = b.pendingCart
		b.pendingCart, b.pendingRev = nil, nil
		C.Receive(data, b.sender)
	end
	win.title:SetText(L["Enchanting book"] .. "   |cffffffff" .. b.sender .. "|r")
	win.search:SetText("")
	win.search:ClearFocus()
	filter()
	win:Show()
	B.Refresh()
	if b.demo then selectRow(b.sample and b.byID[20034] or b.all[1]) end
end

-- A buyer returning from the auction house may have browsed several sellers since making this list.
-- Return to the right book even if it is no longer the newest one.
function B.OpenCart(list)
	if not C or not list or list.ordered then return false end
	local target = list.preview and book and book.list == list and book or C.BookForList(list)
	if not target then return false end
	if book ~= target then B.Show(target) else win:Show() end
	viewCart(true)
	return true
end
