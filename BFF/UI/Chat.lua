-- Conversations with customers, in one of two ways (Settings > Look):
--   separate windows (the default): a small window per customer, side by side, so you see them all at once;
--   one window: a single larger window with a strip of names along the top to switch between people.
-- Each shows its customer's place in the queue ("2. Anna"). Windows are solid, so nothing shows through.
local ADDON, ns = ...
local L = ns.L
local Ch = ns.Chats
ns.AddStrings("frFR", {
	["is next"] = "à servir", ["done"] = "fait", ["to do"] = "à faire", ["Owes %s"] = "Doit %s", ["paid %s"] = "payé %s", ["Paid %s"] = "Payé %s",
	["Everything this customer is here for"] = "Tout ce pour quoi ce client est là",
	["Shows or hides the whole order as a list: what is done, what is next, what is still to do, and what they owe."] = "Affiche ou masque toute la commande en liste : ce qui est fait, la suite, ce qui reste à faire, et ce qu'il doit.", ["Nothing to do for them right now"] = "Rien à faire pour ce client pour l'instant",
	["Click to do the next thing for this customer: cast, open the trade, or put their order in it."] = "Cliquez pour l'étape suivante de ce client : lancer le sort, ouvrir l'échange ou y placer sa commande.",
	["Sent to this customer: whispered, or said in party chat when they are in your group. Edit the list in the Texts window (/bff texts)."] =
		"Envoyé à ce client : chuchoté, ou dit dans le groupe s'il est dans votre groupe. Modifiez la liste dans la fenêtre Textes (/bff texts).",
})
local Chat = {}
ns.ChatWindows = Chat

local W, H, MAX_TABS = 360, 440, 4
local CW, CH, MAX_WINS = 300, 340, 6 -- a separate window, and how many of them at most
local MAX_ROWS, ROW_H = 5, 19      -- the rows of an order in a window
local frame      -- the one window with tabs
local wins = {}  -- the separate windows, by slot
local placeWin
local talks = {} -- { key, name, short, win }
local applyLook
local function separate() return ns.db.ui.chatWindows ~= "tabs" end
-- Where a customer stands in the queue (1 = served next), or nil when they are not in it.
local function placeOf(t)
	if not t or t.stage == "lead" then return nil end
	for i, x in ipairs(ns.Desk.Queue()) do
		if x == t then return i end
	end
	return nil
end

-- "Open trade" sits right after the customer's name. It is a secure button, so it is anchored to the window
-- (the game refuses to anchor one to a text) and cannot be moved during a fight: then it waits for the next paint.
local function placeTrade(f)
	if not f.trade or (InCombatLockdown and InCombatLockdown()) then return end
	local w = f.title.GetStringWidth and f.title:GetStringWidth() or 0
	if not w or w <= 0 then w = 108 end
	f.trade:ClearAllPoints()
	f.trade:SetPoint("LEFT", f, "TOPLEFT", 12 + w + 12, (f.titleY or -34) - 8)
end

