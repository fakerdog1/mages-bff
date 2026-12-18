-- The Desk tab: the queue of customers you took on, and the requests heard in chat, each as one short row:
-- name, what they want as icons with a word or two, whether you can do it, and the buttons that matter.
local ADDON, ns = ...
local L = ns.L
local UI, D = ns.UI, ns.Desk
local Pr = ns.Pricing

local ROW_H, TOP_H, SEC_H, CHIPS = 36, 96, 22, 4
local TILE_H = 46
local page = { rows = {} }

local STAGE = {
	coming = { "On the way", 0.7, 0.7, 0.7 },
	waiting = { "Waiting", 1, 0.82, 0 },
	ready = { "Ready", 0.25, 0.9, 0.35 },
	working = { "In progress", 0.25, 0.9, 0.35 },
	payment = { "To pay", 1, 0.6, 0.1 },
	done = { "Done", 0.6, 0.6, 0.6 },
}
local function stageText(t)
	local s = STAGE[t.stage] or STAGE.coming
	local text = L[s[1]]
	if t.held then return L["On hold"], 0.6, 0.6, 0.6 end
	if t.otherGroup and t.stage ~= "done" and not ns.Group.UnitFor(t.key) then return L["In another group"], 1, 0.6, 0.1 end
	if t.stage == "waiting" and t.waitingFor == "answer" then text = L["Waiting: their answer"]
	elseif t.stage == "waiting" and t.waitingFor == "payment" then text = L["Waiting: payment"]
	elseif t.stage == "waiting" and t.waitingFor == "place" and t.far then
		return L["In the group, but in %s"]:format(ns.Where.Name(t.far.place, nil, t.far.name)), 1, 0.6, 0.1
	elseif t.stage == "payment" then text = L["To pay"] .. " " .. ns.Coins(D.Owes(t)) end
	if (t.paid or 0) > 0 and t.stage ~= "payment" then text = text .. "  " .. L["paid %s"]:format(ns.Coins(t.paid)) end
	return text, s[2], s[3], s[4]
end

UI.StageText = stageText
-- Where somebody who is only asking is, when it is not here: "in Ironforge". Nil otherwise.
function UI.AwayText(t)
	if not (t and t.stage == "lead" and t.away and ns.Where.On()) then return nil end
	if t.away.how == "dest" then return L["not in this city"] end
	return L["in %s"]:format(ns.Where.Name(t.away.place, nil, t.away.name))
end

local function smallButton(parent, text, width, tip)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 20)
	b:SetText(text)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(tip, 1, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

local function buildRow(i)
	local row = UI.Row(page.frame, ROW_H, i)
	row:SetPoint("RIGHT")
	-- drag a queued customer onto another to take their place in the order
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", function(self)
		local t = self.ticket
		if not t or t.stage == "lead" or t.stage == "done" then return end
		page.dragging = t
		self:SetAlpha(0.5)
		if SetCursor then SetCursor("Interface\\CURSOR\\UI-Cursor-Move") end
	end)
	row:SetScript("OnDragStop", function(self)
		self:SetAlpha(1)
		if ResetCursor then ResetCursor() end
		local t = page.dragging
		page.dragging = nil
		if not t then return end
		for _, other in ipairs(page.rows) do
			if other ~= self and other:IsShown() and other.ticket and other.ticket.stage ~= "lead" and other:IsMouseOver() then
				D.MoveTo(t, other.ticket)
				return
			end
		end
	end)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.name:SetPoint("TOPLEFT", 6, -4)
	row.name:SetWidth(150)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.sub = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.sub:SetPoint("BOTTOMLEFT", 6, 4)
	row.sub:SetWidth(150)
	row.sub:SetJustifyH("LEFT")
	row.sub:SetWordWrap(false)
	row.chips = {}
	for c = 1, CHIPS do
		local icon = row:CreateTexture(nil, "ARTWORK")
		icon:SetSize(20, 20)
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		text:SetJustifyH("LEFT")
		row.chips[c] = { icon = icon, text = text }
	end
	row.stage = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.stage:SetJustifyH("RIGHT")

	-- buttons, right to left
	row.x = smallButton(row, "X", 24, L["Remove from the list. Shift-click: never show this player again."])
	row.x:SetPoint("RIGHT", -4, 0)
	row.x:SetScript("OnClick", function()
		if IsShiftKeyDown and IsShiftKeyDown() then D.Ignore(row.ticket) else D.Dismiss(row.ticket) end
	end)
	row.b2 = smallButton(row, "", 66, "")
	row.b2:SetPoint("RIGHT", row.x, "LEFT", -3, 0)
	row.b1 = smallButton(row, "", 76, "")
	row.b1:SetPoint("RIGHT", row.b2, "LEFT", -3, 0)
	row.chat = smallButton(row, L["Chat"], 62, L["Open the conversation with this player in its own window."])
	row.chat:SetPoint("RIGHT", row.b1, "LEFT", -3, 0)
	row.chat:SetScript("OnClick", function() ns.ChatWindows.Open(row.ticket.name) end)
	row.down = smallButton(row, "v", 20, L["Later in the queue."])
	row.down:SetPoint("RIGHT", row.chat, "LEFT", -3, 0)
	row.down:SetScript("OnClick", function() D.Move(row.ticket, 1) end)
	row.up = smallButton(row, "^", 20, L["Earlier in the queue."])
	row.up:SetPoint("RIGHT", row.down, "LEFT", -2, 0)
	row.up:SetScript("OnClick", function() D.Move(row.ticket, -1) end)
	row.stage:SetPoint("RIGHT", row.up, "LEFT", -8, 0)
	page.rows[i] = row
	return row
