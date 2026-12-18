-- The business analysis of the Earnings tab: income, costs and profit over a period, the profit and loss of each
-- day as a graph, what every service and item brings in, when the money comes, and who pays. All of it is read
-- from Core/Books.lua; this file only draws.
local ADDON, ns = ...
local L = ns.L
local UI, C, B = ns.UI, ns.Customers, ns.Books

ns.AddStrings("frFR", {
	["Business analysis"] = "Analyse de l'activité",
	["Last 7 days"] = "7 derniers jours", ["Last 30 days"] = "30 derniers jours", ["Last 120 days"] = "120 derniers jours",
	["Income"] = "Recettes", ["Costs"] = "Coûts", ["Profit"] = "Bénéfice", ["Tips"] = "Pourboires",
	["Against the %d days before"] = "Par rapport aux %d jours d'avant",
	["Average payment"] = "Paiement moyen", ["Profit per day worked"] = "Bénéfice par jour travaillé",
	["Profit per hour open"] = "Bénéfice par heure d'ouverture",
	["%d%% of income"] = "%d%% des recettes", ["margin %d%%"] = "marge %d%%",
	["profit %s each"] = "bénéfice %s chacun", ["%d days worked of %d"] = "%d jours travaillés sur %d",
	["shop open %s"] = "boutique ouverte %s", ["counted from now on"] = "compté à partir de maintenant",
	["nothing recorded before"] = "rien d'enregistré avant", ["%.1f h"] = "%.1f h",
	["Profit and loss, day by day"] = "Bénéfices et pertes, jour par jour",
	["|cff5fd36fIncome|r goes up, |cffff6b63costs|r go down, the white mark is the day's profit."] = "Les |cff5fd36frecettes|r montent, les |cffff6b63coûts|r descendent, la marque blanche est le bénéfice du jour.",
	["Profit so far in this period"] = "Bénéfice cumulé sur la période",
	["No income and no cost recorded in this period."] = "Ni recette ni coût enregistrés sur cette période.",
	["Profit by service"] = "Bénéfice par service",
	["Sales"] = "Ventes", ["Margin"] = "Marge", ["Per sale"] = "Par vente", ["Average price"] = "Prix moyen",
	["Best sellers"] = "Meilleures ventes",
	["costs not tied to a service"] = "coûts non liés à un service",
	["earlier payments, not itemised"] = "paiements plus anciens, non détaillés",
	["When the money comes in"] = "Quand l'argent rentre",
	["Average profit by weekday"] = "Bénéfice moyen par jour de la semaine",
	["Income by hour of the day"] = "Recettes par heure de la journée",
	["Mon"] = "Lun", ["Tue"] = "Mar", ["Wed"] = "Mer", ["Thu"] = "Jeu", ["Fri"] = "Ven", ["Sat"] = "Sam", ["Sun"] = "Dim",
	["%d days worked"] = "%d jours travaillés",
	["Customers and orders"] = "Clients et commandes",
	["%d customers paid; %d of them had come before (%d%%)."] = "%d clients ont payé ; %d d'entre eux étaient déjà venus (%d%%).",
	["No customer paid in this period."] = "Aucun client n'a payé sur cette période.",
	["Best customer: %s, %s."] = "Meilleur client : %s, %s.",
	["Orders: %d served or paid, %d unpaid, %d dismissed."] = "Commandes : %d servies ou payées, %d impayées, %d renvoyées.",
	["Unpaid orders left %s on the table."] = "Les commandes impayées ont laissé %s sur la table.",
	["Best day: %s, %s. Weakest day: %s, %s."] = "Meilleur jour : %s, %s. Jour le plus faible : %s, %s.",
	["Counted from your payments and from the costs the addon books itself: a rune for each portal sold and the enchanting materials you supplied. Anything else you spend is not known here. Days are kept for 120 days; sales by item and by hour come from the last 500 payments."] = "Calculé à partir de vos paiements et des coûts que l'addon enregistre lui-même : une rune par portail vendu et les composants d'enchantement que vous avez fournis. Vos autres dépenses ne sont pas connues ici. Les jours sont gardés 120 jours ; les ventes par objet et par heure viennent des 500 derniers paiements.",
	["Income, costs and profit over the period chosen. Scroll for the rest."] = "Recettes, coûts et bénéfice sur la période choisie. Faites défiler pour la suite.",
	["%d customers"] = "%d clients",
})

