-- The Earnings tab: what came in today, this week and in total (and what is left after costs), the session goal,
-- and four lists to choose from: every payment, every order, a breakdown (by service, by city or item, by hour)
-- and the last 30 days.
local ADDON, ns = ...
local L = ns.L
local UI, C = ns.UI, ns.Customers

ns.AddStrings("frFR", {
	["Payments"] = "Paiements", ["Orders"] = "Commandes", ["Breakdown"] = "Répartition", ["Days"] = "Jours", ["Show"] = "Afficher",
	["Order"] = "Commande", ["Outcome"] = "Issue", ["Due"] = "Dû", ["All outcomes"] = "Toutes les issues",
	["served"] = "servi", ["paid"] = "payé", ["unpaid"] = "impayé", ["dismissed"] = "renvoyé",
	["By service"] = "Par service", ["By city or item"] = "Par ville ou objet", ["By hour of the day"] = "Par heure de la journée",
	["What"] = "Quoi", ["Money"] = "Argent", ["Share"] = "Part", ["Day"] = "Jour", ["Customers"] = "Clients",
	["net %s"] = "net %s", ["cost: %s"] = "coût : %s", ["other"] = "autre", ["tips and trades without an order"] = "pourboires et échanges sans commande",
	["Session goal: %s of %s (%d%%)"] = "Objectif de la session : %s sur %s (%d%%)",
	["No session goal. Type an amount on the right."] = "Pas d'objectif de session. Tapez un montant à droite.",
	["Session goal"] = "Objectif de la session",
	["How much you want to earn this session. Empty = no goal."] = "Ce que vous voulez gagner cette session. Vide = pas d'objectif.",
	["No order finished yet. Every order is listed here: served, paid, unpaid or dismissed."] = "Aucune commande terminée. Chaque commande est listée ici : servie, payée, impayée ou renvoyée.",
	["Nothing to break down yet."] = "Rien à répartir pour l'instant.", ["No day recorded yet."] = "Aucun jour enregistré.",
	["Click: open the conversation. Right-click: open their card."] = "Clic : ouvrir la conversation. Clic droit : ouvrir sa fiche.",
	["The last %d orders are kept."] = "Les %d dernières commandes sont gardées.",
	["Over the payments kept (the last 500). A tip is shared between the services of its trade."] = "Sur les paiements gardés (les 500 derniers). Un pourboire est réparti entre les services de son échange.",
	["The last 30 days. Costs (runes, materials you supplied) are taken off for the net."] = "Les 30 derniers jours. Les coûts (runes, composants fournis) sont déduits pour le net.",
	["%d more not shown: make the window taller"] = "%d de plus non affichés : agrandissez la fenêtre",
	["tip %s"] = "pourboire %s",
})

local ROW_H, TOP = 22, 108
local page = { rows = {}, stats = {}, heads = {}, view = "analysis", outcome = "all", kind = "service" } -- the business analysis opens first
local OUTCOME_COLOR = { served = "40e659", paid = "ffd100", unpaid = "ff4c4c", dismissed = "999999" }

local function serviceTitle(id)
	for _, m in pairs(ns.modules) do
		for _, s in ipairs(m.services or {}) do
			if s.id == id then return s.title, m.id end
		end
	end
	return id == "?" and L["tips and trades without an order"] or tostring(id)
end
local function clock(e, today)
	local hm = (date and e.at and e.at > 0) and date("%H:%M", e.at) or ""
	local day = e.day or ((date and e.at and e.at > 0) and date("%Y-%m-%d", e.at)) or ""
	return (day == today and L["Today"] or day) .. "  " .. hm
end
local function openCard(key)
	if not key then return end
	if ns.CustomersPage then ns.CustomersPage.selected = key end
	UI.ShowPage("customers")
end