end

local function paintRow(row, t, isLead)
	row.ticket = t
	row.up:SetShown(not isLead and t.stage ~= "done")
	row.down:SetShown(not isLead and t.stage ~= "done")
	local unread = ns.Chats.Unread(t.key)
	row.chat:SetText(unread > 0 and (L["Chat"] .. " |cff40e659" .. unread .. "|r") or L["Chat"])
	row.name:SetText(t.short .. (t.weak and " |cffffd100?|r" or ""))
	-- someone only asking: their actual message is shown under the name, so you can judge it without hovering
	local lift = 0
	if isLead and t.text and t.text ~= "" then
		lift = 7
		row.sub:SetWidth(math.max(150, (row:GetWidth() or 600) - 250))
		row.sub:SetText("|cff999999" .. (t.at or "") .. " " .. tostring(t.source or "") .. ":|r  |cffe0e0e0" .. t.text .. "|r") -- item links in it show as their coloured names; the row cuts what does not fit
	else
		row.sub:SetWidth(150)
		row.sub:SetText(isLead and ((t.at or "") .. "  " .. tostring(t.source or "")) or (t.source or ""))
	end
	-- chips: icon + a word or two, coloured by whether we can do it, with the reason when we cannot
	local x, lang = 164, ns.Lang()
	for c = 1, CHIPS do
		local chip, line = row.chips[c], t.lines[c]
		chip.icon:SetShown(line ~= nil)
		chip.text:SetShown(line ~= nil)
		if line then
			local m = ns.modules[line.module]
			local icon, label = "Interface\\Icons\\INV_Misc_QuestionMark", line.service
			if m and m.short then icon, label = m.short(line, lang) end
			local why = not line.done and ns.Radar.StateShort(line.state, line.unlock)
			if line.done then label = "|cff808080" .. label .. "|r |TInterface\\RaidFrame\\ReadyCheck-Ready:12|t"
			elseif why then label = label .. "  |cff999999" .. why .. "|r" end
			chip.icon:SetTexture(icon)
			if chip.icon.SetDesaturated then chip.icon:SetDesaturated(line.state ~= "ready" or line.done) end
			chip.icon:ClearAllPoints()
			chip.icon:SetPoint("LEFT", x, lift)
			chip.text:ClearAllPoints()
			chip.text:SetPoint("LEFT", x + 24, lift)
			chip.text:SetText(label)
			chip.text:SetTextColor(ns.Radar.StateColor(line.done and "ready" or line.state))
			x = x + 24 + (chip.text:GetStringWidth() or 70) + 16
		end
	end
	if #t.lines == 0 then
		row.chips[1].text:Show()
		row.chips[1].text:ClearAllPoints()
		row.chips[1].text:SetPoint("LEFT", 164, lift)
		row.chips[1].text:SetText(L["asked for an invite"])
		row.chips[1].text:SetTextColor(0.7, 0.7, 0.7)
	end

	if isLead then
		row.stage:SetText(UI.AwayText(t) or "")
		row.stage:SetTextColor(1, 0.6, 0.1)
		row.b1:SetText(t.looking and "..." or L["Invite"])
		row.b1.tip = L["Take this customer: invite them and tell them the price."]
		row.b1:SetScript("OnClick", function() D.InviteClick(t) end)
		row.b1:SetEnabled(#D.Open(t) > 0 or #t.lines == 0)
		row.b2:Hide()
	else
		local text, r, g, b = stageText(t)
		row.stage:SetText(text)
		row.stage:SetTextColor(r, g, b)
		if D.NotInGroup(t) then
			-- taken, but not in our group: in another group when we invited, or they left
			row.b1:SetText(L["Invite"])
			row.b1.tip = L["Not in your group: invite them again. Nothing is whispered."]
			row.b1:SetScript("OnClick", function() D.Reinvite(t) end)
			row.b1:SetEnabled(true)
		else
			row.b1:SetText(t.pinned and L["Is next"] or L["Serve next"])
			row.b1.tip = L["Put this customer at the front of the queue."]
			row.b1:SetScript("OnClick", function() D.ServeNext(t) end)
			row.b1:SetEnabled(t.stage ~= "done" and not t.pinned)
		end
		row.b2:Show()
		row.b2:SetText(t.held and L["Resume"] or L["Hold"])
		row.b2.tip = L["Park this customer without losing their order."]
		row.b2:SetScript("OnClick", function() D.Hold(t) end)
		row.b2:SetEnabled(t.stage ~= "done")
	end
	for _, b in ipairs({ row.b1, row.b2 }) do
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tip or "", 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
	end
	local quote = D.Quote(t, lang)
	row.tipTitle = t.short
	local card = ns.db.customers[t.key]
	if card and card.note and card.note ~= "" then row.tipTitle = t.short .. "  |cff40e659" .. card.note .. "|r" end
	row.tipText = (t.text or "") .. (quote ~= "" and ("\n\n" .. L["Price"] .. ": " .. quote) or "")
end

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f

	-- top strip: shop switch, what the one-key button will do, advert
	page.open = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.open:SetSize(120, 24)
	page.open:SetPoint("TOPLEFT", 0, -2)
	page.open:SetScript("OnClick", function() D.SetOpen(not ns.db.open) end)
	page.nextIcon = f:CreateTexture(nil, "ARTWORK")
	page.nextIcon:SetSize(24, 24)
	page.nextIcon:SetPoint("LEFT", page.open, "RIGHT", 14, 0)
	page.nextIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	page.next = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	page.next:SetPoint("LEFT", page.nextIcon, "RIGHT", 8, 0)
	page.next:SetJustifyH("LEFT")
	page.next:SetWordWrap(false)
	page.ad = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.ad:SetSize(130, 24)
	page.ad:SetPoint("TOPRIGHT", 0, -2)
	page.ad:SetText(L["Advertise"])
	page.ad:SetScript("OnClick", function() ns.Advert.Send() end)
	-- the market: requests per hour, what is asked most, other sellers
	page.market = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.market:SetSize(74, 24)
	page.market:SetPoint("RIGHT", page.ad, "LEFT", -4, 0)
	page.market:SetText(L["Market"])
	page.market:SetScript("OnClick", function() if ns.DemandPanel then ns.DemandPanel.Toggle() end end)
	-- station: a saved preset of what is on sale, the automation level and the advert
	if ns.Stations then
		page.station = UI.Dropdown(f, 170, L["Preset"], ns.Stations.Choices, ns.Stations.Current, ns.Stations.Apply)
		page.station:SetPoint("RIGHT", page.market, "LEFT", -4, 0)
	end
	page.ad:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText(L["Advertise"])
		GameTooltip:AddLine(ns.Advert.Text() or L["Nothing to advertise: no service is ready."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	page.ad:SetScript("OnLeave", function() GameTooltip:Hide() end)
	page.next:SetPoint("RIGHT", page.station or page.market, "LEFT", -10, 0)

	-- what I sell: one tile per service with its price and an on/off switch
	page.tiles = {}
	for _, m in ipairs(ns.ActiveModules()) do
		for _, s in ipairs(m.services or {}) do
			local tile = CreateFrame("Button", nil, f)
			tile:SetHeight(TILE_H)
			tile.bg = tile:CreateTexture(nil, "BACKGROUND")
			tile.bg:SetAllPoints()
			tile.icon = tile:CreateTexture(nil, "ARTWORK")
			tile.icon:SetSize(32, 32)
			tile.icon:SetPoint("LEFT", 7, 0)
			tile.icon:SetTexture(s.icon)
			tile.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			tile.title = tile:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			tile.title:SetPoint("TOPLEFT", tile.icon, "TOPRIGHT", 6, 1)
			tile.title:SetPoint("RIGHT", tile, "RIGHT", -4, 0) -- the name has the whole top line to itself
			tile.title:SetJustifyH("LEFT")
			tile.title:SetWordWrap(false)
			tile.title:SetText(s.title)
			tile.switch = CreateFrame("Button", nil, tile, "UIPanelButtonTemplate")
			tile.switch:SetSize(42, 18)
			tile.switch:SetPoint("BOTTOMRIGHT", -4, 4) -- under the name, never on top of it
			tile.switch:SetScript("OnClick", function()
				ns.db.sell[s.id] = (ns.db.sell[s.id] == false)
				ns.Signal("DESK_CHANGED")
			end)
			tile.switch:SetScript("OnEnter", function(self)
				local on = ns.db.sell[s.id] ~= false
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
				GameTooltip:SetText((on and L["Stop selling: %s"] or L["Start selling: %s"]):format(ns.Tr and ns.Tr(tostring(s.title)) or tostring(s.title)))
				GameTooltip:Show()
			end)
			tile.switch:SetScript("OnLeave", function() GameTooltip:Hide() end)
			tile.price = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			tile.price:SetPoint("BOTTOMLEFT", tile.icon, "BOTTOMRIGHT", 6, 1)
			tile.price:SetPoint("RIGHT", tile.switch, "LEFT", -4, 0)
			tile.price:SetJustifyH("LEFT")
			tile.price:SetWordWrap(false)
			tile:SetScript("OnClick", function() UI.ShowPage("settings") end)
			tile:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
				GameTooltip:SetText(s.title)
				GameTooltip:AddLine(L["Click to change the price. The switch turns this service on or off."], 1, 1, 1, true)
				GameTooltip:Show()
			end)
			tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
			tile.service = s
			page.tiles[#page.tiles + 1] = tile
		end
	end

	page.secQueue = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	page.secLeads = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	page.secWait = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	page.lineWait = f:CreateTexture(nil, "ARTWORK")
	page.lineWait:SetHeight(1)
	page.lineWait:SetColorTexture(1, 0.82, 0, 0.35)
	page.lineQueue = f:CreateTexture(nil, "ARTWORK")
	page.lineLeads = f:CreateTexture(nil, "ARTWORK")
	for _, line in ipairs({ page.lineQueue, page.lineLeads }) do
		line:SetHeight(1)
		line:SetColorTexture(1, 0.82, 0, 0.35)
	end
	page.empty = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	page.empty:SetJustifyH("LEFT")
	page.empty:SetJustifyV("TOP")
	if page.empty.SetSpacing then page.empty:SetSpacing(4) end
	page.clear = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.clear:SetSize(110, 20)
	page.clear:SetText(L["Clear requests"])
	page.clear:SetScript("OnClick", function() D.ClearLeads() end)
	return f
end

local function section(fs, line, text, y)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", 2, y)
	fs:SetText(text)
	line:ClearAllPoints()
	line:SetPoint("TOPLEFT", 0, y - 17)
	line:SetPoint("TOPRIGHT", 0, y - 17)
	return y - SEC_H
end

local function refresh()
	if page.station then page.station.Update() end
	local f = page.frame
	if not f then return end
	local h = f:GetHeight() or 0
	if h <= 0 then return end
	page.open:SetText(ns.db.open and L["Shop: open"] or L["Shop: closed"])
	local a = D.NextAction()
	page.nextIcon:SetTexture(a.icon or "Interface\\Icons\\INV_Misc_Book_11")
	if page.nextIcon.SetDesaturated then page.nextIcon:SetDesaturated(a.kind == "idle") end
	page.next:SetText((a.kind == "idle" and "" or (L["Next"] .. ": ")) .. (a.text or ""))
	local since = ns.Advert.SinceLast()
	page.ad:SetText(since and (L["Advertise"] .. "  " .. math.floor(since / 60) .. "m") or L["Advertise"])

	local n, w = #page.tiles, f:GetWidth() or 0
	for i, tile in ipairs(page.tiles) do
		local tw = (w - (n - 1) * 8) / math.max(1, n)
		local on = ns.db.sell[tile.service.id] ~= false
		tile:ClearAllPoints()
		tile:SetPoint("TOPLEFT", (i - 1) * (tw + 8), -34)
		tile:SetWidth(math.max(60, tw))
		tile.bg:SetColorTexture(1, 0.82, 0, on and 0.10 or 0.03)
		tile.switch:SetText(on and L["ON"] or L["OFF"])
		tile.price:SetText(on and Pr.phrase(ns.db.prices[tile.service.id], ns.Lang()) or ("|cff808080" .. L["not selling"] .. "|r"))
		tile.title:SetAlpha(on and 1 or 0.5)
		if tile.icon.SetDesaturated then tile.icon:SetDesaturated(not on) end
	end

	local queue, leads = D.Queue(), D.Leads()
	-- three groups: who you are serving, who is waiting (on the way, has not paid, parked), who is only asking
	local serving, waiting = {}, {}
	for _, t in ipairs(queue) do
		if not t.held and (t.stage == "ready" or t.stage == "working" or t.stage == "payment") then serving[#serving + 1] = t
		else waiting[#waiting + 1] = t end
	end
	local sections = (#waiting > 0 and 3 or 2)
	local fit = math.max(3, math.floor((h - TOP_H - sections * (SEC_H + 6) - 8) / ROW_H))
	local nServe = math.min(#serving, fit)
	local nWait = math.min(#waiting, math.max(0, fit - nServe))
	local nLeads = math.min(#leads, math.max(0, fit - nServe - nWait))
	local y, used = -TOP_H, 0
	local function place(t, isLead)
		used = used + 1
		local row = page.rows[used] or buildRow(used)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, y)
		row:SetPoint("RIGHT")
		row:Show()
		paintRow(row, t, isLead)
		y = y - ROW_H
	end
	y = section(page.secQueue, page.lineQueue, L["Serving now"] .. "  (" .. #serving .. ")", y)
	for i = 1, nServe do place(serving[i], false) end
	if #serving == 0 then y = y - 4 end
	page.secWait:SetShown(#waiting > 0)
	page.lineWait:SetShown(#waiting > 0)
	if #waiting > 0 then
		y = section(page.secWait, page.lineWait, L["Waiting their turn"] .. "  (" .. #waiting .. ")", y - 6)
		for i = 1, nWait do place(waiting[i], false) end
	end
	y = section(page.secLeads, page.lineLeads, L["Asking in chat"] .. "  (" .. #leads .. ")", y - 6)
	page.clear:ClearAllPoints()
	page.clear:SetPoint("TOPRIGHT", 0, y + SEC_H + 2)
	page.clear:SetShown(#leads > 0)
	for i = 1, nLeads do place(leads[i], true) end
	for i = used + 1, #page.rows do page.rows[i]:Hide() end

	page.empty:ClearAllPoints()
	page.empty:SetPoint("TOPLEFT", 6, y - 8)
	page.empty:SetPoint("RIGHT", -6, 0)
	if #leads == 0 and #queue == 0 then
		page.empty:SetText(#ns.ActiveModules() == 0 and (ns.enchantOnly and L["Open your Enchanting book once so BFF can read your recipes."]
			or L["No service module is active for this character."]) or table.concat({
			"|cffffd100" .. L["Nobody is asking right now. This is how it works:"] .. "|r",
			ns.enchantOnly and L["1.  A request like LF Crusader appears here."] or L["1.  Someone asks in chat (\"LF port to SW\") and shows up here with what they want."],
			L["2.  BFF invites them and whispers your price, once."],
			ns.enchantOnly and L["3.  Wait for their item in the trade window, then cast the enchant."] or L["3.  You press the button on the small bar (or your key) to cast, conjure or trade."],
			L["4.  What they pay is written on their card in the Customers tab."],
			"|cff999999" .. L["Change what you sell, your prices and the channels in Settings."] .. "|r" }, "\n"))
		page.empty:Show()
	else
		page.empty:Hide()
	end
	page.hidden = (#serving - nServe) + (#waiting - nWait) + (#leads - nLeads)
end

local function status()
	local day = ns.Customers.Day()
	local s = L["Today: %s from %d customers"]:format(ns.Coins(day.gold or 0), day.customers or 0)
	if (page.hidden or 0) > 0 then s = s .. "   " .. L["%d more rows: make the window taller"]:format(page.hidden) end
	return s
end

UI.AddPage({ minH = 380, id = "desk", order = 1, title = L["Desk"], build = build, refresh = refresh, status = status })
