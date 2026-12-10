-- The small options panel of the mage extras: the bar, the vendor restock, find-me, the portal clock and the own
-- prices per city and per rank. Opened from the Mage tab (M.AddMageTabExtras puts the button there), by a right
-- click on the bar's grip, or with /magebff.
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["Portal bar and mage extras (show, hide, size, restock)"] = "Barre de portails et extras du mage (afficher, masquer, taille, réassort)",
	["Opens the mage options: the portal bar, rune restocking, find-me. Also /magebff."] = "Ouvre les options du mage : barre de portails, réassort de runes, me trouver. Aussi /magebff.",
	["Hide it while the shop is closed"] = "La masquer quand la boutique est fermée",
	["Mage's BFF: bar and extras"] = "Mage's BFF : barre et extras",
	["Bar and extras..."] = "Barre et extras...",
	["Action bar"] = "Barre d'actions",
	["Show the bar"] = "Afficher la barre",
	["Lock it in place"] = "La verrouiller",
	["Vertical"] = "Verticale",
	["Show spells I have not learned"] = "Montrer les sorts non appris",
	["Greyed, with the reason in the tooltip."] = "En gris, avec la raison dans l'infobulle.",
	["Rows"] = "Lignes",
	["Size"] = "Taille",
	["Vendor restock"] = "Réassort chez le marchand",
	["Buy runes when a vendor sells them"] = "Acheter des runes quand un marchand en vend",
	["When you open a vendor who sells them, runes are bought up to the counts below. Never more gold than the limit in one visit."] = "Quand vous ouvrez un marchand qui en vend, les runes sont achetées jusqu'aux quantités ci-dessous. Jamais plus d'or que la limite par visite.",
	["Runes of Portals to keep"] = "Runes des portails à garder",
	["Runes of Teleportation to keep"] = "Runes de téléportation à garder",
	["Gold limit per visit"] = "Limite d'or par visite",
	["Find me and portal clock"] = "Me trouver et minuteur de portail",
	["Find me"] = "Me trouver",
	["Marker"] = "Marque",
	["Add a map pin to the line"] = "Ajouter un repère de carte à la ligne",
	["When the game has map pins. Otherwise the coordinates are said."] = "Quand le jeu a des repères de carte. Sinon les coordonnées sont dites.",
	["Give my place to the invite whisper as {where}"] = "Donner ma position au message d'invitation avec {where}",
	["Fills the token {where} in your messages, for example \"(i'm in Ironforge, The Commons)\". Put {where} in the invite message in the Texts window (/bff texts). Off: the token stays empty."] = "Remplit le jeton {where} dans vos messages, par exemple « (je suis ici : Forgefer, Le Commun) ». Mettez {where} dans le message d'invitation, onglet Messages. Désactivé : le jeton reste vide.",
	["Your invite message has no {where} yet: add it in the Texts window (/bff texts)."] = "Votre message d'invitation n'a pas encore {where} : ajoutez-le dans la fenêtre Textes (/bff texts).",
	["Show the portal clock"] = "Afficher le minuteur de portail",
	["Tell me what the trainer has on level up"] = "Me dire ce que le maître propose à chaque niveau",
	["Own prices"] = "Prix particuliers",
	["Empty = the normal price of the service. Click a box to type a price in gold, silver and copper; 0 is free. Water and food: per stack, by rank."] = "Vide = le prix normal du service. Cliquez sur une case pour taper un prix en or, argent et cuivre ; 0 = gratuit. Eau et nourriture : par pile, selon le rang.",
	["Portals"] = "Portails", ["Water"] = "Eau", ["Food"] = "Nourriture",
	["star"] = "étoile", ["circle"] = "cercle", ["diamond"] = "losange", ["triangle"] = "triangle", ["moon"] = "lune",
	["square"] = "carré", ["cross"] = "croix", ["skull"] = "crâne", ["none"] = "aucune",
	["/magebff: options. /magebff bar: show or hide the bar. /magebff find: say where you are. /magebff restock: buy runes now (vendor open)."] = "/magebff : options. /magebff bar : afficher ou masquer la barre. /magebff find : dire où vous êtes. /magebff restock : acheter des runes maintenant (marchand ouvert).",
})