-- Each list: its columns { title, x, width } as parts of the width, its entries, how a row is filled, a click.
local VIEWS = {}
VIEWS.payments = {
	title = "Payments",
	cols = { { "When", 0, 0.20 }, { "Customer", 0.20, 0.22 }, { "For", 0.42, 0.28 }, { "Paid", 0.70, 0.15 }, { "Tip in that", 0.85, 0.15 } },
	empty = "No payment recorded yet. Every trade that brings in money is listed here.",
	status = function() return L["The last 500 payments are kept."] end,
	list = function() return ns.db.ledger end,
	fill = function(r, e, today)
		r.key = e.key
		r.tipTitle = e.name
		r.tipText = L["Click: open the conversation. Right-click twice: remove this payment (a refund, or not a sale)."]
		return clock(e, today), e.name or "", C.PartsText(e) or e.what or "", ns.Coins(e.copper or 0), (e.tip or 0) > 0 and ns.Coins(e.tip) or ""
	end,
	click = function(r, button)
		if button == "RightButton" then
			-- right-click twice within 4 seconds removes the payment
			if page.armed == r.index and GetTime() - (page.armedAt or 0) < 4 then
				page.armed = nil
				C.RemovePayment(r.index)
				UI.Refresh()
			else
				page.armed, page.armedAt = r.index, GetTime()
				ns.Print(L["Right-click the payment again to remove it from your earnings."])
			end
		elseif r.key then
			ns.ChatWindows.Open(r.key)
		end
	end,
}
VIEWS.orders = {
	title = "Orders",
	cols = { { "When", 0, 0.18 }, { "Customer", 0.18, 0.18 }, { "Order", 0.36, 0.32 }, { "Paid", 0.68, 0.18 }, { "Outcome", 0.86, 0.14 } },
	empty = "No order finished yet. Every order is listed here: served, paid, unpaid or dismissed.",
	status = function() return L["The last %d orders are kept."]:format(C.ORDERS_MAX) end,
	sub = { { "all", "All outcomes" }, { "served", "served" }, { "paid", "paid" }, { "unpaid", "unpaid" }, { "dismissed", "dismissed" } },
	subGet = function() return page.outcome end,
	subSet = function(v) page.outcome = v end,
	list = function()
		local all = C.Orders()
		if page.outcome == "all" then return all end
		local out = {}
		for _, e in ipairs(all) do
			if e.outcome == page.outcome then out[#out + 1] = e end
		end
		return out
	end,
	fill = function(r, e, today)
		r.key = e.key
		r.tipTitle = (e.name or "") .. ": " .. tostring(e.lines or e.what or "")
		r.tipText = L["Click: open the conversation. Right-click: open their card."]
		local money = ns.Coins(e.paid or 0)
		if (e.due or 0) > (e.paid or 0) then money = "|cffff4c4c" .. money .. " / " .. ns.Coins(e.due) .. "|r"
		elseif (e.tip or 0) > 0 and (e.due or 0) > 0 then money = money .. "  |cff999999" .. L["tip %s"]:format(ns.Coins(e.tip)) .. "|r" end
		return clock(e, today), e.name or "", e.what or e.lines or "", money,
			"|cff" .. (OUTCOME_COLOR[e.outcome] or "ffffff") .. L[e.outcome or "?"] .. "|r"
	end,
	click = function(r, button)
		if not r.key then return end
		if button == "RightButton" then openCard(r.key) else ns.ChatWindows.Open(r.key) end
	end,
}
VIEWS.breakdown = {
	title = "Breakdown",
	cols = { { "What", 0, 0.32 }, { "Payments", 0.32, 0.12 }, { "Money", 0.44, 0.18 }, { "Share", 0.62, 0.38 } },
	bar = 4,
	empty = "Nothing to break down yet.",
	status = function() return L["Over the payments kept (the last 500). A tip is shared between the services of its trade."] end,
	sub = { { "service", "By service" }, { "item", "By city or item" }, { "hour", "By hour of the day" } },
	subGet = function() return page.kind end,
	subSet = function(v) page.kind = v end,
	list = function()
		local out, top = C.Breakdown(page.kind), 1
		for _, e in ipairs(out) do top = math.max(top, e.copper) end
		for _, e in ipairs(out) do e.frac = e.copper / top end
		if page.kind == "service" then
			-- what it cost, by kind (runes, materials), so the list adds up to the net income
			local costs = {}
			for _, d in pairs(ns.db.costs or {}) do
				for what, copper in pairs(d.what or {}) do costs[what] = (costs[what] or 0) + copper end
			end
			local names = {}
			for what in pairs(costs) do names[#names + 1] = what end
			table.sort(names)
			for _, what in ipairs(names) do out[#out + 1] = { cost = what, copper = costs[what], frac = math.min(1, costs[what] / top) } end
		end
		return out
	end,
	fill = function(r, e)
		r.key, r.tipTitle, r.tipText = nil, nil, nil
		if e.cost then return "|cffff6b63" .. L["cost: %s"]:format(L[e.cost]) .. "|r", "", "|cffff6b63-" .. ns.Coins(e.copper) .. "|r", "", nil, e.frac, true end
		local label
		if page.kind == "hour" then label = ("%02d:00"):format(tonumber(e.id) or 0)
		elseif page.kind == "item" then
			local service, item = tostring(e.id):match("^(.-): (.+)$")
			if service then
				local title, mod = serviceTitle(service)
				label = tostring(title) .. ": " .. C.LineLabel({ service = service, item = tonumber(item) or item, module = mod, qty = 1 }, ns.Lang())
			else label = serviceTitle(e.id) end
		else label = serviceTitle(e.id) end
		return label, tostring(e.n or ""), ns.Coins(e.copper), "", nil, e.frac
	end,
}
VIEWS.days = {
	title = "Days",
	cols = { { "Day", 0, 0.15 }, { "Customers", 0.15, 0.11 }, { "Orders", 0.26, 0.30 }, { "Money", 0.56, 0.24 }, { "Share", 0.80, 0.20 } },
	bar = 5,
	empty = "No day recorded yet.",
	status = function() return L["The last 30 days. Costs (runes, materials you supplied) are taken off for the net."] end,
	list = function()
		local out, top = {}, 1
		local oldest = (date and time) and date("%Y-%m-%d", time() - 29 * 86400) or ""
		for day, d in pairs(ns.db.days) do
			if day >= oldest and ((d.gold or 0) > 0 or (d.customers or 0) > 0) then
				out[#out + 1] = { day = day, d = d, cost = C.Costs(day, day) }
				top = math.max(top, d.gold or 0)
			end
		end
		table.sort(out, function(a, b) return a.day > b.day end)
		for _, e in ipairs(out) do e.frac = (e.d.gold or 0) / top end
		return out
	end,
	fill = function(r, e, today)
		r.key, r.tipTitle, r.tipText = nil, nil, nil
		local d, parts, ids = e.d, {}, {}
		for id in pairs(d.services or {}) do ids[#ids + 1] = id end
		table.sort(ids)
		for _, id in ipairs(ids) do parts[#parts + 1] = tostring(serviceTitle(id)) .. " " .. d.services[id] end
		local money = ns.Coins(d.gold or 0)
		if e.cost > 0 then money = money .. "  |cff999999" .. L["net %s"]:format(ns.Coins(math.max(0, (d.gold or 0) - e.cost))) .. "|r" end
		return e.day == today and L["Today"] or e.day, tostring(d.customers or 0), table.concat(parts, ", "), money, "", e.frac
	end,
}
-- Customers passed between sellers who use the addon (Core/Net.lua). A favour, not a debt: the line under the
-- list says a tip is a way to say thanks, and that is all that is ever said about it.
VIEWS.referrals = {
	title = "Referrals",
	cols = { { "When", 0, 0.20 }, { "Seller", 0.20, 0.22 }, { "Customer", 0.42, 0.22 }, { "For", 0.64, 0.36 } },
	empty = "No referral yet. When someone whispers you for a thing you cannot do and another seller with the addon nearby can, the request is passed to their addon, and theirs to yours.",
	status = function() return L["Referrals are a favour between sellers, nobody owes anything. A seller sent you a good customer? A small tip by mail is a nice way to say thanks."] end,
	list = function() return ns.Net and ns.Net.Referrals() or {} end,
	fill = function(r, e, today)
		r.key = ns.KeyOf(e.customer or "")
		r.tipTitle = e.customer
		r.tipText = L["Click: open the conversation."]
		local who = ns.ShortName(e.seller or "") or ""
		return clock(e, today), (e.dir == "in" and L["from %s"] or L["to %s"]):format(who), ns.ShortName(e.customer or "") or "", e.what or ""
	end,
	click = function(r) if r.key then ns.ChatWindows.Open(r.key) end end,
}
-- The analysis draws itself (UI/Analysis.lua): figures, graphs and tables in a page that scrolls.
VIEWS.analysis = {
	title = "Business analysis",
	custom = true,
	cols = {},
	status = function() return L["Income, costs and profit over the period chosen. Scroll for the rest."] end,
	sub = ns.Analysis.SPANS,
	subGet = function() return ns.Analysis.span end,
	subSet = function(v) ns.Analysis.span = v end,
	list = function() return {} end,
}
local ORDER = { "analysis", "payments", "orders", "breakdown", "days", "referrals" }

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f
	for i, label in ipairs({ "today", "last 7 days", "all recorded", "this session, per hour" }) do
		local box = CreateFrame("Frame", nil, f)
		box:SetHeight(50)
		box.bg = box:CreateTexture(nil, "BACKGROUND")
		box.bg:SetAllPoints()
		box.bg:SetColorTexture(1, 0.82, 0, 0.07)
		box.value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		box.value:SetPoint("TOPLEFT", 8, -7)
		box.sub = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		box.sub:SetPoint("BOTTOMLEFT", 8, 7)
		box.label = L[label]
		page.stats[i] = box
	end

	-- which list, its filter, and the session goal
	local choices = {}
	for i, id in ipairs(ORDER) do choices[i] = { id, L[VIEWS[id].title] } end
	page.pick = UI.Dropdown(f, 170, L["Show"], choices, function() return page.view end, function(v)
		page.view, page.armed = v, nil
		UI.Refresh()
	end)
	page.pick:SetPoint("TOPLEFT", 0, -56)
	page.subs = {}
	for _, id in ipairs(ORDER) do
		local v = VIEWS[id]
		if v.sub then
			local sc = {}
			for i, o in ipairs(v.sub) do sc[i] = { o[1], L[o[2]] } end
			local dd = UI.Dropdown(f, 190, nil, sc, v.subGet, function(x) v.subSet(x) UI.Refresh() end)
			dd:SetPoint("TOPLEFT", 176, -56)
			page.subs[id] = dd
		end
	end
	page.goalBox = UI.MoneyBox(f, function(copper)
		C.SetGoal((copper and copper > 0) and copper or nil)
		UI.Refresh()
	end)
	page.goalBox:SetPoint("TOPRIGHT", -2, -57)
	page.goalBox:Tip(L["Session goal"], L["How much you want to earn this session. Empty = no goal."])
	page.goal = CreateFrame("Frame", nil, f)
	page.goal:SetHeight(18)
	page.goal:SetPoint("TOPLEFT", 372, -58)
	page.goal:SetPoint("RIGHT", page.goalBox, "LEFT", -10, 0)
	page.goal.bg = page.goal:CreateTexture(nil, "BACKGROUND")
	page.goal.bg:SetAllPoints()
	page.goal.bg:SetColorTexture(1, 1, 1, 0.08)
	page.goal.fill = page.goal:CreateTexture(nil, "ARTWORK")
	page.goal.fill:SetPoint("TOPLEFT")
	page.goal.fill:SetPoint("BOTTOMLEFT")
	page.goal.fill:SetColorTexture(0.25, 0.75, 0.3, 0.7)
	page.goal.text = page.goal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.goal.text:SetPoint("LEFT", 6, 0)
	page.goal.text:SetPoint("RIGHT", -4, 0)
	page.goal.text:SetJustifyH("LEFT")
	page.goal.text:SetWordWrap(false)

	ns.Analysis.Build(f)
	ns.Analysis.frame:SetPoint("TOPLEFT", 0, -82)
	ns.Analysis.frame:SetPoint("BOTTOMRIGHT", 0, 0)
	ns.Analysis.frame:Hide()
	local strip = f:CreateTexture(nil, "BACKGROUND")
	page.strip = strip
	strip:SetPoint("TOPLEFT", 0, -82)
	strip:SetPoint("TOPRIGHT", 0, -82)
	strip:SetHeight(20)
	strip:SetColorTexture(1, 0.82, 0, 0.08)
	for i = 1, 5 do page.heads[i] = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall") end
	page.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	page.empty:SetPoint("TOPLEFT", 6, -TOP - 8)
	return f
end

-- The list shows as many rows as fit; the mouse wheel moves through the rest, and a thin gold mark on the right
-- edge shows where you are.
local function wheel(host, top)
	if host.wheelSet then return end
	host.wheelSet = true
	host:EnableMouseWheel(true)
	host:SetScript("OnMouseWheel", function(_, delta)
		page.offset = math.max(0, (page.offset or 0) - delta * 3)
		UI.Refresh()
	end)
	host.thumbTop = top
	host.track = host:CreateTexture(nil, "ARTWORK")
	host.track:SetColorTexture(1, 1, 1, 0.06)
	host.track:SetWidth(8)
	local thumb = CreateFrame("Button", nil, host)
	host.thumb = thumb
	thumb:SetWidth(8)
	thumb:SetFrameLevel((host:GetFrameLevel() or 1) + 20)
	thumb.tex = thumb:CreateTexture(nil, "OVERLAY")
	thumb.tex:SetAllPoints()
	thumb.tex:SetColorTexture(1, 0.82, 0, 0.75)
	-- drag it like any scrollbar
	thumb:SetScript("OnMouseDown", function(self) self.drag = true end)
	thumb:SetScript("OnMouseUp", function(self) self.drag = nil end)
	thumb:SetScript("OnHide", function(self) self.drag = nil end)
	thumb:SetScript("OnUpdate", function(self)
		if not self.drag then return end
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self.drag = nil return end
		local _, y = GetCursorPosition()
		y = y / (host:GetEffectiveScale() or 1)
		local room = math.max(1, (host.trackH or 1) - self:GetHeight())
		local frac = ((host:GetTop() or 0) - host.thumbTop - y - self:GetHeight() / 2) / room
		local off = math.floor(math.max(0, math.min(1, frac)) * (host.maxOff or 0) + 0.5)
		if off ~= page.offset then
			page.offset = off
			UI.Refresh()
		end
	end)
end
local function clampOffset(host, total, fit, rowH)
	page.offset = math.max(0, math.min(page.offset or 0, math.max(0, total - fit)))
	local t = host.thumb
	if t then
		t:SetShown(total > fit)
		host.track:SetShown(total > fit)
		host.rowInset = total > fit and -12 or 0 -- rows stop short of the scrollbar, so it never covers their text
		if total > fit then
			local track = fit * rowH
			local th = math.max(18, track * fit / total)
			host.trackH, host.maxOff = track, total - fit
			host.track:ClearAllPoints()
			host.track:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -host.thumbTop)
			host.track:SetHeight(track)
			t:ClearAllPoints()
			t:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -host.thumbTop - (track - th) * page.offset / (total - fit))
			t:SetHeight(th)
		end
	end
	return page.offset
end

local function row(i)
	local r = page.rows[i]
	if r then return r end
	r = UI.Row(page.frame, ROW_H, i)
	r:SetPoint("TOPLEFT", 0, -TOP - (i - 1) * ROW_H)
	r:SetPoint("RIGHT")
	r.cells = {}
	for c = 1, 5 do
		local fs = r:CreateFontString(nil, "OVERLAY", c == 2 and "GameFontNormalSmall" or "GameFontHighlightSmall")
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		r.cells[c] = fs
	end
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetHeight(10)
	r:SetScript("OnMouseUp", function(self, button)
		local v = VIEWS[page.view]
		if v.click then v.click(self, button) end
	end)
	page.rows[i] = r
	return r
end

local function refresh()
	local f = page.frame
	if not f then return end
	local w, h = f:GetWidth() or 0, f:GetHeight() or 0
	if w <= 0 or h <= 0 then return end
	local today = date and date("%Y-%m-%d") or "?"
	local weekAgo = (date and time) and date("%Y-%m-%d", time() - 6 * 86400) or today
	local t = { gold = 0, n = 0 }
	local week, all = { gold = 0, n = 0 }, { gold = 0, n = 0 }
	for _, e in ipairs(ns.db.ledger) do
		all.gold, all.n = all.gold + (e.copper or 0), all.n + 1
		if (e.day or "") >= weekAgo then week.gold, week.n = week.gold + (e.copper or 0), week.n + 1 end
		if e.day == today then t.gold, t.n = t.gold + (e.copper or 0), t.n + 1 end
	end
	t.cost, week.cost, all.cost = C.Costs(today, today), C.Costs(weekAgo, today), C.Costs()
	local mins = ((GetTime and GetTime() or 0) - ns.session.start) / 60
	local net = ns.session.gold - (ns.session.costs or 0)
	local perHour = mins >= 5 and math.floor(math.max(0, net) / mins * 60) or nil
	local values = { t, week, all, { gold = perHour } }
	local sw = (w - 3 * 6) / 4
	for i, box in ipairs(page.stats) do
		local v = values[i]
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", (i - 1) * (sw + 6), 0)
		box:SetWidth(math.max(40, sw))
		box.value:SetText(v.gold and ns.Coins(v.gold) or "-")
		-- net income: what came in minus the runes and materials it cost
		box.sub:SetText(box.label .. (v.n and ("  (" .. L["%d payments"]:format(v.n) .. ")") or "")
			.. ((v.cost or 0) > 0 and ("  |cffffffff" .. L["net %s"]:format(ns.Coins(math.max(0, v.gold - v.cost))) .. "|r") or ""))
	end

	local goal = C.Goal()
	if goal then
		local frac = math.min(1, math.max(0, net) / goal)
		page.goal.fill:SetWidth(math.max(1, frac * math.max(1, w - 372 - UI.MONEY_W - 12)))
		page.goal.fill:SetShown(frac > 0)
		page.goal.text:SetText(L["Session goal: %s of %s (%d%%)"]:format(ns.Coins(math.max(0, net)), ns.Coins(goal), math.floor(frac * 100)))
	else
		page.goal.fill:Hide()
		page.goal.text:SetText("|cff999999" .. L["No session goal. Type an amount on the right."] .. "|r")
	end
	page.goalBox:SetCopper(goal)

	local v = VIEWS[page.view] or VIEWS.payments
	page.pick.Update()
	for id, dd in pairs(page.subs) do
		dd:SetShown(id == page.view)
		if id == page.view then dd.Update() end
	end
	for i = 1, 5 do
		local c = v.cols[i]
		page.heads[i]:SetShown(c ~= nil)
		if c then
			page.heads[i]:ClearAllPoints()
			page.heads[i]:SetPoint("TOPLEFT", 6 + c[2] * w, -86)
			page.heads[i]:SetText(L[c[1]])
		end
	end
	page.strip:SetShown(not v.custom)
	ns.Analysis.frame:SetShown(v.custom == true)
	if v.custom then ns.Analysis.Refresh(w, h - 82) end
	local list = v.list()
	local fit = math.max(1, math.floor((h - TOP) / ROW_H))
	wheel(page.frame, TOP)
	if page.offsetView ~= page.view then page.offset, page.offsetView = 0, page.view end
	local off = clampOffset(page.frame, #list, fit, ROW_H)
	for i = 1, math.max(fit, #page.rows) do
		local e = i <= fit and list[i + off] or nil
		if e or page.rows[i] then
			local r = row(i)
			r:SetPoint("RIGHT", page.frame, "RIGHT", page.frame.rowInset or 0, 0)
			r:SetShown(e ~= nil)
			r.index = i + off
			if e then
				local texts = { v.fill(r, e, today) }
				for k = 1, 5 do
					local col, cell = v.cols[k], r.cells[k]
					cell:SetShown(col ~= nil)
					if col then
						cell:ClearAllPoints()
						cell:SetPoint("LEFT", 6 + col[2] * w, 0)
						cell:SetWidth(math.max(10, col[3] * w - 8))
						cell:SetText(texts[k] or "")
					end
				end
				local frac = v.bar and texts[6]
				r.bar:SetShown(frac ~= nil and frac ~= false and frac > 0)
				if frac and frac > 0 then
					local col = v.cols[v.bar]
					r.bar:ClearAllPoints()
					r.bar:SetPoint("LEFT", 6 + col[2] * w, 0)
					r.bar:SetWidth(math.max(2, frac * (col[3] * w - 14)))
					if texts[7] then r.bar:SetColorTexture(1, 0.6, 0.2, 0.8) else r.bar:SetColorTexture(1, 0.82, 0, 0.8) end
				end
			end
		end
	end
	page.empty:SetShown(#list == 0 and not v.custom)
	page.empty:SetText(L[v.empty])
	page.hidden = math.max(0, #list - fit - off)
end

-- For other files and the tests: switch the list shown.
function UI.LedgerView(id, sub)
	if VIEWS[id] then page.view = id end
	local v = VIEWS[page.view]
	if sub and v.subSet then v.subSet(sub) end
	UI.Refresh()
end
ns.LedgerPage = page

UI.AddPage({ minH = 320, id = "ledger", order = 82, title = L["Earnings"], build = build, refresh = refresh,
	status = function()
		if (page.hidden or 0) > 0 then return L["%d more not shown: make the window taller"]:format(page.hidden) end
		return (VIEWS[page.view] or VIEWS.payments).status()
	end })