local An = { span = 30, tiles = {}, heads = {}, cols = {}, cum = {}, rows = {}, items = {}, wd = {}, hr = {}, lines = {}, labels = {} }
ns.Analysis = An
An.SPANS = { { 7, "Last 7 days" }, { 30, "Last 30 days" }, { 120, "Last 120 days" } }
local WEEK = { 1, 2, 3, 4, 5, 6, 0 } -- Monday first; date("%w") counts from Sunday = 0
local WD_NAME = { [0] = "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" }
-- Gains are green and losses red, as in any profit and loss report: money in or kept is green, money out or lost
-- is red. Colour-blind readers tell the pair apart too on the dark panel (their lightness differs), and the sign
-- never rests on colour alone: a loss sits below the zero line and has a minus sign.
local GOLD = { 1, 0.82, 0 }
local GAIN, LOSS = { 0.247, 0.725, 0.314 }, { 0.788, 0.235, 0.216 } -- #3fb950, #c93c37: bars
local GAIN_TXT, LOSS_TXT = "ff5fd36f", "ffff6b63" -- brighter, for text on the dark panel
local SOLID = 1

-- Money that may be negative: a gain is green (with a plus sign when `plus`), a loss red with a minus sign.
local function money(copper, plus)
	copper = math.floor((tonumber(copper) or 0) + 0.5)
	if copper < 0 then return "|c" .. LOSS_TXT .. "-" .. ns.Coins(-copper) .. "|r" end
	if copper == 0 then return ns.Coins(0) end
	return "|c" .. GAIN_TXT .. (plus and "+" or "") .. ns.Coins(copper) .. "|r"
end
An.Money = money
-- A cost: money out, red with a minus sign.
local function spent(copper)
	copper = math.floor((tonumber(copper) or 0) + 0.5)
	if copper <= 0 then return ns.Coins(0) end
	return "|c" .. LOSS_TXT .. "-" .. ns.Coins(copper) .. "|r"
end
An.Spent = spent
-- A change in percent: green up, red down.
local function change(frac)
	local n = math.floor((frac or 0) * 100 + 0.5)
	if n == 0 then return "0%" end
	return "|c" .. (n > 0 and GAIN_TXT or LOSS_TXT) .. ("%+d%%"):format(n) .. "|r"
end
local function pct(frac) return math.floor((frac or 0) * 100 + 0.5) end
local function dayLabel(de)
	return L[WD_NAME[de.wd] or "Mon"] .. " " .. tostring(de.day)
end
function An.ServiceLabel(s)
	if s.id == "?" then return s.income > 0 and L["tips and trades without an order"] or L["costs not tied to a service"] end
	if s.id == B.UNSORTED then return L["earlier payments, not itemised"] end
	return tostring(B.Title(s.id) or s.id)
end
function An.ItemLabel(it)
	local title, mod = B.Title(it.service)
	local item = tonumber(it.item) or it.item
	return tostring(title or it.service) .. ": " .. C.LineLabel({ service = it.service, item = item, module = mod, qty = 1 }, ns.Lang())
end

local function tip(owner, title, ...)
	if not GameTooltip then return end
	GameTooltip:SetOwner(owner, "ANCHOR_TOP")
	GameTooltip:SetText(title)
	for i = 1, select("#", ...) do
		local line = select(i, ...)
		if line then GameTooltip:AddLine(line, 1, 1, 1) end
	end
	GameTooltip:Show()
end
local function hover(frame)
	frame:EnableMouse(true)
	frame:SetScript("OnEnter", function(self) if self.tipTitle then tip(self, self.tipTitle, unpack(self.tipLines or {})) end end)
	frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end
local function rect(parent, layer, c, a)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetColorTexture(c[1], c[2], c[3], a or SOLID)
	return t
end
local function paint(t, c, a) t:SetColorTexture(c[1], c[2], c[3], a or SOLID) end

