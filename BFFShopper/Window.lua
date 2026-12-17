-- The list window: who sent it and what for, one row per item with how many are in your bags out of how many are
-- needed (a tick once there are enough), and under it the ways to the auction house. Several lists: arrows switch.
local ADDON, S = ...
local L = S.L
local W, ROW_H, MAX_ROWS = 350, 22, 12
local win, lastList, matPage, preview = nil, nil, 1, nil
local onView = 1 -- which list is on view (1 = newest)

local function button(parent, text, width, tipTitle, tipText)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 22)
	b:SetText(text)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(tipTitle)
		if tipText then GameTooltip:AddLine(tipText, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function say(text, r, g, b)
	if not win then return end
	win.msg:SetText(text or "")
	win.msg:SetTextColor(r or 1, g or 0.82, b or 0)
end

local function current()
	if preview then return preview, 1 end
	local lists = S.Lists()
	onView = math.max(1, math.min(onView, #lists))
	return lists[onView], #lists
end

local function build()
	local f = CreateFrame("Frame", "BFFShopperFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(W, 200)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0.06, 0.05, 0.04, 0.96)
	end
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relPoint, x, y = self:GetPoint(1)
		S.db().pos = { point = point, relPoint = relPoint, x = x, y = y }
	end)
	local pos = S.db().pos
	if type(pos) == "table" and pos.point then
		f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, tonumber(pos.x) or 0, tonumber(pos.y) or 0)
	else
		f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -180)
	end
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "BFFShopperFrame") end -- Escape closes it

	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 14, -12)
	f.title:SetText(L["Shopping list"])
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 0, 0)
	-- several lists: < 1/2 >
	f.next = button(f, ">", 22, L["Shopping list"])
	f.next:SetPoint("TOPRIGHT", -30, -8)
	f.page = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.page:SetPoint("RIGHT", f.next, "LEFT", -4, 0)
	f.prev = button(f, "<", 22, L["Shopping list"])
	f.prev:SetPoint("RIGHT", f.page, "LEFT", -4, 0)
	f.next:SetScript("OnClick", function() onView = onView + 1 S.Paint() end)
	f.prev:SetScript("OnClick", function() onView = onView - 1 S.Paint() end)

	f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.sub:SetPoint("TOPLEFT", 14, -32)
	f.sub:SetWidth(W - 28)
	f.sub:SetJustifyH("LEFT")
	f.matBack = button(f, "<", 26, L["Materials"])
	f.matNext = button(f, ">", 26, L["Materials"])
	f.matPage = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.matBack:SetScript("OnClick", function() matPage = matPage - 1 S.Paint() end)
	f.matNext:SetScript("OnClick", function() matPage = matPage + 1 S.Paint() end)

	f.rows = {}
	for i = 1, MAX_ROWS do
		local row = CreateFrame("Button", nil, f)
		row:SetSize(W - 24, ROW_H - 2)
		row:SetPoint("TOPLEFT", 12, -50 - (i - 1) * ROW_H)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bg:SetColorTexture(1, 1, 1, 0.05)
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(18, 18)
		row.icon:SetPoint("LEFT", 2, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.tick = row:CreateTexture(nil, "OVERLAY")
		row.tick:SetSize(16, 16)
		row.tick:SetPoint("RIGHT", -4, 0)
		row.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
		row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.count:SetPoint("RIGHT", row.tick, "LEFT", -4, 0)
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp") end
		row:SetScript("OnClick", function(self)
			if not self.it then return end
			if IsModifiedClick and IsModifiedClick("CHATLINK") then
				local link = S.ItemLink(self.it)
				local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
				if link and insert then pcall(insert, link) end
			elseif S.AtAH() then
				S.Search(self.it)
			end
		end)
		row:SetScript("OnEnter", function(self)
			if not self.it then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if not pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.it.id) then GameTooltip:SetText(self.name:GetText() or "") end
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(L["In your bags: %d of %d"]:format(self.have or 0, self.it.bring or self.it.count), 1, 1, 1)
			if self.it.bring and self.it.bring < self.it.count then
				GameTooltip:AddLine(L["Seller provides %d of %d."]:format(self.it.count - self.it.bring, self.it.count), 1, 0.82, 0)
			end
			GameTooltip:AddLine(S.AtAH() and L["Click an item to search for it."] or L["At the auction house, click an item to search for it."], 0.4, 0.8, 1, true)
			GameTooltip:AddLine(L["Shift-click: link it in chat."], 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row:Hide()
		f.rows[i] = row
	end

	f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.hint:SetJustifyH("LEFT")
	f.hint:SetWidth(W - 28)
	f.msg = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.msg:SetJustifyH("LEFT")
	f.msg:SetWidth(W - 28)

	f.auc = button(f, L["Auctionator list"], 112, L["Auctionator list"],
		L["Makes this list in Auctionator's Shopping tab, with how many of each you still need. At the auction house it searches right away."])
	f.auc:SetScript("OnClick", function() S.SendToAuctionator(current()) end)
	f.tsm = button(f, L["TSM search"], 96, L["TSM search"],
		L["Shows the search for TSM's Shopping tab: press Ctrl+C, then paste it into TSM's search box."])
	f.tsm:SetScript("OnClick", function()
		local text, why = S.TSMText((current()))
		if not text then
			say(why == "none" and L["Nothing left to buy."] or L["Waiting for the game to load the item names, one moment..."])
			return
		end
		f.copy:SetText(text)
		f.copy:Show()
		f.copy:SetFocus()
		f.copy:HighlightText()
		say(L["Ctrl+C to copy, then paste it into TSM's Shopping search."])
	end)
	f.remove = button(f, L["Remove"], 70, L["Remove"], L["Removes this list."])
	f.remove:SetScript("OnClick", function()
		local list = current()
		if list then S.Remove(list) end
		f.copy:Hide()
		say("")
		S.Paint()
	end)
	f.cart = button(f, L["View cart"], W - 24, L["View cart"], L["Review these enchants and check out with this seller."])
	f.cart:SetScript("OnClick", function()
		local list = current()
		if not (list and list.cart and S.Book and S.Book.OpenCart) then return end
		if S.Book.OpenCart(list) then f:Hide()
		else say(L["Whisper !ench to %s to reopen this cart."]:format(list.from)) S.Paint() end
	end)
	f.copy = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.copy:SetSize(W - 36, 20)
	f.copy:SetAutoFocus(false)
	f.copy:SetScript("OnEscapePressed", function(self) self:ClearFocus() self:Hide() end)
	f.copy:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
	f.copy:Hide()
	f:Hide()
	return f
end

-- Auctionator wants the item names in this game's language; the game may still be loading one. Then it is tried
-- again a moment later, a few times.
function S.SendToAuctionator(list, tries)
	if not list then return end
	local ok, n = S.ToAuctionator(list)
	if ok then
		say(L["Made \"%s\" in Auctionator: %d items."]:format(S.AuctionatorName(list), n), 0.25, 0.9, 0.35)
	elseif n == "none" then
		say(L["Nothing left to buy."])
	elseif n == "names" and (tries or 0) < 4 and C_Timer then
		say(L["Waiting for the game to load the item names, one moment..."])
		C_Timer.After(0.5, function() S.SendToAuctionator(list, (tries or 0) + 1) end)
	else
		say(L["Auctionator did not take the list."], 1, 0.4, 0.4)
	end
end

function S.Paint()
	if not win or not win:IsShown() then return end
	local list, total = current()
	if list ~= lastList then lastList, matPage = list, 1 end
	local pages = list and math.max(1, math.ceil(#list.items / MAX_ROWS)) or 1
	matPage = math.max(1, math.min(matPage, pages))
	win.prev:SetShown(total > 1)
	win.next:SetShown(total > 1)
	win.page:SetText(total > 1 and (onView .. "/" .. total) or "")
	if total > 1 then
		win.prev:SetEnabled(onView > 1)
		win.next:SetEnabled(onView < total)
	end
	local y, shown = -50, 0
	if not list then
		win.sub:SetText(L["No shopping list yet. When an enchanter or crafter sends you the materials to bring, they show here."])
		y = -76
	else
		local title = S.Title(list)
		if list.cart then
			win.sub:SetText("|cffffd100" .. (list.ordered and L["Ordered"] or L["Cart"]) .. "   •   " .. list.from
				.. "|r\n" .. (title or "") .. "\n|cffffd100" .. L["Materials"] .. "|r")
		else
			win.sub:SetText(title and L["From %s, for %s"]:format(list.from, title) or L["From %s"]:format(list.from))
		end
		if win.sub.GetStringHeight then
			local h = tonumber(win.sub:GetStringHeight()) or 12
			y = -36 - math.max(12, h)
		end
		for i = 1, MAX_ROWS do
			local it = list.items[(matPage - 1) * MAX_ROWS + i]
			if not it then break end
			shown = i
			local row = win.rows[i]
			local have, done = S.State(list, it)
			row.it, row.have = it, have
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 12, y - (i - 1) * ROW_H)
			row.icon:SetTexture(S.ItemIcon(it))
			if row.icon.SetDesaturated then row.icon:SetDesaturated(done) end
			local name = S.ItemLink(it) or S.ItemName(it) or ("item " .. it.id)
			row.name:SetText(done and ("|cff808080" .. (S.ItemName(it) or name) .. "|r") or name)
			local amount = ("%d / %d"):format(math.min(have, 9999), it.bring or it.count)
			if it.bring and it.bring < it.count then
				amount = (it.bring > 0 and amount .. " + " or "") .. (it.count - it.bring) .. " " .. L["Seller"]
			end
			row.count:SetText(amount)
			if done then row.count:SetTextColor(0.25, 0.9, 0.35) else row.count:SetTextColor(1, 0.82, 0) end
			row.tick:SetShown(done)
			row:Show()
		end
	end
	for i = shown + 1, MAX_ROWS do win.rows[i]:Hide() win.rows[i].it = nil end
	local bottom = y - shown * ROW_H - 4
	win.matBack:SetShown(pages > 1)
	win.matNext:SetShown(pages > 1)
	win.matPage:SetText(pages > 1 and (matPage .. " / " .. pages) or "")
	if pages > 1 then
		win.matBack:ClearAllPoints()
		win.matNext:ClearAllPoints()
		win.matPage:ClearAllPoints()
		win.matBack:SetPoint("TOPLEFT", 12, bottom)
		win.matNext:SetPoint("TOPRIGHT", -12, bottom)
		win.matPage:SetPoint("TOP", 0, bottom - 4)
		win.matBack:SetEnabled(matPage > 1)
		win.matNext:SetEnabled(matPage < pages)
		bottom = bottom - 26
	end
	local left = list and S.Left(list) or 0
	win.hint:ClearAllPoints()
	win.hint:SetPoint("TOPLEFT", 14, bottom)
	win.hint:SetText(not list and "" or (list.incomplete and L["Some materials are unknown."])
		or (left == 0 and ("|cff40e659" .. (list.cart and L["Nothing left to buy."] or L["Everything is in your bags."]) .. "|r"))
		or (S.AtAH() and L["Click an item to search for it."] or L["At the auction house, click an item to search for it."]))
	bottom = bottom - 16
	win.auc:SetShown(list ~= nil and not preview and S.HasAuctionator())
	win.tsm:SetShown(list ~= nil and not preview and S.HasTSM())
	win.remove:SetShown(list ~= nil and not preview)
	local x = 12
	for _, b in ipairs({ win.auc, win.tsm, win.remove }) do
		if b:IsShown() then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", x, bottom)
			x = x + (b:GetWidth() or 80) + 4
		end
	end
	if win.auc:IsShown() or win.tsm:IsShown() or win.remove:IsShown() then bottom = bottom - 26 end
	win.cart:SetShown(list and list.cart and not list.ordered or false)
	if win.cart:IsShown() then
		win.cart:ClearAllPoints()
		win.cart:SetPoint("TOPLEFT", 12, bottom)
		bottom = bottom - 26
	end
	win.copy:ClearAllPoints()
	win.copy:SetPoint("TOPLEFT", 20, bottom)
	if win.copy:IsShown() then bottom = bottom - 24 end
	win.msg:ClearAllPoints()
	win.msg:SetPoint("TOPLEFT", 14, bottom)
	if (win.msg:GetText() or "") ~= "" then bottom = bottom - 16 end
	win:SetHeight(-bottom + 10)
end

-- Show this list (or the newest one).
function S.Open(list)
	win = win or build()
	preview = list and list.preview and list or nil
	onView = 1
	if list then
		for i, l in ipairs(S.Lists()) do
			if l == list then onView = i end
		end
	end
	win.copy:Hide()
	say("")
	win:Show()
	S.Paint()
end
function S.Toggle()
	if win and win:IsShown() then win:Hide() else S.Open() end
end
function S.IsOpen() return win ~= nil and win:IsShown() end
