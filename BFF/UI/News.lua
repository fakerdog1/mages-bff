-- What's new: opens once after an update (the version in the .toc against db.seenVersion), a short list of
-- changes, and a tick to never show it again. /bff news opens it by hand.
local ADDON, ns = ...
local L = ns.L
local N = {}
ns.News = N

-- Newest first. A few short lines per version; the texts are fetched when the window opens.
N.CHANGES = {
	{ "0.4.0", {
		"Earnings has a new view, Business analysis: income, costs, profit and margin for the last 7, 30 or 120 days, with a profit and loss graph day by day.",
		"It also lists the profit of each service, your best sellers, the best weekdays and hours, returning customers and what unpaid orders cost you.",
		"Profit per hour with the shop open is counted from this version on.",
	} },
	{ "0.3.4", {
		"Inside a dungeon or raid, group chat that the game keeps unreadable no longer raises an error.",
	} },
	{ "0.3.3", {
		"Another seller's advert, such as 'portals to IF and SW - tip what you can', is no longer listed as a request.",
	} },
	{ "0.3.2", {
		"A new Adverts tab: build each advert from a few choices, keep several, and mark which ones are active. 'Button for my bars' makes a macro.",
		"Prices by place: a Low, Normal or High level in a major city and outside it (Settings, under your prices).",
		"The shop can open when you walk into a major city and close when you leave. Both are off until ticked.",
		"A shop OPEN/CLOSED button stays on screen. Chat windows stack down the right side.",
		"A shared portal is opened straight away and paid afterwards. Collecting first is a tick in Settings > Automation.",
		"A customer who already has an order is not sent the general offer again; a counter-offer such as 'can i do 30s' is left for you to answer.",
		"Inside a dungeon or raid, group chat no longer creates requests.",
	} },
	{ "0.3.0", {
		"Each character has its own setup: what it sells, its prices and how much the addon does alone. Customers and earnings stay shared.",
		"Settings are sorted in short sections, with a search box. A gear on a tab opens its section.",
		"Stations: save a setup such as 'Portal stand' and bring it back in one click.",
		"A first-run setup in three steps. /bff setup shows it again.",
		"/bff log shows what the addon did: invites, whispers, group chat, trades.",
		"Look: accent colour, window size, opacity, locked position. The window can hide in combat.",
		"Share a setup: export your prices and messages as a text, import a friend's.",
		"The interface language can be chosen in Settings > Language.",
	} },
}

function N.Version()
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if get then
		local ok, v = pcall(get, ADDON, "Version")
		if ok and type(v) == "string" and v ~= "" then return v end
	end
	return ns.VERSION
end
-- True when this version has not been seen yet and the player did not ask to never see the window.
function N.Due()
	local db = ns.db
	return not db.newsOff and db.seenVersion ~= nil and db.seenVersion ~= N.Version()
end
function N.Seen() ns.db.seenVersion = N.Version() end