local function paint(f)
	-- plain text, newest at the bottom; the mouse wheel steps back through older lines
	local all, out = Ch.Lines(f.key), {}
	f.back = math.max(0, math.min(f.back or 0, #all - 1))
	local last = #all - f.back
	local today = date and date("%d/%m") or nil
	for i = math.max(1, last - 13), last do
		local l = all[i]
		if l.day and l.day ~= today and not l.dated then l = { text = l.text, mine = l.mine, where = l.where, at = l.day .. " " .. l.at } end
		local tag = l.where == "p" and (" |cff999999" .. L["(group)"] .. "|r") or ""
		if l.mine then out[#out + 1] = ("|cff999999%s|r |cff8fdca4%s%s:|r %s"):format(l.at, L["me"], tag, l.text)
		else out[#out + 1] = ("|cff999999%s|r |cffffd100%s%s:|r %s"):format(l.at, f.short, tag, l.text) end
	end
	f.text:SetText(#out > 0 and table.concat(out, "\n") or ("|cff999999" .. L["Nothing said yet. Whispers and group chat with this player appear here."] .. "|r"))
	-- the ribbon: what they want (icon and a word each) and where their order stands
	local t = ns.Desk.FindByUnitName(f.key)
	if t and t.stage == "done" then t = nil end
	local sub, want, lang = "", {}, ns.Lang()
	for _, line in ipairs(t and t.lines or {}) do
		local m = ns.modules[line.module]
		local icon, label = "Interface\\Icons\\INV_Misc_QuestionMark", line.service
		if m and m.short then icon, label = m.short(line, lang) end
		if line.done then label = "|cff808080" .. label .. "|r |TInterface\\RaidFrame\\ReadyCheck-Ready:12|t" end
		want[#want + 1] = "|T" .. tostring(icon) .. ":16:16:0:0:64:64:5:59:5:59|t " .. label
	end
	if t then
		local text, r, g, b = "", 0.7, 0.7, 0.7
		if t.stage == "lead" then text = ns.L["Asking, not invited yet"] else text, r, g, b = ns.UI.StageText(t) end
		f.want:SetText(#want > 0 and table.concat(want, "    ") or ns.L["asked for an invite"])
		-- a request the parser is not sure about carries a "?" until you take it
		f.stage:SetText(text .. ((t.weak and t.stage == "lead") and " |cffffd100?|r" or ""))
		f.stage:SetTextColor(r, g, b)
		f.ribbon:SetColorTexture(r, g, b, 0.16)
	else
		f.want:SetText("|cff999999" .. ns.L["No open order"] .. "|r")
		f.stage:SetText("")
		f.ribbon:SetColorTexture(1, 1, 1, 0.05)
	end
	local D, acts = ns.Desk, {}
	if t and t.stage == "lead" then
		acts = { { L["Invite"], function() D.Accept(t, true) end }, { L["Dismiss"], function() D.Dismiss(t) end } }
	elseif t then
		acts = { { t.pinned and L["Is next"] or L["Serve next"], function() D.ServeNext(t) end, not t.pinned },
			{ t.held and L["Resume"] or L["Hold"], function() D.Hold(t) end }, { L["Dismiss"], function() D.Dismiss(t) end } }
	elseif not ns.Group.UnitFor(f.key) then
		acts = { { L["Invite"], function() ns.Group.Invite(f.name) end } }
	end
	local E = ns.Enchanting
	if E and E.usable() and ns.Picker then
		acts[#acts + 1] = { L["+ Enchant"], function() ns.Picker.Open(f.name, f) end }
	end
	-- "Trade" next to their name: opens a trade with this player whatever the big button is offering, so a
	-- portal can be cast and the trade opened at the same moment. The game lets addons open a trade only through
	-- a secure button: it targets the player by name and trades (no such player nearby: nothing happens).
	if f.trade and not (InCombatLockdown and InCombatLockdown()) then
		local text = f.name and ("/cleartarget\n/targetexact " .. f.name .. "\n/trade") or nil
		if f.trade:GetAttribute("macrotext") ~= text then
			f.trade:SetAttribute("type", text and "macro" or nil)
			f.trade:SetAttribute("macrotext", text)
		end
	end
	-- in your group: "Remove" sits next to their name, away from the order buttons, so it is not hit by mistake
	if f.remove then
		f.remove:SetShown(ns.Group.UnitFor(f.key) ~= nil)
		f.remove:SetEnabled(ns.Group.CanInvite())
	end
	local bw = ((f.actW or 300) - 20) / math.max(4, #acts)
	for i, b in ipairs(f.acts) do
		local a = acts[i]
		b:SetShown(a ~= nil)
		b:SetSize(bw - 3, 20)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", 10 + (i - 1) * bw, f.actY or -80)
		if a then
			b:SetText(a[1])
			b.act = a[2]
			b:SetEnabled(a[3] ~= false)
		end
	end
	-- the next thing to do for this customer, as a button: the same click the one-key bar would make
	local a = t and D.ActionFor(t) or nil
	f.action = a
	f.next.text:SetText(a and a.text or ("|cff808080" .. L["Nothing to do for them right now"] .. "|r"))
	f.next.icon:SetTexture(a and a.icon or "Interface\\Icons\\INV_Misc_Book_11")
	if f.next.icon.SetDesaturated then f.next.icon:SetDesaturated(not a or a.kind == "idle") end
	if not (InCombatLockdown and InCombatLockdown()) then -- a cast button cannot be changed during a fight
		local kind = (a and a.kind == "spell" and a.spell) and "spell" or nil
		local spell, item, unit = kind and a.spell or nil, nil, nil
		if a and a.kind == "item" and a.itemUse then kind, item, unit = "item", a.itemUse, a.unit end
		local macro = a and a.macro or nil -- an enchant cast inside the open trade: "/cast <its name>"
		if macro then kind = "macro" end
		local b = f.next
		if b:GetAttribute("type") ~= kind or b:GetAttribute("spell") ~= spell or b:GetAttribute("item") ~= item or b:GetAttribute("unit") ~= unit
			or b:GetAttribute("macrotext") ~= macro then
			b:SetAttribute("macrotext", macro)
			b:SetAttribute("type", kind)
			b:SetAttribute("spell", spell)
			b:SetAttribute("item", item)
			b:SetAttribute("unit", unit)
		end
	end
	-- everything this customer is here for, always in view under the button: one row per thing, and a click on a
	-- row does that thing (this enchant, that portal), whatever the queue would have done first
	local lines = (t and t.lines) or {}
	local shown, combat = 0, InCombatLockdown and InCombatLockdown()
	local marked = false
	for _, line in ipairs((#lines > 1) and lines or {}) do
		if shown >= #f.rows then break end
		shown = shown + 1
		local row = f.rows[shown]
		local m = ns.modules[line.module]
		local icon, label = "Interface\Icons\INV_Misc_QuestionMark", line.service
		if m and m.short then icon, label = m.short(line, lang) end
		if (line.qty or 1) > 1 and not tostring(label):find(tostring(line.qty), 1, true) then label = line.qty .. " x " .. label end
		local act = D.ActionForLine(t, line)
		local state
		if line.done then state = "|TInterface\RaidFrame\ReadyCheck-Ready:12|t"
		elseif line.state and line.state ~= "ready" then state = "|cffff5555" .. ns.Reason(line.state, line.unlock, lang) .. "|r"
		elseif a and not marked and a.kind ~= "idle" and (a.service == nil or a.service == line.service) and (a.item == nil or a.item == line.item) then
			marked = true
			state = "|cff40e659" .. L["next"] .. "|r"
		else state = "|cffffd100" .. L["to do"] .. "|r" end
		row.action, row.line = act, line
		row.icon:SetTexture(icon)
		if row.icon.SetDesaturated then row.icon:SetDesaturated(line.done and true or false) end
		row.label:SetText((line.done and "|cff808080" or "") .. tostring(label) .. (line.done and "|r" or ""))
		row.state:SetText(state)
		row.tip = act and act.text or nil
		if not combat then
			local kind = (act and act.kind == "spell" and act.spell) and "spell" or nil
			local spell, item, unit = kind and act.spell or nil, nil, nil
			if act and act.kind == "item" and act.itemUse then kind, item, unit = "item", act.itemUse, act.unit end
			local macro = act and act.macro or nil
			if macro then kind = "macro" end
			if row:GetAttribute("type") ~= kind or row:GetAttribute("spell") ~= spell or row:GetAttribute("item") ~= item or row:GetAttribute("unit") ~= unit
				or row:GetAttribute("macrotext") ~= macro then
				row:SetAttribute("macrotext", macro)
				row:SetAttribute("type", kind)
				row:SetAttribute("spell", spell)
				row:SetAttribute("item", item)
				row:SetAttribute("unit", unit)
			end
		end
	end
	if not combat then -- a cast button cannot be shown or hidden during a fight
		for i, row in ipairs(f.rows) do row:SetShown(i <= shown) end
	end
	local owesText = ""
	if t then
		local need, paid = D.Required(t), t.paid or 0
		if need > 0 or paid > 0 then
			local owes = D.Owes(t)
			owesText = "|TInterface\MoneyFrame\UI-GoldIcon:12|t " .. (owes > 0
				and (L["Owes %s"]:format(ns.Coins(owes)) .. (paid > 0 and ("  |cff808080(" .. L["paid %s"]:format(ns.Coins(paid)) .. ")|r") or ""))
				or ("|cff808080" .. L["Paid %s"]:format(ns.Coins(paid)) .. "|r"))
		end
	end
	f.todo:SetText(owesText)
	f.todo:ClearAllPoints()
	f.todo:SetPoint("TOPLEFT", 14, f.rowsTop - shown * ROW_H - 2)
	f.todo:SetPoint("RIGHT", -12, 0)
	local extra = shown * ROW_H + (owesText ~= "" and 16 or 0) + ((shown > 0 or owesText ~= "") and 2 or 0)
	f.sub:ClearAllPoints()
	f.sub:SetPoint("TOPLEFT", 12, f.subTop - extra)
	f.sub:SetPoint("RIGHT", -12, 0)
	f.lines:ClearAllPoints()
	f.lines:SetPoint("TOPLEFT", 12, f.linesTop - extra)
	f.lines:SetPoint("BOTTOMRIGHT", -12, f.linesBottom)
	local card = ns.db.customers[f.key] or (t and ns.db.customers[t.key])
	if card and card.note and card.note ~= "" then sub = "|cff40e659" .. card.note .. "|r" end
	if card and (card.visits or 0) > 0 then
		sub = sub .. (sub ~= "" and "   " or "") .. L["%d visits, paid %s"]:format(card.visits, ns.Coins(card.paid or 0))
	end
	-- the send icons at the end of the typing line, rightmost first
	local sends = {}
	for _, m in ipairs(ns.ActiveModules()) do
		if m.chatSends then
			local ok, list = pcall(m.chatSends, f.name, t)
			for _, s in ipairs(ok and type(list) == "table" and list or {}) do
				if #sends < #(f.sends or {}) then sends[#sends + 1] = s end
			end
		end
	end
	for i, b in ipairs(f.sends or {}) do
		local s = sends[#sends - i + 1]
		b.send = s
		b:SetShown(s ~= nil)
		if s then
			b.icon:SetTexture(s.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			if b.icon.SetDesaturated then b.icon:SetDesaturated(s.off and true or false) end
			b:SetAlpha(s.off and 0.5 or 1)
			if b.more then b.more:SetShown(s.menu ~= nil and not s.off) end
		end
	end
	f.box:SetPoint("RIGHT", -14 - #sends * 22 - (#sends > 0 and 2 or 0), 0)
	-- quick replies, in the customer's language
	local quick = ns.Quick((t and t.lang) or ns.Lang())
	for i, b in ipairs(f.quick or {}) do
		local line = quick[i]
		b:SetShown(line ~= nil)
		if line then
			b.line = line
			b:SetText(line)
		end
	end
	local pos = placeOf(t)
	f.title:SetText((pos and ("|cffffd100" .. pos .. ".|r ") or "") .. f.short .. (pos == 1 and ("  |cff40e659" .. L["is next"] .. "|r") or ""))
	placeTrade(f)
	f.sub:SetText(sub)
	if f:IsShown() then Ch.Read(f.key) end
end

local function showTalk(i)
	local t = talks[i]
	if not t then frame:Hide() return end
	if frame.key ~= t.key then frame.back = 0 end
	frame.key, frame.name, frame.short = t.key, t.name, t.short
	for n, b in ipairs(frame.tabs) do
		local x = talks[n]
		b:SetShown(x ~= nil)
		if x then
			local unread = Ch.Unread(x.key)
			local pos = placeOf(ns.Desk.FindByUnitName(x.key))
			b:SetText((pos and (pos .. ". ") or "") .. x.short .. (unread > 0 and x.key ~= t.key and (" |cff40e659" .. unread .. "|r") or ""))
			b:SetEnabled(x.key ~= t.key)
		end
	end
	paint(frame)
end

-- compact = one of the separate windows (no strip of names, one row of quick replies); slot = which one.
local function build(name, compact, slot)
	local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	local w, up = compact and CW or W, compact and 24 or 0
	f.compact, f.slot = compact, slot
	f:SetSize(w, compact and CH or H)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0.06, 0.05, 0.04, 1) -- solid: nothing behind shows through
	end
	f:SetFrameStrata("HIGH") -- same layer as the main window, so whichever you click comes to the front
	if f.SetToplevel then f:SetToplevel(true) end
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)
	f:SetScript("OnDragStart", function(self) if ns.Look and ns.Look.Locked() then return end self:StartMoving() end)
	if ns.Look then ns.Look.Apply(f) end
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relPoint, x, y = self:GetPoint(1)
		local at = { point = point, relPoint = relPoint, x = x, y = y }
		if compact then
			Chat.RowMoved(self) -- the separate windows stand in one row: moving one moves the row
		else
			ns.db.ui.chat = at
		end
	end)
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 0, 0)
	-- smaller / larger, right on the window (the same size as Settings > Look > Chat window size)
	for i, d in ipairs({ { "+", 0.1 }, { "-", -0.1 } }) do
		local z = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		z:SetSize(20, 18)
		z:SetPoint("TOPRIGHT", -28 - (i - 1) * 21, -7)
		z:SetText(d[1])
		z:SetScript("OnClick", function()
			local v = (tonumber(ns.db.ui.chatScale) or 1) + d[2]
			ns.db.ui.chatScale = math.max(0.7, math.min(2, math.floor(v * 10 + 0.5) / 10))
			Chat.ApplyLook()
			Chat.Arrange()
		end)
		z:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(d[2] > 0 and L["Larger chat windows"] or L["Smaller chat windows"])
			GameTooltip:Show()
		end)
		z:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end

	f.tabs = {}
	for i = 1, compact and 0 or MAX_TABS do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(72, 20)
		b:SetPoint("TOPLEFT", 10 + (i - 1) * 74, -8)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(_, btn)
			if btn == "RightButton" then table.remove(talks, i) showTalk(1) else showTalk(i) end
		end)
		f.tabs[i] = b
	end
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.title:SetPoint("TOPLEFT", 12, -34 + up)
	f.ribbon = f:CreateTexture(nil, "ARTWORK")
	f.ribbon:SetPoint("TOPLEFT", 6, -52 + up)
	f.ribbon:SetPoint("TOPRIGHT", -6, -52 + up)
	f.ribbon:SetHeight(24)
	f.want = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.want:SetPoint("LEFT", f.ribbon, "LEFT", 6, 0)
	f.want:SetJustifyH("LEFT")
	f.want:SetWordWrap(false)
	f.stage = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.stage:SetPoint("RIGHT", f.ribbon, "RIGHT", -6, 0)
	f.want:SetPoint("RIGHT", f.stage, "LEFT", -8, 0)
	-- what you can do with this customer, right here: the same buttons as their Desk row
	-- out of the group with one click (the game allows removing only from a click); shown while they are in it
	f.trade = CreateFrame("Button", name and (name .. "Trade") or nil, f, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	f.trade:SetSize(88, 18)
	-- a secure button may be anchored only to a frame, never to a text: it is placed against the window and
	-- moved next to the name by placeTrade whenever the name changes
	f.titleY = -34 + up
	f.trade:SetPoint("LEFT", f, "TOPLEFT", 120, f.titleY - 8)
	f.trade:RegisterForClicks("AnyUp", "AnyDown")
	f.trade:SetText(L["Open trade"])
	f.trade:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(L["Open trade"])
		GameTooltip:AddLine(L["Opens a trade with this player, whatever else you are doing. They must be next to you. Your target changes to them."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	f.trade:HookScript("OnLeave", function() GameTooltip:Hide() end)
	f.remove = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.remove:SetSize(74, 18)
	f.remove:SetPoint("LEFT", f.trade, "RIGHT", 6, 0)
	f.remove:SetText("|cffff8080" .. L["Remove"] .. "|r")
	f.remove:SetScript("OnClick", function()
		if ns.Group.Remove(f.name) then
			if ns.Log then ns.Log("invite", L["Removed %s from the group"]:format(f.short or f.name)) end
		else
			ns.Print(L["You can't remove them: you are not the group leader."])
		end
	end)
	f.remove:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Remove from the group"])
		GameTooltip:Show()
	end)
	f.remove:SetScript("OnLeave", function() GameTooltip:Hide() end)
	f.remove:Hide()
	f.acts, f.actW, f.actY = {}, w, -80 + up
	for i = 1, 4 do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		local bw = (w - 20) / 4
		b:SetSize(bw - 3, 20)
		b:SetPoint("TOPLEFT", 10 + (i - 1) * bw, -80 + up)
		b:SetScript("OnClick", function(self) if self.act then self.act() end end)
		f.acts[i] = b
	end
	-- the next action for this customer: a cast, a trade, putting their order in the trade window
	local nb = CreateFrame("Button", name and (name .. "Next") or nil, f, "SecureActionButtonTemplate")
	f.next = nb
	nb:SetHeight(24)
	nb:SetPoint("TOPLEFT", 10, -103 + up)
	nb:SetPoint("RIGHT", -10, 0)
	nb:RegisterForClicks("AnyUp", "AnyDown")
	nb.bg = nb:CreateTexture(nil, "BACKGROUND")
	nb.bg:SetAllPoints()
	nb.bg:SetColorTexture(1, 0.82, 0, 0.12)
	nb:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
	nb.icon = nb:CreateTexture(nil, "ARTWORK")
	nb.icon:SetSize(20, 20)
	nb.icon:SetPoint("LEFT", 2, 0)
	nb.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	nb.text = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	nb.text:SetPoint("LEFT", nb.icon, "RIGHT", 6, 0)
	nb.text:SetPoint("RIGHT", -4, 0)
	nb.text:SetJustifyH("LEFT")
	nb.text:SetWordWrap(false)
	nb:SetScript("PostClick", function(self, _, down)
		-- a cast started by the button itself: its module looks at the result when the button is released
		if f.action and f.action.afterClick then
			if not down then pcall(f.action.afterClick, f.action) end
			return
		end
		local now = GetTime() -- a click arrives twice (down and up): act once
		if now - (self.last or 0) < 0.5 then return end
		self.last = now
		if f.action then ns.Desk.ClickAction(f.action) end
	end)
	nb:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(f.action and f.action.text or L["Nothing to do for them right now"])
		GameTooltip:AddLine(L["Click to do the next thing for this customer: cast, open the trade, or put their order in it."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	nb:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the rows of the order, each one a button that does its own thing
	f.rows, f.rowsTop = {}, -130 + up
	for i = 1, MAX_ROWS do
		local row = CreateFrame("Button", name and (name .. "Row" .. i) or nil, f, "SecureActionButtonTemplate")
		row:SetHeight(ROW_H - 1)
		row:SetPoint("TOPLEFT", 10, f.rowsTop - (i - 1) * ROW_H)
		row:SetPoint("RIGHT", -10, 0)
		row:RegisterForClicks("AnyUp", "AnyDown")
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bg:SetColorTexture(1, 1, 1, 0.05)
		row:SetHighlightTexture("Interface\Buttons\UI-Listbox-Highlight2")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(15, 15)
		row.icon:SetPoint("LEFT", 3, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.state = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.state:SetPoint("RIGHT", -4, 0)
		row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.label:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
		row.label:SetPoint("RIGHT", row.state, "LEFT", -6, 0)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)
		row:SetScript("PostClick", function(self, _, down)
			if self.action and self.action.afterClick then
				if not down then pcall(self.action.afterClick, self.action) end
				return
			end
			local now = GetTime()
			if now - (self.last or 0) < 0.5 then return end
			self.last = now
			if self.action then ns.Desk.ClickAction(self.action) end
		end)
		row:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tip or self.label:GetText() or "")
			GameTooltip:AddLine(self.action and L["Click to do this one now."] or L["Nothing to click here right now: it is done, or the customer is not ready for it."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function() GameTooltip:Hide() end)
		row:Hide()
		f.rows[i] = row
	end
	f.todo = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.todo:SetPoint("TOPLEFT", 14, -130 + up)
	f.todo:SetPoint("RIGHT", -12, 0)
	f.todo:SetJustifyH("LEFT")
	f.todo:SetJustifyV("TOP")
	f.todo:SetWordWrap(false)
	if f.todo.SetSpacing then f.todo:SetSpacing(3) end
	f.subTop, f.linesTop, f.linesBottom = -132 + up, -148 + up, compact and 58 or 80
	f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.sub:SetPoint("TOPLEFT", 12, -132 + up)
	f.sub:SetPoint("RIGHT", -12, 0)
	f.sub:SetJustifyH("LEFT")
	f.sub:SetWordWrap(false)

	f.box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.box:SetHeight(20)
	f.box:SetPoint("BOTTOMLEFT", 16, 10)
	f.box:SetPoint("RIGHT", -14, 0)
	f.box:SetAutoFocus(false)
	f.box:SetMaxLetters(255)
	f.box:SetScript("OnEnterPressed", function(self)
		Ch.Send(f.name, self:GetText())
		self:SetText("")
	end)
	f.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	-- things to send with one click, as small icons at the end of the typing line (a module names them with
	-- chatSends: the enchanter's book, the materials of their order). No icon, no room taken: the line is full width.
	f.sends = {}
	for i = 1, 3 do
		local b = CreateFrame("Button", name and (name .. "Send" .. i) or nil, f)
		b:SetSize(20, 20)
		b:SetPoint("BOTTOMRIGHT", -12 - (i - 1) * 22, 10)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		if b.SetHighlightTexture then b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD") end
		-- a small arrow in the corner when a right-click offers a choice (one enchant out of several)
		b.more = b:CreateTexture(nil, "OVERLAY")
		b.more:SetSize(10, 10)
		b.more:SetPoint("BOTTOMRIGHT", 2, -2)
		b.more:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
		b.more:Hide()
		if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
		b:SetScript("OnClick", function(self, button)
			local s = self.send
			if not s or s.off then return end
			if button == "RightButton" and s.menu then
				local ok, options = pcall(s.menu)
				if ok and type(options) == "table" and #options > 0 then
					GameTooltip:Hide()
					ns.UI.OpenMenu(self, options, true)
				end
				return
			end
			if s.run then pcall(s.run) end
		end)
		b:SetScript("OnEnter", function(self)
			local s = self.send
			if not s then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tostring(s.title or ""))
			if s.tip then GameTooltip:AddLine(s.tip, 1, 1, 1, true) end
			if s.menu and not s.off and s.menuTip then GameTooltip:AddLine(s.menuTip, 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:Hide()
		f.sends[i] = b
	end

	-- quick replies: the lines you type all day, one click each (party chat when they are in your group)
	f.quick = {}
	for i = 1, compact and 3 or (ns.QUICK_MAX or 6) do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		local qw = (w - 24) / 3
		b:SetSize(qw - 2, 20)
		b:SetPoint("BOTTOMLEFT", 12 + ((i - 1) % 3) * qw, 34 + ((compact or i > 3) and 0 or 22))
		local fs = b.GetFontString and b:GetFontString()
		if fs and fs.SetWordWrap then fs:SetWordWrap(false) end
		b:SetScript("OnClick", function(self)
			if self.line and f.name then Ch.Quick(f.name, self.line) end
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.line or "")
			GameTooltip:AddLine(L["Sent to this customer: whispered, or said in party chat when they are in your group. Edit the list in the Texts window (/bff texts)."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.quick[i] = b
	end

	f.lines = CreateFrame("Frame", nil, f)
	f.lines:SetPoint("TOPLEFT", 12, -148 + up)
	f.lines:SetPoint("BOTTOMRIGHT", -12, compact and 58 or 80)
	if f.lines.SetClipsChildren then f.lines:SetClipsChildren(true) end
	f.text = f.lines:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.text:SetPoint("BOTTOMLEFT")
	f.text:SetPoint("BOTTOMRIGHT")
	f.text:SetJustifyH("LEFT")
	f.text:SetJustifyV("BOTTOM")
	f.text:SetWordWrap(true)
	if f.text.SetSpacing then f.text:SetSpacing(3) end
	f.lines:EnableMouseWheel(true)
	f.lines:SetScript("OnMouseWheel", function(_, delta)
		f.back = math.max(0, (f.back or 0) + (delta > 0 and 3 or -3))
		paint(f)
	end)
	applyLook(f)
	f:Hide()
	return f
end


-- The open conversation with this player. The game writes one name several ways ("Anna", "Anna Stone",
-- "Anna-Market"), so a conversation is also found under its older spelling or by the first name, and is then
-- carried over to the current spelling: one player never gets a second window.
local function first(key) return (key or ""):match("^[^ %-]+") or key end
-- Size of the chat windows and of the text in them (Settings > Look), on top of the addon's general scale.
local FONTS = { small = "GameFontHighlightSmall", medium = "GameFontHighlight", large = "GameFontHighlightLarge" }
function applyLook(f)
	if not f then return end
	local base = ns.Look and tonumber(ns.Look.Get().scale) or 1
	local own = math.max(0.7, math.min(2, tonumber(ns.db.ui.chatScale) or 1))
	f:SetScale(math.max(0.5, math.min(2.5, base * own)))
	if f.text and f.text.SetFontObject then f.text:SetFontObject(FONTS[ns.db.ui.chatFont] or FONTS.medium) end
end
function Chat.ApplyLook()
	applyLook(frame)
	for _, w in pairs(wins) do applyLook(w) end
	for _, t in ipairs(talks) do
		if t.win and t.win:IsShown() then paint(t.win) end
	end
	if frame and frame:IsShown() and frame.key then paint(frame) end
end
local function talkOf(key)
	for i, t in ipairs(talks) do
		if t.key == key then return t, i end
	end
	for i, t in ipairs(talks) do
		if Ch.Key(t.key) == key or first(t.key) == first(key) then
			if frame and frame.key == t.key then frame.key = key end
			if t.win and t.win.key == t.key then t.win.key = key end
			t.key = key
			return t, i
		end
	end
	return nil
end
-- Where the separate windows stand: one column from a single saved corner (db.ui.chatCol), by default down the right
-- side of the screen (the game puts its own things on the left). The first customer is at the top; when the column
-- reaches the bottom of the screen the next column starts beside it, towards the middle. Dragging any window moves
-- them all, so the windows never end up scattered. Offsets are in the windows' own scale.
local GAP = 6
local function rowGeometry(f)
	local es = (f.GetEffectiveScale and f:GetEffectiveScale()) or 1
	if not es or es <= 0 then es = 1 end
	local ps = (UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
	local sw = ((UIParent.GetWidth and UIParent:GetWidth()) or 1024) * ps / es
	local sh = ((UIParent.GetHeight and UIParent:GetHeight()) or 768) * ps / es
	local at = ns.db.ui.chatCol
	local ax, ay = sw - CW - 20, -140
	if type(at) == "table" then ax, ay = tonumber(at.x) or ax, tonumber(at.y) or ay end
	ax = math.max(0, math.min(ax, sw - CW))
	ay = math.min(0, math.max(ay, -(sh - CH)))
	local perCol = math.max(1, math.floor((sh + ay + GAP) / (CH + GAP)))
	return ax, ay, perCol, sh, sw
end
-- column, row of a window: rows fill first
local function cellOf(f, perCol)
	local i = (f.slot or 1) - 1
	return math.floor(i / perCol), i % perCol
end
-- columns grow towards the side with more room
local function colX(ax, col, sw)
	local dir = (ax + CW / 2 >= sw / 2) and -1 or 1
	local x = ax + dir * col * (CW + GAP)
	if x < 0 or x > sw - CW then x = ax - dir * col * (CW + GAP) end
	return math.max(0, math.min(x, sw - CW)), dir
end
function placeWin(f)
	local ax, ay, perCol, _, sw = rowGeometry(f)
	local col, row = cellOf(f, perCol)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", (colX(ax, col, sw)), math.min(0, ay - row * (CH + GAP)))
end
function Chat.RowMoved(f)
	if not (f.GetLeft and f.GetTop and f:GetLeft() and f:GetTop()) then return end
	local ax, _, perCol, sh, sw = rowGeometry(f)
	local col, row = cellOf(f, perCol)
	local _, dir = colX(ax, col, sw)
	ns.db.ui.chatCol = { x = f:GetLeft() - dir * col * (CW + GAP), y = (f:GetTop() - sh) + row * (CH + GAP) }
	Chat.Arrange()
end
function Chat.Arrange()
	for _, w in pairs(wins) do
		if w:IsShown() then placeWin(w) end
	end
end
-- A separate window nobody is using: a hidden one, or a new one while there is room.
local function freeWin()
	for slot = 1, MAX_WINS do
		local w = wins[slot]
		if not w then
			w = build("BFFChatWin" .. slot, true, slot)
			wins[slot] = w
			return w
		end
		if not w:IsShown() then
			for i = #talks, 1, -1 do -- closed with its X: that conversation is no longer open
				if talks[i].win == w then table.remove(talks, i) end
			end
			return w
		end
	end
	return nil
end
local function showWin(t, raise)
	local f = t.win
	if not f or not f:IsShown() then
		f = freeWin()
		if not f then return false end
		t.win, f.back = f, 0
		placeWin(f)
	end
	f.key, f.name, f.short = t.key, t.name, t.short
	f:Show()
	if raise and f.Raise then f:Raise() end
	paint(f)
	return true
end
-- Every conversation on screen, redrawn (the order moved on, a line arrived).
local function paintAll()
	if frame and frame:IsShown() and frame.key then
		for i, t in ipairs(talks) do
			if t.key == frame.key then showTalk(i) break end
		end
	end
	for _, t in ipairs(talks) do
		if t.win and t.win:IsShown() and t.win.key == t.key then paint(t.win) end
	end
end
-- Switching between one window and separate windows starts clean.
function Chat.Reset()
	if frame then frame:Hide() end
	for _, w in pairs(wins) do w:Hide() end
	talks = {}
end
function Chat.Windows()
	local out = {}
	for _, t in ipairs(talks) do
		if t.win and t.win:IsShown() then out[#out + 1] = t.win end
	end
	return out
end

-- Opens the conversation with a player, beside the main window unless you moved it.
-- Working from chats: a customer's conversation is added as a tab on its own (when they are invited, when they
-- whisper). It never takes you away from the conversation you are reading.
local held = {} -- conversations that wanted to open during a fight
function Chat.Add(name)
	local key = Ch.Key(name)
	if not key then return end
	-- nothing pops up in the middle of a fight unless you asked for it (Settings > Look); it opens when the fight ends
	if InCombatLockdown and InCombatLockdown() and not ns.db.ui.chatCombat then
		held[key] = name
		return
	end
	if separate() then
		local have = talkOf(key)
		if have and have.win and have.win:IsShown() then paint(have.win) return end -- already open: just bring it up to date
		local _, at = talkOf(key)
		if at then table.remove(talks, at) end
		local t = { key = key, name = Ch.names[key] or name, short = ns.FirstName(name) }
		if showWin(t, false) then talks[#talks + 1] = t end -- all windows in use: their unread count shows on the Desk
		return
	end
	if not (frame and frame:IsShown() and #talks > 0) then return Chat.Open(name) end
	if talkOf(key) then return end
	if #talks >= MAX_TABS then return end -- full: their unread count shows on the Desk instead
	talks[#talks + 1] = { key = key, name = Ch.names[key] or name, short = ns.FirstName(name) }
	for i, t in ipairs(talks) do
		if t.key == frame.key then showTalk(i) return end
	end
	showTalk(1)
end
function Chat.Style() return ns.db.ui.style == "chat" end
-- A customer who was in the group and has left is done with: their tab closes (the conversation itself is kept
-- for the session and opens again from their card). Not while you are typing to them. Off in Settings if unwanted.
local function closeGone()
	if ns.db.ui.chatKeep then return end
	local current, removed = frame and frame.key, false
	for i = #talks, 1, -1 do
		local t = talks[i]
		local here = ns.Group.UnitFor(t.key) ~= nil
		if here then
			t.wasIn = true
		elseif t.wasIn then
			local f = t.win or (t.key == current and frame) or nil
			local typing = f and f.box and f.box.HasFocus and f.box:HasFocus() and (f.box:GetText() or "") ~= ""
			if not typing then
				table.remove(talks, i)
				if t.win then t.win.key = nil t.win:Hide() end
				removed = true
			end
		end
	end
	if not removed or not frame or separate() then return end
	if #talks == 0 then frame:Hide() return end
	for i, t in ipairs(talks) do
		if t.key == current then showTalk(i) return end
	end
	showTalk(1)
end
Chat.CloseGone = closeGone
ns.Listen("READY", function()
	ns.On("PLAYER_REGEN_ENABLED", function()
		local list = held
		held = {}
		for _, name in pairs(list) do Chat.Add(name) end
	end)
end)
ns.Listen("READY", function()
	ns.On("GROUP_ROSTER_UPDATE", function()
		if C_Timer and C_Timer.After then C_Timer.After(0.5, closeGone) else closeGone() end
	end)
end)
ns.Listen("READY", function()
	ns.Listen("CUSTOMER_ACCEPTED", function(t)
		if Chat.Style() and t and t.name then Chat.Add(t.name) end
	end)
	ns.Listen("CHAT_LINE", function(key)
		if not (Chat.Style() and key and key ~= "") then return end
		local t = ns.queue and ns.queue:find(key)
		-- t.quiet: we only said "can't do"; the window waits for their answer (CUSTOMER_REPLIED)
		if t and t.stage ~= "done" and (t.stage ~= "lead" or t.direct) and not t.quiet then Chat.Add(t.name) end
	end)
	ns.Listen("CUSTOMER_REPLIED", function(t)
		if Chat.Style() and t and t.name and t.stage ~= "done" then Chat.Add(t.name) end
	end)
end)

function Chat.Open(name)
	local key = Ch.Key(name)
	if not key then return end
	if separate() then
		local t = talkOf(key)
		if not t then
			t = { key = key, name = Ch.names[key] or name, short = ns.FirstName(name) }
			talks[#talks + 1] = t
		end
		if not showWin(t, true) then
			-- every window is in use: this one was asked for by hand, so it takes the oldest conversation's window
			local old = table.remove(talks, 1)
			old.win:Hide()
			showWin(t, true)
		end
		return
	end
	if not frame then frame = build("BFFChat", false) end
	local _, had = talkOf(key)
	if had then table.remove(talks, had) end
	table.insert(talks, 1, { key = key, name = Ch.names[key] or name, short = ns.FirstName(name) })
	while #talks > MAX_TABS do table.remove(talks) end
	frame:ClearAllPoints()
	local s = ns.db.ui.chat
	if s and s.point then frame:SetPoint(s.point, UIParent, s.relPoint or s.point, s.x or 0, s.y or 0)
	elseif BFFMainFrame and BFFMainFrame:IsShown() then frame:SetPoint("TOPLEFT", BFFMainFrame, "TOPRIGHT", 4, 0)
	else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
	frame:Show()
	if frame.Raise then frame:Raise() end
	showTalk(1)
end

ns.Listen("READY", function()
	ns.Listen("DESK_CHANGED", paintAll) -- the order moved on: keep the ribbons and the places in the queue current
	ns.Listen("CHAT_LINE", function(key)
		-- a first line can rename a conversation ("anna" becomes "anna stone"): follow it
		local shown = false
		for _, t in ipairs(talks) do
			local k = Ch.Key(t.key)
			if k ~= t.key then
				if frame and frame.key == t.key then frame.key = k end
				if t.win and t.win.key == t.key then t.win.key = k end
				t.key = k
			end
			t.name = Ch.names[t.key] or t.name
			if t.key == key and ((t.win and t.win:IsShown()) or (frame and frame:IsShown() and frame.key == key)) then shown = true end
		end
		paintAll()
		if not shown then ns.Signal("DESK_CHANGED") end
	end)
end)
