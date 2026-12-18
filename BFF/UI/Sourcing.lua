-- A personal view of Trade. The only contact action opens an empty whisper.
local ADDON, ns = ...
local S, L = ns.Sourcing, ns.L
local P = {}
ns.SourcingPanel = P
ns.AddStrings("frFR", {
	["Material deals"] = "Offres de composants",
	["Better than AH"] = "Mieux que l’HV",
	["No better offers with a known unit price and Auctionator price. Untick Better than AH to see all matches."] =
		"Aucun meilleur prix avec un prix unitaire et un relevé Auctionator. Décochez Mieux que l’HV pour voir toutes les offres.",
	["Trade matches"] = "Offres du commerce", ["Stock targets"] = "Stock souhaité",
	["Need %d"] = "Manque %d", ["Spare %d"] = "Surplus %d",
	["Buy from %s"] = "Acheter à %s", ["Sell to %s"] = "Vendre à %s",
	["%dm ago"] = "Il y a %d min", ["Just now"] = "À l’instant",
	["Qty unknown"] = "Qté inconnue", ["Ask for price"] = "Prix à demander",
	["Each %s"] = "Unité %s", ["AH %s"] = "HV %s",
	["vs AH for %d"] = "vs HV pour %d", ["vs AH each"] = "vs HV par unité",
	["Match alerts"] = "Alertes locales", ["Watch Trade"] = "Suivre Commerce",
	["Last 15 minutes. AH prices are from Auctionator’s last scan, before fees."] = "15 dernières minutes. Prix HV au dernier relevé Auctionator, hors frais.",
	["No matches yet. Set a stock target or carry extra materials to find buyers."] = "Aucune offre. Fixez un objectif de stock ou gardez des composants en trop pour trouver des acheteurs.",
	["Enable Trade in Settings > Listening to see matches."] = "Activez Commerce dans Réglages > Écoute pour voir les offres.",
	["Paused. Enable Watch Trade to start collecting new matches."] = "En pause. Activez Suivre Commerce pour recevoir de nouvelles offres.",
	["Shift-click a material or enter its item ID"] = "Maj-clic sur un composant ou entrez son identifiant",
	["Keep"] = "Garder", ["Set target"] = "Définir", ["Edit"] = "Modifier",
	["Set a quantity from 0 to 99,999 and a valid item."] = "Choisissez un objet valide et une quantité de 0 à 99 999.",
	["Keep the larger of your target and shopping list after orders. Set 0 to clear a target."] = "Après les commandes, gardez le plus élevé entre objectif et liste d’achats. 0 efface l’objectif.",
	["Bags %s   ·   Customer stock %d   ·   Orders %d   ·   Shopping list %d   ·   Keep %d"] =
		"Sacs %s   ·   Clients %d   ·   Commandes %d   ·   Liste %d   ·   Garder %d",
	["Add a target above. Your enchanting shopping list and active orders also appear here."] =
		"Ajoutez un objectif. Votre liste d’achats d’enchantement et vos commandes en cours apparaissent aussi ici.",
	["On target"] = "Objectif atteint", ["Unknown stock"] = "Stock inconnu",
	["Whisper %s"] = "Chuchoter à %s",
})
local f, stockView, page, elapsed = nil, false, 1, 0
local SIZE = 5
local function money(n) return ns.Pricing.money(n, ns.Lang()) end
local function balance(n)
	if not n then return L["Unknown stock"] end
	if n == 0 then return L["On target"] end
	if n < 0 then return "|cffffce60" .. L["Need %d"]:format(-n) .. "|r" end
	return "|cff70e6ad" .. L["Spare %d"]:format(n) .. "|r"
