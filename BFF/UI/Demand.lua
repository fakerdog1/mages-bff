-- The market panel: when people ask (requests per hour of the day over the last 30 days, as bars, and per day of the
-- week as a grid: when to open the shop), what they ask for most, split into what you have and what you do not, and
-- which other sellers are advertising right now. Opened with BFF.DemandPanel.Toggle() or /bffmarket.
local ADDON, ns = ...
local L = ns.L
ns.AddStrings("frFR", {
	["Market"] = "Marché",
	["Requests by hour of the day"] = "Demandes par heure de la journée",
	["Everything"] = "Tout",
	["%d requests over %d days. Busiest hour: %dh (%d)."] = "%d demandes sur %d jours. Heure la plus chargée : %dh (%d).",
	["No request counted yet. Leave the shop listening and come back."] = "Aucune demande comptée pour l'instant. Laissez la boutique à l'écoute et revenez.",
	["When to open: by day and hour"] = "Quand ouvrir : par jour et par heure",
	["Busiest: %s"] = "Le plus chargé : %s",
	["Invites, last %d days: %d sent, %d joined, %d already in a group (%d of them invited at once), %d declined"] = "Invitations, %d derniers jours : %d envoyées, %d acceptées, %d déjà dans un groupe (dont %d invités aussitôt), %d refusées",
	["%s: %d requests, busiest at %dh (%d)"] = "%s : %d demandes, le plus chargé à %dh (%d)",
	["%s: no request yet"] = "%s : aucune demande pour l'instant",
	["Asked most, you have it"] = "Le plus demandé, vous l'avez",
	["Asked most, you don't have it"] = "Le plus demandé, vous ne l'avez pas",
	["Nothing yet."] = "Rien pour l'instant.",
	["%dh to %dh: %d requests here, %d heard elsewhere"] = "%dh à %dh : %d demandes ici, %d entendues ailleurs",
	["Gold bars: asked where you were. Blue lines: heard elsewhere by other BFF sellers (%d), never added to yours."] = "Barres dorées : demandé là où vous étiez. Lignes bleues : entendu ailleurs par d'autres vendeurs BFF (%d), jamais ajouté aux vôtres.",
	["Requests by hour: %s"] = "Demandes par heure : %s",
	["Click a day to see its hours as bars above. Click it again for all days."] = "Cliquez sur un jour pour voir ses heures en barres ci-dessus. Cliquez de nouveau pour tous les jours.",
	["%d requests on %s. Busiest hour: %dh (%d)."] = "%d demandes le %s. Heure la plus chargée : %dh (%d).",
	["No request counted on %s yet."] = "Aucune demande comptée le %s pour l'instant.",
	["Monday"] = "lundi", ["Tuesday"] = "mardi", ["Wednesday"] = "mercredi", ["Thursday"] = "jeudi", ["Friday"] = "vendredi", ["Saturday"] = "samedi", ["Sunday"] = "dimanche",
	["Mon"] = "lun", ["Tue"] = "mar", ["Wed"] = "mer", ["Thu"] = "jeu", ["Fri"] = "ven", ["Sat"] = "sam", ["Sun"] = "dim",
	["Other sellers, last 15 minutes"] = "Autres vendeurs, 15 dernières minutes",
	["%dh to %dh: %d requests"] = "%dh à %dh : %d demandes",
	["Showing: %s"] = "Affiché : %s",
	["Asked elsewhere, last hour"] = "Demandé ailleurs, dernière heure",
	["%d other sellers with BFF heard from"] = "%d autres vendeurs avec BFF entendus",
	["Nothing heard from other zones yet."] = "Rien entendu des autres zones pour l'instant.",
	["Off: Settings > Automation > Work with other BFF sellers."] = "Désactivé : Réglages > Automatisation > Travailler avec les autres vendeurs BFF.",
})
local P = {}
ns.DemandPanel = P