function An.Build(parent)
	local f = CreateFrame("Frame", nil, parent)
	An.frame = f
	local scroll = CreateFrame("ScrollFrame", "BFFAnalysisScroll", f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -2)
	scroll:SetPoint("BOTTOMRIGHT", -26, 0)
	local body = CreateFrame("Frame", nil, scroll)
	body:SetSize(600, 10)
	if scroll.SetScrollChild then scroll:SetScrollChild(body) end
	An.scroll, An.body = scroll, body

	for i = 1, 8 do
		local box = CreateFrame("Frame", nil, body)
		box:SetHeight(54)
		box.bg = box:CreateTexture(nil, "BACKGROUND")
		box.bg:SetAllPoints()
		box.bg:SetColorTexture(1, 0.82, 0, 0.07)
		box.label = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		box.label:SetPoint("TOPLEFT", 8, -6)
		box.label:SetPoint("RIGHT", -4, 0)
		box.label:SetJustifyH("LEFT")
		box.label:SetWordWrap(false)
		box.value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		box.value:SetPoint("TOPLEFT", 8, -20)
		box.sub = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		box.sub:SetPoint("BOTTOMLEFT", 8, 5)
		box.sub:SetPoint("RIGHT", -4, 0)
		box.sub:SetJustifyH("LEFT")
		box.sub:SetWordWrap(false)
		An.tiles[i] = box
	end

	-- the two graphs: each day is a column
	An.graph = CreateFrame("Frame", nil, body)
	An.graph.bg = rect(An.graph, "BACKGROUND", { 1, 1, 1 }, 0.04)
	An.graph.bg:SetAllPoints()
	An.graph.zero = rect(An.graph, "BORDER", { 1, 1, 1 }, 0.25)
	An.graph.zero:SetHeight(1)
	An.graph.top = An.graph:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	An.graph.top:SetPoint("TOPLEFT", 4, -3)
	An.graph.bottom = An.graph:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	An.graph.bottom:SetPoint("BOTTOMLEFT", 4, 3)
	An.graph.none = An.graph:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	An.graph.none:SetPoint("CENTER")
	An.run = CreateFrame("Frame", nil, body)
	An.run.bg = rect(An.run, "BACKGROUND", { 1, 1, 1 }, 0.04)
	An.run.bg:SetAllPoints()
	An.run.zero = rect(An.run, "BORDER", { 1, 1, 1 }, 0.25)
	An.run.zero:SetHeight(1)
	An.run.top = An.run:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	An.run.top:SetPoint("TOPLEFT", 4, -3)
	An.week = CreateFrame("Frame", nil, body)
	An.day = CreateFrame("Frame", nil, body)
	return f
end

local function label(key, font)
	local fs = An.labels[key]
	if not fs then
		fs = An.body:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
		fs:SetJustifyH("LEFT")
		fs:SetJustifyV("TOP")
		An.labels[key] = fs
	end
	fs:Show()
	return fs
end
-- A gold title with a rule under it at height y; returns the y below.
local function header(i, text, y, W)
	local h = An.heads[i]
	if not h then
		h = { fs = An.body:CreateFontString(nil, "OVERLAY", "GameFontNormal"), line = rect(An.body, "ARTWORK", GOLD, 0.35) }
		h.line:SetHeight(1)
		if ns.Look then ns.Look.Tint(h.fs) ns.Look.Tint(h.line, 0.35) end
		An.heads[i] = h
	end
	h.fs:ClearAllPoints()
	h.fs:SetPoint("TOPLEFT", 2, y - 8)
	h.fs:SetText(text)
	h.line:ClearAllPoints()
	h.line:SetPoint("TOPLEFT", 0, y - 25)
	h.line:SetWidth(W)
	return y - 32
end

