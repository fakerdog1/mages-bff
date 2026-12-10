-- The market panel: when people ask (requests per hour of the day over the last 30 days, as bars), what they ask
-- for most, and which other sellers are advertising right now. Opened with BFF.DemandPanel.Toggle() or /bffmarket.
local ADDON, ns = ...
local L = ns.L
ns.AddStrings("frFR", {
	["Market"] = "Marché",
	["Requests by hour of the day"] = "Demandes par heure de la journée",
	["Everything"] = "Tout",
	["%d requests over %d days. Busiest hour: %dh (%d)."] = "%d demandes sur %d jours. Heure la plus chargée : %dh (%d).",
	["No request counted yet. Leave the shop listening and come back."] = "Aucune demande comptée pour l'instant. Laissez la boutique à l'écoute et revenez.",
	["Asked most"] = "Le plus demandé",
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

local W, H, BAR_W, BAR_H = 420, 440, 14, 110
local frame
local shown -- service filter, nil = everything

local function titleOf(service)
	local s = ns.Watch and ns.Watch.services[service]
	return s and L[s.title] or service
end
-- "Stormwind", an enchant's name, or the raw item code: asked from the module that sells the service.
local function itemLabel(row)
	if not row.item then return titleOf(row.service) end
	for _, m in ipairs(ns.ActiveModules()) do
		if m.short then
			local ok, _, label = pcall(m.short, { service = row.service, item = row.item, module = m.id }, ns.Lang())
			if ok and type(label) == "string" and label ~= "" and label ~= row.service then return label end
		end
	end
	return titleOf(row.service) .. " " .. row.item
end

local function paint()
	if not frame then return end
	local D = ns.Demand
	local hours, max, total = D.ByHour(shown)
	local best = 0
	for h = 0, 23 do
		if hours[h] > hours[best] then best = h end
		local bar = frame.bars[h]
		bar:SetHeight(math.max(1, (max > 0 and hours[h] / max or 0) * BAR_H))
		bar:SetColorTexture(1, 0.82, 0, hours[h] > 0 and (h == best and 1 or 0.6) or 0.15)
		frame.hit[h].tipTitle = L["%dh to %dh: %d requests"]:format(h, (h + 1) % 24, hours[h])
	end
	frame.pick:SetText(L["Showing: %s"]:format(shown and titleOf(shown) or L["Everything"]))
	if total == 0 then
		frame.total:SetText(L["No request counted yet. Leave the shop listening and come back."])
	else
		frame.total:SetText(L["%d requests over %d days. Busiest hour: %dh (%d)."]:format(total, D.Days(), best, hours[best]))
	end
	local top = {}
	for _, row in ipairs(D.Top(6, shown)) do top[#top + 1] = itemLabel(row) .. " |cff999999" .. row.count .. "|r" end
	frame.top:SetText(table.concat(top, "    "))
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

	local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	head:SetPoint("TOPLEFT", 14, -40)
	head:SetText(L["Requests by hour of the day"])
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

	f.bars, f.hit = {}, {}
	local left, base = 20, -(60 + BAR_H)
	for h = 0, 23 do
		local x = left + h * (BAR_W + 2)
		local bar = f:CreateTexture(nil, "ARTWORK")
		bar:SetWidth(BAR_W)
		bar:SetPoint("BOTTOMLEFT", f, "TOPLEFT", x, base)
		f.bars[h] = bar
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
	axis:SetPoint("TOPRIGHT", -18, base)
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
	f.total = text(base - 20, "GameFontHighlightSmall")
	f.top = text(base - 42, "GameFontHighlightSmall", L["Asked most"])
	f.pooled = text(base - 96, "GameFontHighlightSmall", " ")
	f.pooledHead = f.lastHead
	f.sellers = text(base - 150, "GameFontHighlightSmall", L["Other sellers, last 15 minutes"])
	f:SetScript("OnShow", paint)
	f:Hide()
end

function P.Toggle()
	if not frame then build() end
	if frame:IsShown() then frame:Hide() else frame:Show() paint() end
end
function P.Shown() return frame ~= nil and frame:IsShown() and true or false end
ns.Listen("DEMAND_CHANGED", function() if P.Shown() then paint() end end)
ns.Listen("WATCH_CHANGED", function() if P.Shown() then paint() end end)

SLASH_BFFMARKET1 = "/bffmarket"
SlashCmdList = SlashCmdList or {}
SlashCmdList["BFFMARKET"] = function() if ns.off then SlashCmdList["BFF"]("") else P.Toggle() end end