local panel, refreshers = nil, {}
local ICONS = { "star", "circle", "diamond", "triangle", "moon", "square", "cross", "skull" }

local function tip(widget, title, text)
	widget:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function label(parent, x, y, text, font)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	fs:SetPoint("TOPLEFT", x, y)
	fs:SetText(text)
	return fs
end

local function check(parent, x, y, text, get, set, tipText)
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetSize(24, 24)
	c:SetPoint("TOPLEFT", x, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
	fs:SetText(text)
	c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
	if tipText then tip(c, text, tipText) end
	refreshers[#refreshers + 1] = function() c:SetChecked(get() and true or false) end
	return c
end

-- A small text box. get() -> text shown; set(text) stores what was typed (on Enter or when the box is left).
local function box(parent, x, y, width, get, set)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	e:SetSize(width, 20)
	e:SetPoint("TOPLEFT", x, y)
	e:SetAutoFocus(false)
	local function show() e:SetText(get() or "") end
	local function store()
		set(e:GetText() or "")
		show()
	end
	e:SetScript("OnEnterPressed", function(self) store() self:ClearFocus() end)
	e:SetScript("OnEditFocusLost", store)
	e:SetScript("OnEscapePressed", function(self) show() self:ClearFocus() end)
	refreshers[#refreshers + 1] = show
	return e
end

local function number(text, min, max)
	local n = tonumber((tostring(text):gsub("%s", "")))
	if not n then return nil end
	return math.max(min, math.min(max, math.floor(n)))
end

-- A price for one override: the amount with its coins; a click opens the gold, silver and copper fields.
-- Empty = no override, 0 = free.
local function priceBox(parent, x, y, width, service, key)
	local b = BFF.UI.MoneyButton(parent, width, function(copper) M.SetPriceOverride(service, key, copper) end)
	b:SetPoint("TOPLEFT", x, y - 1)
	refreshers[#refreshers + 1] = function() b:SetCopper(M.PriceTable()[service] and M.PriceTable()[service][key]) end
	return b
end

local function build()
	panel = CreateFrame("Frame", "BFFMageOptions", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	panel:SetSize(490, 630)
	panel:SetPoint("CENTER", 0, 20)
	panel:SetFrameStrata("DIALOG")
	if panel.SetBackdrop then
		panel:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
	panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BFFMageOptions" end
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -14)
	title:SetText(L["Mage's BFF: bar and extras"])
	local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -4, -4)

	local body = CreateFrame("Frame", nil, panel)
	body:SetPoint("TOPLEFT", 18, -40)
	body:SetPoint("BOTTOMRIGHT", -18, 14)
	local Bar, UI = M.Bar, BFF.UI
	local barCfg = Bar.Cfg

	-- the bar
	local y = UI.Section(body, L["Action bar"], 0)
	check(body, 0, y, L["Show the bar"], function() return barCfg().shown ~= false end, function(v) Bar.Set("shown", v) end)
	check(body, 150, y, L["Lock it in place"], function() return barCfg().locked end, function(v) Bar.Set("locked", v) end)
	check(body, 300, y, L["Vertical"], function() return barCfg().vertical end, function(v) Bar.Set("vertical", v) end)
	y = y - 26
	check(body, 0, y, L["Hide it while the shop is closed"], function() return barCfg().hideClosed == true end, function(v) Bar.Set("hideClosed", v) end)
	y = y - 26
	check(body, 0, y, L["Show spells I have not learned"], function() return barCfg().showUnknown end,
		function(v) Bar.Set("showUnknown", v) end, L["Greyed, with the reason in the tooltip."])
	local rows = UI.Dropdown(body, 100, L["Rows"], { { 1, "1" }, { 2, "2" }, { 3, "3" }, { 4, "4" } },
		function() return barCfg().rows end, function(v) Bar.Set("rows", v) end)
	rows:SetPoint("TOPLEFT", 232, y - 1)
	local sizes = {}
	for _, s in ipairs({ 0.6, 0.7, 0.8, 0.9, 1, 1.1, 1.25, 1.5, 1.75, 2 }) do sizes[#sizes + 1] = { s, math.floor(s * 100 + 0.5) .. "%" } end
	local scale = UI.Dropdown(body, 100, L["Size"], sizes, function() return barCfg().scale end, function(v) Bar.Set("scale", v) end)
	scale:SetPoint("TOPLEFT", 334, y - 1)
	refreshers[#refreshers + 1] = function() rows.Update() scale.Update() end

	-- restock
	local rs = M.RestockCfg
	y = UI.Section(body, L["Vendor restock"], y - 36)
	check(body, 0, y, L["Buy runes when a vendor sells them"], function() return rs().on end, function(v) rs().on = v end,
		L["When you open a vendor who sells them, runes are bought up to the counts below. Never more gold than the limit in one visit."])
	y = y - 28
	label(body, 4, y - 4, L["Runes of Portals to keep"])
	box(body, 250, y, 44, function() return tostring(rs().portals or 0) end, function(t) rs().portals = number(t, 0, 200) or rs().portals end)
	y = y - 24
	label(body, 4, y - 4, L["Runes of Teleportation to keep"])
	box(body, 250, y, 44, function() return tostring(rs().teleports or 0) end, function(t) rs().teleports = number(t, 0, 200) or rs().teleports end)
	y = y - 24
	label(body, 4, y - 4, L["Gold limit per visit"])
	local cap
	cap = UI.MoneyBox(body, function(copper)
		if copper then rs().cap = math.max(0, math.min(copper, 100 * 10000)) end
		cap:SetCopper(rs().cap or 0)
	end)
	cap:SetPoint("TOPLEFT", 250, y)
	refreshers[#refreshers + 1] = function() cap:SetCopper(rs().cap or 0) end

	-- find me, clock, reminder
	local fm = M.FindMeCfg
	y = UI.Section(body, L["Find me and portal clock"], y - 34)
	local choices = {}
	for i, name in ipairs(ICONS) do
		choices[i] = { i, "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i .. ":14|t " .. L[name] }
	end
	choices[#choices + 1] = { 0, L["none"] }
	local icon = UI.Dropdown(body, 150, L["Marker"], choices, function() return fm().icon end, function(v) fm().icon = v end)
	icon:SetPoint("TOPLEFT", 2, y - 1)
	refreshers[#refreshers + 1] = icon.Update
	local say = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
	say:SetSize(110, 22)
	say:SetPoint("TOPLEFT", 160, y - 1)
	say:SetText(L["Find me"])
	say:SetScript("OnClick", function() M.FindMe() end)
	tip(say, L["Find me"], L["Tells the party where you stand. The raid icon over your head is set by the Find button of the portal bar or by the Find me key: the game allows it only from those."])
	y = y - 26
	check(body, 0, y, L["Add a map pin to the line"], function() return fm().pin ~= false end, function(v) fm().pin = v end,
		L["When the game has map pins. Otherwise the coordinates are said."])
	y = y - 24
	check(body, 0, y, L["Give my place to the invite whisper as {where}"], function() return fm().invite end, function(v)
		fm().invite = v
		if v and not (BFF.Msg("invite", BFF.Lang()) or ""):find("{where}", 1, true) then
			BFF.Print(L["Your invite message has no {where} yet: add it in the Texts window (/bff texts)."])
		end
	end, L["Fills the token {where} in your messages, for example \"(i'm in Ironforge, The Commons)\". Put {where} in the invite message in the Texts window (/bff texts). Off: the token stays empty."])
	y = y - 24
	local function mage() return M.Saved("bar", M.BAR_DEFAULTS) and BFF.db.mage end
	check(body, 0, y, L["Show the portal clock"], function() return not mage().clockOff end, function(v) mage().clockOff = not v end)
	y = y - 24
	check(body, 0, y, L["Tell me what the trainer has on level up"], function() return mage().trainerReminder ~= false end,
		function(v) mage().trainerReminder = v end)

	-- own prices
	y = UI.Section(body, L["Own prices"], y - 34)
	local note = label(body, 2, y, L["Empty = the normal price of the service. Click a box to type a price in gold, silver and copper; 0 is free. Water and food: per stack, by rank."], "GameFontDisableSmall")
	note:SetPoint("RIGHT", 0, 0)
	note:SetJustifyH("LEFT")
	y = y - 30
	local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
	label(body, 2, y - 4, L["Portals"])
	local x = 78
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		if d.portal and (not d.faction or not faction or d.faction == faction) then
			local fs = label(body, x, y - 4, d.short, "GameFontHighlightSmall")
			tip(priceBox(body, x + 34, y, 58, "portal", code), L["Portal: %s"]:format(M.destName(code, BFF.Lang())))
			x = x + 34 + 58 + 14
			if fs.SetWidth then fs:SetWidth(32) end
		end
	end
	for _, kind in ipairs({ "water", "food" }) do
		y = y - 40
		label(body, 2, y - 4, kind == "water" and L["Water"] or L["Food"])
		for rank = 1, #M.CONJURE_WATER do
			local bx = 78 + (rank - 1) * 51
			local head = label(body, bx, y + 11, L["rank %d"]:format(rank), "GameFontDisableSmall")
			if head.SetWidth then head:SetWidth(48) end
			priceBox(body, bx + 1, y, 47, kind, rank)
		end
	end
	panel:SetScript("OnShow", function()
		for _, fn in ipairs(refreshers) do fn() end
	end)
end

function M.OpenOptions()
	if not BFF.db then return end
	if not panel then
		build()
		panel:Hide()
	end
	if panel:IsShown() then panel:Hide() return end
	panel:Show()
	for _, fn in ipairs(refreshers) do fn() end
end

-- ---------------------------------------------------------------------------------------------
-- For the Mage tab: a "Next to learn" block and the buttons to the extras, built in `parent` at height y.
-- Returns the y below it and the function that refreshes it. Module.lua calls it from buildPage (see Hooks.lua for
-- what happens while it does not).
function M.AddMageTabExtras(parent, y)
	M.tabExtras = true
	y = BFF.UI.Section(parent, L["Next to learn"], y)
	local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("TOPLEFT", 4, y)
	text:SetPoint("RIGHT", -4, 0)
	text:SetJustifyH("LEFT")
	text:SetJustifyV("TOP")
	local LINES = 4
	y = y - LINES * 15 - 8
	local open = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	open:SetSize(150, 22)
	open:SetPoint("TOPLEFT", 4, y)
	open:SetText(L["Bar and extras..."])
	open:SetScript("OnClick", function() M.OpenOptions() end)
	local find = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	find:SetSize(110, 22)
	find:SetPoint("LEFT", open, "RIGHT", 8, 0)
	find:SetText(L["Find me"])
	find:SetScript("OnClick", function() M.FindMe() end)
	tip(find, L["Find me"], L["Tells the party where you stand. The raid icon over your head is set by the Find button of the portal bar or by the Find me key: the game allows it only from those."])
	local function refresh()
		local lines, entries = M.NextUnlocks(nil, LINES)
		for i, e in ipairs(entries) do
			if e.now then lines[i] = "|cff40e659" .. lines[i] .. "|r" end
		end
		text:SetText(#lines > 0 and table.concat(lines, "\n") or ("|cff999999" .. L["Nothing left to learn here."] .. "|r"))
	end
	M.RefreshTabExtras = refresh
	return y - 26, refresh
end

SLASH_BFFMAGE1, SLASH_BFFMAGE2 = "/magebff", "/mbff"
SlashCmdList["BFFMAGE"] = function(input)
	if BFF.off then SlashCmdList["BFF"]("") return end -- switched off on this character
	local cmd = tostring(input or ""):lower():match("^%s*(%S*)") or ""
	if cmd == "bar" then M.Bar.Toggle()
	elseif cmd == "find" then M.FindMe()
	elseif cmd == "restock" then M.Restock(true)
	elseif cmd == "help" then BFF.Print(L["/magebff: options. /magebff bar: show or hide the bar. /magebff find: say where you are. /magebff restock: buy runes now (vendor open)."])
	else M.OpenOptions() end
end