-- A table: column titles, then one row per entry. cols = { { title, x, width } } as parts of W.
local function tableRows(store, name, cols, list, fill, y, W)
	for k, c in ipairs(cols) do
		local fs = label(name .. "head" .. k, "GameFontNormalSmall")
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", 6 + c[2] * W, y)
		fs:SetText(L[c[1]])
	end
	y = y - 18
	for i = 1, math.max(#list, #store) do
		local e, r = list[i], store[i]
		if e and not r then
			r = UI.Row(An.body, 20, i)
			r.cells = {}
			for k = 1, #cols do
				local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				fs:SetJustifyH("LEFT")
				fs:SetWordWrap(false)
				r.cells[k] = fs
			end
			store[i] = r
		end
		if r then
			r:SetShown(e ~= nil)
			if e then
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", 0, y)
				r:SetWidth(W)
				local texts = { fill(e) }
				for k, c in ipairs(cols) do
					r.cells[k]:ClearAllPoints()
					r.cells[k]:SetPoint("LEFT", 6 + c[2] * W, 0)
					r.cells[k]:SetWidth(math.max(10, c[3] * W - 8))
					r.cells[k]:SetText(texts[k] or "")
				end
				y = y - 20
			end
		end
	end
	return y
end

-- Bar width for a slot of `bw` pixels: a 2 px gap between bars, and never fatter than 22 px.
local function barWidth(bw)
	local gap = bw >= 6 and 2 or (bw >= 3 and 1 or 0)
	return math.max(1, math.min(22, bw - gap))
end
-- A row of bars over `host`: values[i] = { v = number, title = , lines = { } , text = label under it }.
-- Above the zero line in green, below it in red, on one scale.
local function bars(store, host, values, W, H)
	local up, down = 0, 0
	for _, e in ipairs(values) do
		if e.v > 0 then up = math.max(up, e.v) elseif e.v < 0 then down = math.max(down, -e.v) end
	end
	local room = H - 16
	local zero = 14 + ((up + down) > 0 and room * down / (up + down) or 0)
	local scale = (up + down) > 0 and room / (up + down) or 0
	if not host.zero then
		host.zero = rect(host, "BORDER", { 1, 1, 1 }, 0.25)
		host.zero:SetHeight(1)
	end
	host.zero:ClearAllPoints()
	host.zero:SetPoint("BOTTOMLEFT", 0, zero)
	host.zero:SetWidth(W)
	local bw = W / math.max(1, #values)
	local inner = barWidth(bw)
	for i, e in ipairs(values) do
		local b = store[i]
		if not b then
			b = CreateFrame("Frame", nil, host)
			b.bar = rect(b, "ARTWORK", GAIN)
			b.text = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			b.text:SetPoint("BOTTOM", 0, 0)
			hover(b)
			store[i] = b
		end
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", (i - 1) * bw, 0)
		b:SetSize(math.max(1, bw), H)
		b.bar:SetShown(e.v ~= 0)
		b.bar:ClearAllPoints()
		b.bar:SetWidth(inner)
		b.bar:SetHeight(math.max(1, math.abs(e.v) * scale))
		if e.v < 0 then
			paint(b.bar, LOSS)
			b.bar:SetPoint("TOP", b, "BOTTOM", 0, zero)
		else
			paint(b.bar, GAIN)
			b.bar:SetPoint("BOTTOM", 0, zero)
		end
		b.text:SetText(e.text or "")
		b.tipTitle, b.tipLines = e.title, e.lines
	end
end

local function drawGraphs(r, y, W)
	local n, GH, RH = #r.days, 120, 56
	local maxI, maxC, maxRun = 0, 0, 0
	for _, de in ipairs(r.days) do
		maxI, maxC, maxRun = math.max(maxI, de.income), math.max(maxC, de.cost), math.max(maxRun, math.abs(de.run))
	end
	local g = An.graph
	g:ClearAllPoints()
	g:SetPoint("TOPLEFT", 0, y)
	g:SetSize(W, GH)
	local any = maxI > 0 or maxC > 0
	g.none:SetShown(not any)
	g.none:SetText(L["No income and no cost recorded in this period."])
	-- the zero line sits where income (above) and costs (below) each get room in proportion, costs at least a sixth
	local room = GH - 8
	local down = (maxC > 0) and math.max(room / 6, room * maxC / (maxI + maxC)) or 0
	if maxI <= 0 and maxC > 0 then down = room end
	local up = room - down
	local zeroY = 4 + down -- from the bottom
	g.zero:ClearAllPoints()
	g.zero:SetPoint("BOTTOMLEFT", 0, zeroY)
	g.zero:SetWidth(W)
	g.top:SetText(any and ns.Coins(maxI) or "")
	g.bottom:SetText(maxC > 0 and ("-" .. ns.Coins(maxC)) or "")

	local run = An.run
	run:ClearAllPoints()
	run:SetPoint("TOPLEFT", 0, y - GH - 34)
	run:SetSize(W, RH)
	local neg = false
	for _, de in ipairs(r.days) do neg = neg or de.run < 0 end
	local runZero = neg and RH / 2 or 3
	local runRoom = (neg and RH / 2 or RH) - 6
	run.zero:ClearAllPoints()
	run.zero:SetPoint("BOTTOMLEFT", 0, runZero)
	run.zero:SetWidth(W)
	run.top:SetText(any and money(r.profit) or "")

	local bw = W / n
	local inner = math.max(1, bw - (bw >= 4 and 1 or 0))
	for i = 1, math.max(n, #An.cols) do
		local de, c = r.days[i], An.cols[i]
		if de and not c then
			c = CreateFrame("Frame", nil, g)
			c.inc, c.cost = rect(c, "ARTWORK", GAIN), rect(c, "ARTWORK", LOSS)
			c.mark = rect(c, "OVERLAY", { 1, 1, 1 }, 1)
			c.mark:SetHeight(2)
			hover(c)
			c.run = rect(run, "ARTWORK", GAIN)
			An.cols[i] = c
		end
		if c then
			c:SetShown(de ~= nil)
			c.run:SetShown(de ~= nil)
			if de then
				c:ClearAllPoints()
				c:SetPoint("BOTTOMLEFT", (i - 1) * bw, 0)
				c:SetSize(math.max(1, bw), GH)
				-- the day's income in green above the line, its costs in red below, the white mark its profit
				local hi = maxI > 0 and de.income / maxI * up or 0
				local hc = maxC > 0 and de.cost / maxC * down or 0
				c.inc:SetShown(hi >= 0.5)
				c.inc:ClearAllPoints()
				c.inc:SetPoint("BOTTOMLEFT", 0, zeroY)
				c.inc:SetSize(inner, math.max(1, hi))
				c.cost:SetShown(hc >= 0.5)
				c.cost:ClearAllPoints()
				c.cost:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, zeroY)
				c.cost:SetSize(inner, math.max(1, hc))
				-- the day's profit, on the scale of whichever side it falls
				local worked = de.income > 0 or de.cost > 0
				local py = de.profit >= 0 and (maxI > 0 and de.profit / maxI * up or 0) or -(maxC > 0 and math.min(down, -de.profit / maxC * down) or 0)
				c.mark:SetShown(worked)
				c.mark:ClearAllPoints()
				c.mark:SetPoint("BOTTOMLEFT", 0, zeroY + py - 1)
				c.mark:SetWidth(inner)
				c.tipTitle = dayLabel(de)
				c.tipLines = { L["Income"] .. ": " .. ns.Coins(de.income), L["Costs"] .. ": " .. spent(de.cost),
					L["Profit"] .. ": " .. money(de.profit), L["%d customers"]:format(de.customers or 0) }
				local hr = maxRun > 0 and math.abs(de.run) / maxRun * runRoom or 0
				c.run:ClearAllPoints()
				if de.run < 0 then
					paint(c.run, LOSS)
					c.run:SetPoint("TOPLEFT", run, "BOTTOMLEFT", (i - 1) * bw, runZero)
				else
					paint(c.run, GAIN)
					c.run:SetPoint("BOTTOMLEFT", (i - 1) * bw, runZero)
				end
				c.run:SetShown(de.run ~= 0)
				c.run:SetSize(inner, math.max(1, hr))
			end
		end
	end
	local a, b = label("from", "GameFontDisableSmall"), label("to", "GameFontDisableSmall")
	a:ClearAllPoints()
	a:SetPoint("TOPLEFT", 2, y - GH - 3)
	a:SetText(r.from)
	b:ClearAllPoints()
	b:SetPoint("TOPRIGHT", An.body, "TOPLEFT", W - 2, y - GH - 3)
	b:SetText(r.to)
	local cap = label("runCap", "GameFontNormalSmall")
	cap:ClearAllPoints()
	cap:SetPoint("TOPLEFT", 2, y - GH - 18)
	cap:SetText(L["Profit so far in this period"])
	return y - GH - 34 - RH - 4
end

function An.Refresh(w, h)
	local f = An.frame
	if not f then return end
	local W = math.max(360, (w or f:GetWidth() or 600) - 30)
	An.body:SetWidth(W)
	local r = B.Report(An.span)
	An.report = r

	-- the figures
	local grew = r.profit - r.prev.profit
	local tiles = {
		{ L["Income"], ns.Coins(r.income), L["%d payments"]:format(r.payments) },
		{ L["Costs"], spent(r.cost), r.income > 0 and L["%d%% of income"]:format(pct(r.cost / r.income)) or "" },
		{ L["Profit"], money(r.profit), r.margin and L["margin %d%%"]:format(pct(r.margin)) or "" },
		{ L["Against the %d days before"]:format(r.span), (r.prev.income > 0 or r.prev.cost > 0) and money(grew, true) or "-",
			(r.prev.profit > 0 and change(grew / r.prev.profit)) or ((r.prev.income > 0 or r.prev.cost > 0) and "" or L["nothing recorded before"]) },
		{ L["Average payment"], r.perPayment and ns.Coins(r.perPayment) or "-", r.profitPerPayment and L["profit %s each"]:format(money(r.profitPerPayment)) or "" },
		{ L["Profit per day worked"], r.perDay and money(r.perDay) or "-", L["%d days worked of %d"]:format(r.active, #r.days) },
		{ L["Profit per hour open"], r.perHour and money(r.perHour) or "-",
			r.open >= 60 and L["shop open %s"]:format(L["%.1f h"]:format(r.open / 3600)) or L["counted from now on"] },
		{ L["Tips"], ns.Coins(r.tips), r.income > 0 and L["%d%% of income"]:format(pct(r.tips / r.income)) or "" },
	}
	local tw = (W - 3 * 6) / 4
	for i, box in ipairs(An.tiles) do
		local t = tiles[i]
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", ((i - 1) % 4) * (tw + 6), -math.floor((i - 1) / 4) * 60)
		box:SetWidth(tw)
		box.label:SetText(t[1])
		box.value:SetText(t[2])
		box.sub:SetText(t[3])
	end
	local y = -120

	y = header(1, L["Profit and loss, day by day"], y, W)
	local legend = label("legend")
	legend:ClearAllPoints()
	legend:SetPoint("TOPLEFT", 2, y)
	legend:SetText(L["|cff5fd36fIncome|r goes up, |cffff6b63costs|r go down, the white mark is the day's profit."])
	y = drawGraphs(r, y - 16, W)

	y = header(2, L["Profit by service"], y, W)
	y = tableRows(An.rows, "svc", { { "What", 0, 0.30 }, { "Sales", 0.30, 0.09 }, { "Income", 0.39, 0.14 }, { "Costs", 0.53, 0.13 },
		{ "Profit", 0.66, 0.14 }, { "Margin", 0.80, 0.08 }, { "Per sale", 0.88, 0.12 } }, r.services, function(s)
		local margin = s.margin and (pct(s.margin) .. "%") or ""
		if s.margin and s.margin < 0 then margin = "|c" .. LOSS_TXT .. margin .. "|r" end
		return An.ServiceLabel(s), s.n > 0 and tostring(s.n) or "", ns.Coins(s.income), s.cost > 0 and spent(s.cost) or "",
			money(s.profit), margin, s.each and money(s.each) or ""
	end, y, W)

	local best = {}
	for i = 1, math.min(8, #r.items) do best[i] = r.items[i] end
	if #best > 0 then
		y = header(3, L["Best sellers"], y - 6, W)
		y = tableRows(An.items, "item", { { "What", 0, 0.46 }, { "Sales", 0.46, 0.12 }, { "Income", 0.58, 0.20 }, { "Average price", 0.78, 0.22 } }, best, function(it)
			return An.ItemLabel(it), tostring(it.n), ns.Coins(it.income), ns.Coins(it.each)
		end, y, W)
		An.heads[3].fs:Show()
		An.heads[3].line:Show()
	else
		tableRows(An.items, "item", {}, {}, function() end, y, W)
		if An.heads[3] then An.heads[3].fs:Hide() An.heads[3].line:Hide() end
		for k = 1, 4 do if An.labels["itemhead" .. k] then An.labels["itemhead" .. k]:Hide() end end
	end

	-- when: by weekday (average profit of the days worked) and by hour (income)
	y = header(4, L["When the money comes in"], y - 6, W)
	local capA, capB = label("capWeek", "GameFontNormalSmall"), label("capHour", "GameFontNormalSmall")
	local leftW, gap = math.floor(W * 0.36), 16
	capA:ClearAllPoints()
	capA:SetPoint("TOPLEFT", 2, y)
	capA:SetText(L["Average profit by weekday"])
	capB:ClearAllPoints()
	capB:SetPoint("TOPLEFT", leftW + gap + 2, y)
	capB:SetText(L["Income by hour of the day"])
	y = y - 16
	local BH = 84
	local wv, hv = {}, {}
	for _, wd in ipairs(WEEK) do
		local e = r.weekdays[wd]
		local avg = e.days > 0 and e.profit / e.days or 0
		wv[#wv + 1] = { v = avg, text = L[WD_NAME[wd]], title = L[WD_NAME[wd]], lines = { L["%d days worked"]:format(e.days),
			L["Income"] .. ": " .. ns.Coins(e.income), L["Profit"] .. ": " .. money(e.profit) } }
	end
	for hh = 0, 23 do
		local e = r.hours[hh]
		hv[#hv + 1] = { v = e.income, text = (hh % 3 == 0) and tostring(hh) or "", title = ("%02d:00 - %02d:59"):format(hh, hh),
			lines = { L["%d payments"]:format(e.n), L["Income"] .. ": " .. ns.Coins(e.income) } }
	end
	An.week:ClearAllPoints()
	An.week:SetPoint("TOPLEFT", 0, y)
	An.week:SetSize(leftW, BH)
	An.day:ClearAllPoints()
	An.day:SetPoint("TOPLEFT", leftW + gap, y)
	An.day:SetSize(W - leftW - gap, BH)
	bars(An.wd, An.week, wv, leftW, BH)
	bars(An.hr, An.day, hv, W - leftW - gap, BH)
	y = y - BH - 4

	-- who pays
	y = header(5, L["Customers and orders"], y - 6, W)
	local text = {}
	if r.payers > 0 then
		text[#text + 1] = L["%d customers paid; %d of them had come before (%d%%)."]:format(r.payers, r.returning, pct(r.returning / r.payers))
		if r.top then text[#text + 1] = L["Best customer: %s, %s."]:format(tostring(r.top.name), ns.Coins(r.top.copper)) end
	else
		text[#text + 1] = L["No customer paid in this period."]
	end
	text[#text + 1] = L["Orders: %d served or paid, %d unpaid, %d dismissed."]:format(r.orders.served + r.orders.paid, r.orders.unpaid, r.orders.dismissed)
	if r.lost > 0 then text[#text + 1] = L["Unpaid orders left %s on the table."]:format(ns.Coins(r.lost)) end
	if r.best and r.worst and r.active > 1 then
		text[#text + 1] = L["Best day: %s, %s. Weakest day: %s, %s."]:format(dayLabel(r.best), money(r.best.profit), dayLabel(r.worst), money(r.worst.profit))
	end
	An.text = text
	for i = 1, math.max(#text, #An.lines) do
		local fs = An.lines[i]
		if text[i] and not fs then
			fs = An.body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			fs:SetJustifyH("LEFT")
			An.lines[i] = fs
		end
		if fs then
			fs:SetShown(text[i] ~= nil)
			if text[i] then
				fs:ClearAllPoints()
				fs:SetPoint("TOPLEFT", 6, y)
				fs:SetWidth(W - 12)
				fs:SetText(text[i])
				y = y - 18
			end
		end
	end

	local note = label("note", "GameFontDisableSmall")
	note:ClearAllPoints()
	note:SetPoint("TOPLEFT", 6, y - 8)
	note:SetWidth(W - 12)
	if note.SetWordWrap then note:SetWordWrap(true) end
	note:SetText(ns.enchantOnly and L["Profit deducts the materials you supplied. Daily totals cover 120 days. Item and hourly sales use your last 500 payments."]
		or L["Counted from your payments and from the costs the addon books itself: a rune for each portal sold and the enchanting materials you supplied. Anything else you spend is not known here. Days are kept for 120 days; sales by item and by hour come from the last 500 payments."])
	local nh = note.GetStringHeight and note:GetStringHeight() or 0
	if not nh or nh < 10 then nh = 40 end
	An.body:SetHeight(-y + 8 + nh + 12)
end