local W, H, BAR_W, BAR_H = 460, 626, 14, 110
local LEFT, CELL_H, LIST = 46, 12, 6 -- where the columns of hours start; a row of the week grid; rows per list
local DAYS = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" }
local DAY_NAMES = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }
local frame
local shown -- service filter, nil = everything
local oneDay -- the day of the week the bars show (1 Monday to 7), nil = all of them

local function titleOf(service)
	local s = ns.Watch and ns.Watch.services[service]
	return s and L[s.title] or service
end
-- "Stormwind", an enchant's name, or the raw item code: asked from the module that sells the service.
local function itemLabel(row)
	if not row.item then return titleOf(row.service) end
	-- only the module that sells it is asked: another one would call a portal "an enchant"
	for _, m in ipairs(ns.ActiveModules()) do
		local mine = false
		for _, sv in ipairs(m.services or {}) do mine = mine or sv.id == row.service end
		if mine and m.short then
			local ok, _, label = pcall(m.short, { service = row.service, item = row.item, module = m.id }, ns.Lang())
			if ok and type(label) == "string" and label ~= "" and label ~= row.service then return label end
		end
	end
	return titleOf(row.service) .. " " .. row.item
end

-- Do you have it? true / false, or nil when the row names nothing of its own ("LF enchanter") or belongs to a
-- module this character does not use. A recipe you have and lack the materials for is still yours.
local MINE = { ready = true, reagent = true, materials = true }
local function canDo(row)
	for _, m in ipairs(ns.ActiveModules()) do
		for _, s in ipairs(m.services or {}) do
			if s.id == row.service then
				if not row.item and s.unclear then return nil end
				if not m.verdict then return true end
				local ok, state = pcall(m.verdict, { service = row.service, item = row.item, module = m.id })
				if not ok then return nil end
				return MINE[state] == true
			end
		end
	end
	return nil
end
P.CanDo = canDo

P.Label = itemLabel