local frame
local function build()
	local f = CreateFrame("Frame", "BFFNews", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(640, 460)
	f:SetPoint("CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	f.bffTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.bffTitle:SetPoint("TOP", 0, -18)
	-- the list scrolls (wheel or bar) when it is longer than the window
	local scroll = CreateFrame("ScrollFrame", "BFFNewsScroll", f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 20, -48)
	scroll:SetPoint("BOTTOMRIGHT", -40, 48)
	local body = CreateFrame("Frame", nil, scroll)
	body:SetSize(576, 10)
	if scroll.SetScrollChild then scroll:SetScrollChild(body) end
	f.scroll, f.body = scroll, body
	f.text = body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.text:SetPoint("TOPLEFT", 4, -2)
	f.text:SetWidth(568)
	if f.text.SetWordWrap then f.text:SetWordWrap(true) end
	f.text:SetJustifyH("LEFT")
	f.text:SetJustifyV("TOP")
	f.text:SetSpacing(4)
	f.never = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	f.never:SetSize(24, 24)
	f.never:SetPoint("BOTTOMLEFT", 18, 14)
	f.never:SetScript("OnClick", function(self) ns.db.newsOff = self:GetChecked() and true or nil end)
	local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", f.never, "RIGHT", 2, 0)
	label:SetText(L["Do not show this again after updates"])
	f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.ok:SetSize(110, 22)
	f.ok:SetPoint("BOTTOMRIGHT", -18, 16)
	f.ok:SetText(L["Got it"])
	f.ok:SetScript("OnClick", function() f:Hide() end)
	f:SetScript("OnHide", N.Seen)
	if UISpecialFrames then table.insert(UISpecialFrames, "BFFNews") end
	if ns.Look then ns.Look.Apply(f) end
	frame = f
end

function N.Open()
	if not frame then build() end
	local lines = {}
	for _, v in ipairs(N.CHANGES) do
		lines[#lines + 1] = "|cffffd100" .. v[1] .. "|r"
		for _, c in ipairs(v[2]) do lines[#lines + 1] = "  -  " .. L[c] end
		lines[#lines + 1] = ""
	end
	frame.bffTitle:SetText(L["BFF %s: what's new"]:format(N.Version()))
	frame.text:SetText(table.concat(lines, "\n"))
	local h = frame.text.GetStringHeight and frame.text:GetStringHeight() or 0
	if not h or h < 20 then h = #lines * 18 end
	frame.body:SetHeight(h + 8)
	if frame.scroll.SetVerticalScroll then frame.scroll:SetVerticalScroll(0) end
	frame.never:SetChecked(ns.db.newsOff and true or false)
	frame:Show()
	N.Seen()
end

ns.Listen("READY", function()
	local db = ns.db
	-- a fresh install has nothing "new" to read: it gets the first-run setup instead
	if db.seenVersion == nil and db.ui.style == nil and not db.setupDone then N.Seen() return end
	if db.seenVersion == nil then db.seenVersion = "0" end -- an install from before this window existed
	if not N.Due() then
		if db.newsOff then N.Seen() end
		return
	end
	if C_Timer and C_Timer.After then C_Timer.After(6, function() if N.Due() then N.Open() end end) else N.Open() end
end)

ns.AddStrings("frFR", {
	["Earnings has a new view, Business analysis: income, costs, profit and margin for the last 7, 30 or 120 days, with a profit and loss graph day by day."] = "Les Recettes ont une nouvelle vue, Analyse de l'activité : recettes, coûts, bénéfice et marge sur les 7, 30 ou 120 derniers jours, avec un graphique des bénéfices et pertes jour par jour.",
	["It also lists the profit of each service, your best sellers, the best weekdays and hours, returning customers and what unpaid orders cost you."] = "Elle liste aussi le bénéfice de chaque service, vos meilleures ventes, les meilleurs jours et heures, les clients revenus et ce que les commandes impayées vous ont coûté.",
	["Profit per hour with the shop open is counted from this version on."] = "Le bénéfice par heure d'ouverture de la boutique est compté à partir de cette version.",
	["Inside a dungeon or raid, group chat that the game keeps unreadable no longer raises an error."] = "Dans un donjon ou un raid, les messages de groupe que le jeu garde illisibles ne provoquent plus d'erreur.",
	["Another seller's advert, such as 'portals to IF and SW - tip what you can', is no longer listed as a request."] = "L'annonce d'un autre vendeur, comme « portals to IF and SW - tip what you can », n'est plus listée comme une demande.",
	["A new Adverts tab: build each advert from a few choices, keep several, and mark which ones are active. 'Button for my bars' makes a macro."] = "Un nouvel onglet Annonces : composez chaque annonce en quelques choix, gardez-en plusieurs et marquez celles qui sont actives. « Bouton pour mes barres » crée une macro.",
	["Prices by place: a Low, Normal or High level in a major city and outside it (Settings, under your prices)."] = "Prix selon le lieu : un niveau Bas, Normal ou Haut dans une capitale et hors d'une capitale (Réglages, sous vos prix).",
	["The shop can open when you walk into a major city and close when you leave. Both are off until ticked."] = "La boutique peut s'ouvrir quand vous entrez dans une capitale et se fermer quand vous la quittez. Les deux sont désactivés tant qu'ils ne sont pas cochés.",
	["A shop OPEN/CLOSED button stays on screen. Chat windows stack down the right side."] = "Un bouton boutique OUVERTE/FERMÉE reste à l'écran. Les fenêtres de discussion s'empilent sur le côté droit.",
	["A shared portal is opened straight away and paid afterwards. Collecting first is a tick in Settings > Automation."] = "Un portail partagé est ouvert tout de suite et payé ensuite. Encaisser d'abord est une case dans Réglages > Automatisation.",
	["A customer who already has an order is not sent the general offer again; a counter-offer such as 'can i do 30s' is left for you to answer."] = "Un client qui a déjà une commande ne reçoit plus l'offre générale ; une contre-proposition comme « can i do 30s » vous est laissée.",
	["Inside a dungeon or raid, group chat no longer creates requests."] = "Dans un donjon ou un raid, le chat de groupe ne crée plus de demandes.",
	["Do not show this again after updates"] = "Ne plus afficher après les mises à jour",
	["Got it"] = "Compris",
	["BFF %s: what's new"] = "BFF %s : les nouveautés",
	["Each character has its own setup: what it sells, its prices and how much the addon does alone. Customers and earnings stay shared."] = "Chaque personnage a sa propre configuration : ce qu'il vend, ses prix et ce que l'addon fait seul. Les clients et les gains restent communs.",
	["Settings are sorted in short sections, with a search box. A gear on a tab opens its section."] = "Les réglages sont rangés en sections courtes, avec une recherche. Un engrenage sur un onglet ouvre sa section.",
	["Stations: save a setup such as 'Portal stand' and bring it back in one click."] = "Postes : enregistrez une configuration comme « Stand de portails » et retrouvez-la en un clic.",
	["A first-run setup in three steps. /bff setup shows it again."] = "Une première configuration en trois étapes. /bff setup la rouvre.",
	["/bff log shows what the addon did: invites, whispers, group chat, trades."] = "/bff log montre ce que l'addon a fait : invitations, chuchotements, messages de groupe, échanges.",
	["Look: accent colour, window size, opacity, locked position. The window can hide in combat."] = "Apparence : couleur d'accent, taille, opacité, position verrouillée. La fenêtre peut se cacher en combat.",
	["Share a setup: export your prices and messages as a text, import a friend's."] = "Partager une configuration : exportez vos prix et messages en texte, importez ceux d'un ami.",
	["The interface language can be chosen in Settings > Language."] = "La langue de l'interface se choisit dans Réglages > Langue.",
})