end
local function deal(row, entry)
	local p = entry.post
	local minutes = math.floor((GetTime() - p.at) / 60)
	local age = minutes > 0 and L["%dm ago"]:format(minutes) or L["Just now"]
	local who = (p.side == "seller" and L["Buy from %s"] or L["Sell to %s"]):format(ns.ShortName(p.sender))
	row.heading:SetText(who .. "   ·   " .. age)
	local details = { p.qty and ("×" .. p.qty) or L["Qty unknown"],
		p.price and L["Each %s"]:format(money(p.price)) or L["Ask for price"] }
	if entry.ah then details[#details + 1] = L["AH %s"]:format(money(entry.ah)) end
	if entry.delta then
		local value = entry.total or entry.delta
		local label = entry.total and L["vs AH for %d"]:format(entry.qty) or L["vs AH each"]
		local diff = (value < 0 and "|cffff9180−" or "|cff70e6ad+") .. money(math.abs(value)) .. "|r"
		details[#details + 1] = diff .. " " .. label
	end
	row.detail:SetText(table.concat(details, "   ·   "))
	row.balance:SetText(balance(entry.balance))
	row.action:SetText(L["Whisper"])
end
local function target(row, entry)
	local n, have = S.Balance(entry)
	row.heading:SetText("#" .. entry.id)
	row.detail:SetText(L["Bags %s   ·   Customer stock %d   ·   Orders %d   ·   Shopping list %d   ·   Keep %d"]
		:format(have or "?", entry.held, entry.orders, entry.shopping, entry.keep))
	row.balance:SetText(balance(n))
	row.action:SetText(L["Edit"])
end
local function paint()
	if not f or not f:IsShown() then return end
	local list, empty
	if stockView then
		list = {}
		for _, row in pairs(S.Stock()) do list[#list + 1] = row end
		table.sort(list, function(a,b) return a.name < b.name end)
		empty = L["Add a target above. Your enchanting shopping list and active orders also appear here."]
	else
		list = S.Matches()
		if not ns.db.listen.trade then empty = L["Enable Trade in Settings > Listening to see matches."]
		elseif not S.Enabled() then empty = L["Paused. Enable Watch Trade to start collecting new matches."]
		elseif S.BetterOnly() then empty = L["No better offers with a known unit price and Auctionator price. Untick Better than AH to see all matches."]
		else empty = L["No matches yet. Set a stock target or carry extra materials to find buyers."] end
		f.watch:SetChecked(S.Enabled())
		f.watch:SetEnabled(ns.db.listen.trade == true)
		f.better:SetChecked(S.BetterOnly())
		f.alerts:SetChecked(S.Alerts())
		f.alerts:SetEnabled(S.Enabled() == true)
	end
	f.empty:SetText(#list == 0 and empty or "")
	local pages = math.max(1, math.ceil(#list / SIZE))
	page = math.min(pages, math.max(1, page))
	f.counter:SetText(("%d / %d"):format(page, pages))
	f.prev:SetEnabled(page > 1)
	f.next:SetEnabled(page < pages)
	for i, row in ipairs(f.rows) do
		local entry = list[(page - 1) * SIZE + i]
		row.entry = entry
		row:SetShown(entry ~= nil)
		if entry then
			row.item:SetText(entry.name)
			if stockView then target(row, entry) else deal(row, entry) end
		end
	end
end
local function view(on)
	f.item:ClearFocus()
	f.qty:ClearFocus()
	stockView, page = on, 1
	f.controls:SetShown(not on)
	f.targets:SetShown(on)
	f.deals:SetEnabled(on)
	f.stock:SetEnabled(not on)
	f.hint:SetText(on and L["Keep the larger of your target and shopping list after orders. Set 0 to clear a target."]
		or L["Last 15 minutes. AH prices are from Auctionator’s last scan, before fees."])
	paint()
end
local function edit(id)
	f.item:SetText(tostring(id))
	f.qty:SetText(tostring(S.Target(id)))
	f.qty:SetFocus()
	f.qty:HighlightText()
end
local function save()
	local input = f.item:GetText()
	local id = tonumber(input:match("item:(%d+)") or input:match("^%s*#?(%d+)%s*$"))
	local n = tonumber(f.qty:GetText())
	if not n or not S.Target(id, n) then
		ns.Print(L["Set a quantity from 0 to 99,999 and a valid item."])
		return
	end
	f.item:SetText("")
	f.qty:SetText("")
	f.item:ClearFocus()
	f.qty:ClearFocus()
	paint()
end
local function button(parent, text, x, y, w, click)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 23)
	b:SetPoint("TOPLEFT", x, -y)
	b:SetText(text)
	b:SetScript("OnClick", click)
	return b
end
local function label(parent, x, y, w, font)
	local text = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	text:SetPoint("TOPLEFT", x, -y)
	text:SetWidth(w)
	text:SetJustifyH("LEFT")
	text:SetWordWrap(false)
	return text
end
local function check(x, title, change)
	local b = CreateFrame("CheckButton", nil, f.controls, "UICheckButtonTemplate")
	b:SetPoint("TOPLEFT", x, -3)
	b:SetSize(25, 25)
	label(f.controls, x+27, 9, 146, "GameFontHighlight"):SetText(title)
	b:SetScript("OnClick", function(self) change(self:GetChecked()) paint() end)
	return b
end
local function input(x, w)
	local box = CreateFrame("EditBox", nil, f.targets, "InputBoxTemplate")
	box:SetPoint("TOPLEFT", x, -20)
	box:SetSize(w, 22)
	box:SetAutoFocus(false)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	box:SetScript("OnEnterPressed", save)
	return box
end
local function act(row)
	local entry = row.entry
	if not entry then return end
	if entry.post then
		if not S.Enabled() or GetTime() - entry.post.at >= S.lifetime then paint() return end
		local name = entry.post.sender
		if ChatFrame_SendTell then ChatFrame_SendTell(name)
		elseif ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. name .. " ")
		else ns.Print(L["Whisper %s"]:format(name)) end
	else edit(entry.id) end
end
local function makeRow(i)
	local r = CreateFrame("Frame", nil, f)
	r:SetPoint("TOPLEFT", 14, -119 - (i-1)*63)
	r:SetSize(552, 60)
	local bg = r:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.18, 0.21, 0.25, i%2 == 1 and 0.53 or 0.24)
	r.item = label(r, 10, 6, 335, "GameFontNormal")
	r.heading = label(r, 10, 25, 420)
	r.detail = label(r, 10, 42, 531)
	r.balance = label(r, 347, 6, 106, "GameFontHighlight")
	r.action = button(r, "", 454, 9, 90, function() act(r) end)
	return r
end
local function build()
	f = CreateFrame("Frame", "BFFMaterialDeals", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(580, 496)
	f:SetPoint("CENTER")
	f:SetClampedToScreen(true)
	f:SetFrameStrata("HIGH")
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) if not ns.Look.Locked() then self:StartMoving() end end)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	ns.Look.Apply(f)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			edgeSize = 16, insets = { left=4, right=4, top=4, bottom=4 } })
		f:SetBackdropColor(0.06, 0.05, 0.04, 1)
	end
	if UISpecialFrames then UISpecialFrames[#UISpecialFrames+1] = "BFFMaterialDeals" end
	CreateFrame("Button", nil, f, "UIPanelCloseButton"):SetPoint("TOPRIGHT")
	label(f, 16, 13, 410, "GameFontNormalLarge"):SetText(L["Material deals"])
	f.deals = button(f, L["Trade matches"], 16, 38, 170, function() view(false) end)
	f.stock = button(f, L["Stock targets"], 190, 38, 160, function() view(true) end)
	f.controls = CreateFrame("Frame", nil, f)
	f.targets = CreateFrame("Frame", nil, f)
	for _, p in ipairs({ f.controls, f.targets }) do
		p:SetPoint("TOPLEFT", 16, -68)
		p:SetSize(548, 46)
	end
	f.watch = check(0, L["Watch Trade"], function(on) S.Pause(not on) end)
	f.alerts = check(188, L["Match alerts"], S.SetAlerts)
	f.better = check(373, L["Better than AH"], S.SetBetterOnly)
	label(f.targets, 4, 2, 315):SetText(L["Shift-click a material or enter its item ID"])
	label(f.targets, 334, 2, 85):SetText(L["Keep"])
	f.item, f.qty = input(8, 306), input(338, 65)
	f.qty:SetNumeric(true)
	f.qty:SetMaxLetters(5)
	f.save = button(f.targets, L["Set target"], 422, 20, 118, save)
	f.empty = label(f, 52, 220, 475, "GameFontHighlight")
	f.empty:SetWordWrap(true)
	f.empty:SetJustifyH("CENTER")
	f.rows = {}
	for i = 1, SIZE do f.rows[i] = makeRow(i) end
	f.prev = button(f, "<", 230, 437, 32, function() page = page - 1 paint() end)
	f.next = button(f, ">", 318, 437, 32, function() page = page + 1 paint() end)
	f.counter = label(f, 262, 443, 56)
	f.counter:SetJustifyH("CENTER")
	f.hint = label(f, 14, 467, 552)
	f.hint:SetJustifyH("CENTER")
	f:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed >= 2 then elapsed = 0 paint() end
	end)
	f:Hide()
end
function P.TakeLink(link)
	if not (f and f:IsShown() and stockView) or type(link) ~= "string" then return false end
	if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then return false end
	local id = tonumber(link:match("|Hitem:(%d+)"))
	if not id then return false end
	edit(id)
	return true
end
function P.Toggle()
	if not f then build() end
	if f:IsShown() then f:Hide() else
		f:Show()
		if f.Raise then f:Raise() end
		view(false)
	end
end
ns.Listen("SOURCING_CHANGED", paint)