local function paint()
	if not frame then return end
	local D = ns.Demand
	local hours, max, total = D.ByHour(shown, nil, oneDay)
	frame.head:SetText(oneDay and L["Requests by hour: %s"]:format(L[DAY_NAMES[oneDay]]) or L["Requests by hour of the day"])
	-- behind them, in blue: what other sellers heard elsewhere, against its own busiest hour (the shape of the day)
	local far, farMax, farTotal = D.ByHour(shown, D.FarStore(), oneDay)
	local best = 0
	for h = 0, 23 do
		if hours[h] > hours[best] then best = h end
		local bar = frame.bars[h]
		bar:SetHeight(math.max(1, (max > 0 and hours[h] / max or 0) * BAR_H))
		bar:SetColorTexture(1, 0.82, 0, hours[h] > 0 and (h == best and 1 or 0.6) or 0.15)
		local back = frame.farBars[h]
		back:ClearAllPoints()
		back:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", LEFT - 1 + h * (BAR_W + 2), -(60 + BAR_H) + (farMax > 0 and far[h] / farMax or 0) * BAR_H)
		back:SetShown(far[h] > 0)
		frame.hit[h].tipTitle = farTotal > 0 and L["%dh to %dh: %d requests here, %d heard elsewhere"]:format(h, (h + 1) % 24, hours[h], far[h])
			or L["%dh to %dh: %d requests"]:format(h, (h + 1) % 24, hours[h])
	end
	frame.legend:SetText(farTotal > 0 and ("|cff999999" .. L["Gold bars: asked where you were. Blue lines: heard elsewhere by other BFF sellers (%d), never added to yours."]:format(farTotal) .. "|r") or "")
	frame.pick:SetText(L["Showing: %s"]:format(shown and titleOf(shown) or L["Everything"]))
	if oneDay and total == 0 then
		frame.total:SetText(L["No request counted on %s yet."]:format(L[DAY_NAMES[oneDay]]))
	elseif oneDay then
		frame.total:SetText(L["%d requests on %s. Busiest hour: %dh (%d)."]:format(total, L[DAY_NAMES[oneDay]], best, hours[best]))
	elseif total == 0 then
		frame.total:SetText(L["No request counted yet. Leave the shop listening and come back."])
	else
		frame.total:SetText(L["%d requests over %d days. Busiest hour: %dh (%d)."]:format(total, D.Days(), best, hours[best]))
	end
	-- the week: one row per day, the same columns of hours as the bars; the fuller the hour, the brighter
	-- Each day is shaded against its own busiest hour (the busy part of a Tuesday is not that of a Sunday), which
	-- is the brightest cell and is named at the end of the row. How the days compare: hover a row for its total.
	local grid, _, _, perDay = D.ByWeek(shown)
	for w = 1, 7 do
		local peak = 0
		for h = 0, 23 do
			if grid[w][h] > grid[w][peak] then peak = h end
		end
		local top = grid[w][peak]
		for h = 0, 23 do
			local n = grid[w][h]
			if n > 0 and n == top then frame.cells[w][h]:SetColorTexture(1, 0.95, 0.6, 1)
			else frame.cells[w][h]:SetColorTexture(1, 0.82, 0, n > 0 and (0.3 + 0.6 * n / top) or 0.07) end
		end
		frame.dayPeak[w]:SetText(top > 0 and (peak .. "h") or "")
		-- the day whose hours the bars show: its name in white, a faint band over its row
		frame.dayName[w]:SetTextColor(oneDay == w and 1 or 0.5, oneDay == w and 1 or 0.5, oneDay == w and 1 or 0.5)
		frame.dayBand[w]:SetShown(oneDay == w)
		local day = L[DAYS[w]]
		frame.dayHit[w].tipTitle = perDay[w] > 0 and L["%s: %d requests, busiest at %dh (%d)"]:format(day, perDay[w], peak, grid[w][peak])
			or L["%s: no request yet"]:format(day)
	end
	local best = {}
	for _, b in ipairs(D.Best(3, shown)) do best[#best + 1] = ("%s %dh |cff999999%d|r"):format(L[DAYS[b.day]], b.hour, b.count) end
	frame.best:SetText(#best > 0 and L["Busiest: %s"]:format(table.concat(best, "   ")) or "")
	-- what became of our invitations (all services)
	local inv = D.InviteSum(7)
	frame.invites:SetText(inv.sent > 0 and L["Invites, last %d days: %d sent, %d joined, %d already in a group (%d of them invited at once), %d declined"]:format(
		inv.days, inv.sent, inv.joined, inv.other, inv.otherInstant, inv.declined) or "")
	-- what is asked most: what you have, and what you turn away
	local have, lack = D.Split(LIST, shown, canDo)
	for i = 1, LIST do
		for _, side in ipairs({ { frame.have, have }, { frame.lack, lack } }) do
			local row = side[2][i]
			local text = row and ("|cff999999" .. row.count .. "|r  " .. itemLabel(row)) or ""
			if i == 1 and not row then text = "|cff999999" .. L["Nothing yet."] .. "|r" end
			side[1][i]:SetText(text)
		end
	end
	-- what sellers with the addon hear in other zones (Core/Net.lua)
	local pooled, online = {}, 0
	if ns.Net and ns.Net.Enabled() then
		local list
		list, online = ns.Net.Pooled(6)
		for _, row in ipairs(list) do pooled[#pooled + 1] = itemLabel(row) .. " |cff999999" .. row.count .. "|r" end
	end
	frame.pooledHead:SetText(L["Asked elsewhere, last hour"] .. "  |cff999999" .. L["%d other sellers with BFF heard from"]:format(online) .. "|r")
	frame.pooled:SetText(#pooled > 0 and table.concat(pooled, "    ") or ("|cff999999" .. (ns.Net and ns.Net.Enabled() and L["Nothing heard from other zones yet."] or L["Off: Settings > Automation > Work with other BFF sellers."]) .. "|r"))
	local sellers = {}
	for _, r in ipairs(ns.Watch.Rows()) do
		local price = r.low and ("  " .. ns.Coins(r.low) .. ((r.high ~= r.low) and (" - " .. ns.Coins(r.high)) or "")) or ""
		sellers[#sellers + 1] = ("%s: %d%s  |cff999999%s|r"):format(r.title, r.count, price, r.names)
	end
	frame.sellers:SetText(#sellers > 0 and table.concat(sellers, "\n") or ("|cff999999" .. ns.Watch.Summary() .. "|r"))
end

local function build()
	local f = CreateFrame("Frame", "BFFMarket", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame = f
	f:SetSize(W, H)
	f:SetPoint("CENTER", 0, 40)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0.06, 0.05, 0.04, 1)
	end
	f:SetFrameStrata("HIGH")
	if f.SetToplevel then f:SetToplevel(true) end -- a click brings it in front of the main window, as with our other windows
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if ns.Look and ns.Look.Locked() then return end self:StartMoving() end)
	if ns.Look then ns.Look.Apply(f) end
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BFFMarket" end
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 0, 0)
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText(L["Market"])
	local deals = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	deals:SetSize(170, 22)
	deals:SetPoint("TOPRIGHT", -40, -9)
	deals:SetText(L["Material deals"])
	deals:SetScript("OnClick", function() ns.SourcingPanel.Toggle() end)

	local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	head:SetPoint("TOPLEFT", 14, -40)
	head:SetText(L["Requests by hour of the day"])
	f.head = head
	-- one button that steps through: everything, then each service that was asked for
	f.pick = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.pick:SetSize(170, 20)
	f.pick:SetPoint("TOPRIGHT", -14, -37)
	f.pick:SetScript("OnClick", function()
		local list = ns.Demand.Services()
		local at = 0
		for i, s in ipairs(list) do if s == shown then at = i end end
		shown = list[at + 1]
		paint()
	end)

	f.bars, f.hit, f.farBars = {}, {}, {}
	local left, base = LEFT, -(60 + BAR_H)
	for h = 0, 23 do
		local x = left + h * (BAR_W + 2)
		local bar = f:CreateTexture(nil, "ARTWORK")
		bar:SetWidth(BAR_W)
		bar:SetPoint("BOTTOMLEFT", f, "TOPLEFT", x, base)
		f.bars[h] = bar
		-- what was heard elsewhere: a thin blue line across the column at its own height. Your own bars keep their
		-- full width and height whether or not there is anything from other sellers.
		local back = f:CreateTexture(nil, "OVERLAY")
		back:SetSize(BAR_W + 2, 2)
		back:SetColorTexture(0.45, 0.65, 1, 1)
		back:Hide()
		f.farBars[h] = back
		local hit = CreateFrame("Frame", nil, f)
		hit:SetSize(BAR_W + 2, BAR_H)
		hit:SetPoint("BOTTOMLEFT", f, "TOPLEFT", x, base)
		hit:EnableMouse(true)
		hit:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.tipTitle or "")
			GameTooltip:Show()
		end)
		hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.hit[h] = hit
		if h % 3 == 0 then
			local label = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
			label:SetPoint("TOPLEFT", f, "TOPLEFT", x - 1, base - 3)
			label:SetText(h .. "h")
		end
	end
	local axis = f:CreateTexture(nil, "ARTWORK")
	axis:SetHeight(1)
	axis:SetPoint("TOPLEFT", left - 2, base)
	axis:SetPoint("TOPRIGHT", -28, base)
	axis:SetColorTexture(1, 1, 1, 0.25)

	local function text(y, font, heading)
		local yy = y
		if heading then
			local hd = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			hd:SetPoint("TOPLEFT", 14, y)
			hd:SetText(heading)
			f.lastHead = hd
			yy = y - 18
		end
		local fs = f:CreateFontString(nil, "OVERLAY", font)
		fs:SetPoint("TOPLEFT", 14, yy)
		fs:SetPoint("RIGHT", -14, 0)
		fs:SetJustifyH("LEFT")
		fs:SetJustifyV("TOP")
		return fs
	end
	f.total = text(base - 18, "GameFontHighlightSmall")
	f.legend = text(base - 31, "GameFontHighlightSmall")
	-- the week grid, under the same columns of hours
	local gridTop = base - 44
	text(gridTop, "GameFontHighlightSmall", L["When to open: by day and hour"])
	gridTop = gridTop - 20
	f.cells, f.dayHit, f.dayPeak, f.dayName, f.dayBand = {}, {}, {}, {}, {}
	for w = 1, 7 do
		local y = gridTop - (w - 1) * CELL_H
		local name = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		name:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y)
		name:SetText(L[DAYS[w]])
		f.dayName[w] = name
		local band = f:CreateTexture(nil, "BACKGROUND")
		band:SetSize(W - 20, CELL_H)
		band:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y + 1)
		band:SetColorTexture(1, 1, 1, 0.1)
		band:Hide()
		f.dayBand[w] = band
		f.cells[w] = {}
		for h = 0, 23 do
			local cell = f:CreateTexture(nil, "ARTWORK")
			cell:SetSize(BAR_W, CELL_H - 2)
			cell:SetPoint("TOPLEFT", f, "TOPLEFT", left + h * (BAR_W + 2), y)
			f.cells[w][h] = cell
		end
		local peak = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		peak:SetPoint("TOPLEFT", f, "TOPLEFT", left + 24 * (BAR_W + 2) + 1, y)
		f.dayPeak[w] = peak
		local hit = CreateFrame("Frame", nil, f)
		hit:SetSize(left - 14 + 24 * (BAR_W + 2), CELL_H)
		hit:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y)
		hit:EnableMouse(true)
		hit:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(self.tipTitle or "")
			GameTooltip:AddLine(L["Click a day to see its hours as bars above. Click it again for all days."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
		hit:SetScript("OnMouseUp", function() P.Day(oneDay ~= w and w or nil) end)
		f.dayHit[w] = hit
	end
	local y = gridTop - 7 * CELL_H - 6
	f.best = text(y, "GameFontHighlightSmall")
	y = y - 16
	f.invites = text(y, "GameFontHighlightSmall")
	-- asked most, in two columns: green for what you have, red for what you turn away
	y = y - 24
	local half = (W - 28) / 2
	local function column(x, heading, r, g, b)
		local hd = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		hd:SetPoint("TOPLEFT", x, y)
		hd:SetWidth(half - 6)
		hd:SetJustifyH("LEFT")
		hd:SetWordWrap(false)
		hd:SetText(heading)
		hd:SetTextColor(r, g, b)
		local rows = {}
		for i = 1, LIST do
			local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			fs:SetPoint("TOPLEFT", x, y - 18 - (i - 1) * 13)
			fs:SetWidth(half - 6)
			fs:SetJustifyH("LEFT")
			fs:SetWordWrap(false)
			rows[i] = fs
		end
		return rows
	end
	f.have = column(14, L["Asked most, you have it"], 0.37, 0.83, 0.44)
	f.lack = column(14 + half, L["Asked most, you don't have it"], 1, 0.42, 0.39)
	y = y - 18 - LIST * 13 - 10
	f.pooled = text(y, "GameFontHighlightSmall", " ")
	f.pooledHead = f.lastHead
	f.sellers = text(y - 54, "GameFontHighlightSmall", L["Other sellers, last 15 minutes"])
	f:SetScript("OnShow", paint)
	f:Hide()
end

function P.Toggle()
	if not frame then build() end
	if frame:IsShown() then frame:Hide() else
		frame:Show()
		if frame.Raise then frame:Raise() end -- opened from the main window: in front of it
		paint()
	end
end
-- The bars show one day of the week (1 Monday to 7), or all of them (nil).
function P.Day(w)
	oneDay = tonumber(w)
	if frame then paint() end
	return oneDay
end
function P.Shown() return frame ~= nil and frame:IsShown() and true or false end
ns.Listen("DEMAND_CHANGED", function() if P.Shown() then paint() end end)
ns.Listen("WATCH_CHANGED", function() if P.Shown() then paint() end end)

SLASH_BFFMARKET1 = "/bffmarket"
SlashCmdList = SlashCmdList or {}
SlashCmdList["BFFMARKET"] = function() if ns.off then SlashCmdList["BFF"]("") else P.Toggle() end end
