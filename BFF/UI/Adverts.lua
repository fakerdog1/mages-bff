-- The Adverts tab: up to 8 saved adverts, each with its channel. The Advertise button sends them in turn. Under
-- each one: how long it is once filled in (the game takes 255), and what it brought in (requests in the three
-- minutes after each send). At the top, what the other sellers are doing.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI
local A = ns.Advert
ns.AddStrings("frFR", {
	["What people will read next"] = "Ce que les gens liront ensuite", ["My adverts"] = "Mes annonces",
	["Keep several and they are sent one after another. Untick one to rest it. For one item, shift-click it (bags or profession window) while typing."] = "Gardez-en plusieurs : elles partent l'une après l'autre. Décochez-en une pour la mettre au repos. Pour un seul objet, Maj-cliquez dessus (sacs ou fenêtre de métier) pendant que vous écrivez.",
	["One of my items..."] = "Un de mes objets...", ["More..."] = "Suite...", ["Back to the start"] = "Retour au début",
	["Pick one thing you make (a sword, a bag, an enchant) and its link goes into the advert, for an advert about a single item. You can also shift-click any item or recipe while typing."] = "Choisissez une chose que vous fabriquez (une épée, un sac, un enchantement) : son lien va dans l'annonce, pour une annonce sur un seul objet. Vous pouvez aussi Maj-cliquer n'importe quel objet ou recette pendant que vous écrivez.",
	["+ New advert from an example"] = "+ Annonce à partir d'un exemple",
	["Click to add where you are typing:"] = "Cliquez pour ajouter là où vous écrivez :",
	["What I sell + prices"] = "Ce que je vends + prix", ["My Enchanting book"] = "Mon livre d'Enchantement", ["My starred enchants"] = "Mes enchantements étoilés", ["\"/w me\""] = "« /w moi »",
	["Everything this advert is about, with your prices. It follows what is switched on at the Desk."] = "Tout ce dont parle cette annonce, avec vos prix. Suit ce qui est activé au Comptoir.",
	["A link customers can click to browse your whole Enchanting book."] = "Un lien cliquable pour parcourir tout votre livre d'Enchantement.",
	["The enchants you starred on the Enchanting tab, as links."] = "Les enchantements étoilés dans l'onglet Enchantement, en liens.",
	["The usual ending: whisper me."] = "La fin habituelle : chuchotez-moi.",
	["%d adverts take turns"] = "%d annonces à tour de rôle",
	["Switch a service on at the Desk, or tick an advert below."] = "Activez un service au Comptoir, ou cochez une annonce ci-dessous.",
	["Another advert: type it here and press Enter, or start from an example"] = "Autre annonce : écrivez-la ici puis Entrée, ou partez d'un exemple",
	["What people will read"] = "Ce que les gens liront", ["How I advertise"] = "Ma façon d'annoncer",
	["Simple: one advert, written for me"] = "Simple : une annonce, écrite pour moi", ["My own adverts"] = "Mes propres annonces",
	["The words:"] = "Le texte :", ["Advertise:"] = "Annoncer :", ["Where:"] = "Où :",
	["{offer} becomes what you sell, with prices and your book link. Empty the box to get the standard words back."] = "{offer} devient ce que vous vendez, avec les prix et le lien de votre livre. Videz la case pour retrouver le texte standard.",
	["One advert for each of them, sent in turn (shorter lines)"] = "Une annonce pour chacun, à tour de rôle (lignes plus courtes)",
	["Each line is one advert, sent in turn. Tick = it is sent. 'About' = what {offer} is filled from; an advert about something you are not selling right now is skipped."] = "Chaque ligne est une annonce, envoyée à tour de rôle. Coché = envoyée. « Sujet » = ce qui remplit {offer} ; une annonce sur ce que vous ne vendez pas en ce moment est sautée.",
	["Nothing to advertise right now."] = "Rien à annoncer pour l'instant.", ["Switch a service on at the Desk, or tick something below."] = "Activez un service au Comptoir, ou cochez quelque chose ci-dessous.",
	["Wait %d s"] = "Attendre %d s", ["Send it now"] = "Envoyer maintenant", ["not selling"] = "pas en vente",
	["Adverts"] = "Annonces", ["Everything I sell"] = "Tout ce que je vends", ["About: %s"] = "Sujet : %s",
	["switched off"] = "désactivée", ["not sent now: nothing of this is on sale"] = "pas envoyée : rien de cela n'est en vente",
	["One advert per thing you sell: set 'About' to Mage or Enchanting and the advert is filled from that alone, and is skipped while you are not selling it. Untick an advert to stop sending it."] =
		"Une annonce par activité : réglez « Sujet » sur Mage ou Enchantement et l'annonce n'est remplie que par cela, et sautée quand vous ne le vendez pas. Décochez une annonce pour ne plus l'envoyer.",
	["The Advertise button sends your saved adverts in turn. Words in {braces} are filled in: {offer} and the links your modules give ({dests}, {featured}, ...). A text that is too long loses the last items of the offer; a link is never cut."] =
		"Le bouton Annoncer envoie vos annonces enregistrées à tour de rôle. Les mots entre {accolades} sont remplis : {offer} et les liens fournis par vos modules ({dests}, {featured}, ...). Un texte trop long perd les derniers éléments de l'offre ; un lien n'est jamais coupé.",
	["Other sellers"] = "Autres vendeurs",
	["Demand by hour"] = "Demande par heure",
	["Delete"] = "Supprimer",
	["New advert: type it here and press Enter"] = "Nouvelle annonce : écrivez-la ici et appuyez sur Entrée",
	["next"] = "suivante",
	["%d of 255"] = "%d sur 255",
	["%d left out to fit"] = "%d retiré(s) pour tenir",
	["sent in %d lines"] = "envoyée en %d lignes",
	["sent %d, requests after %d"] = "envoyée %d, demandes ensuite %d",
	["No saved advert: the 'My advert' message is used (%s)."] = "Aucune annonce enregistrée : le message « Mon annonce » est utilisé (%s).",
	["Channel: %s"] = "Canal : %s",
	["trade"] = "commerce", ["general"] = "général", ["say"] = "dire", ["yell"] = "crier",
	["Requests that arrive within 3 minutes of an advert are counted as its result."] = "Les demandes reçues dans les 3 minutes après une annonce comptent comme son résultat.",
})

local ROW_H = 52
local page = { rows = {} }

local function nextChannel(now)
	for i, c in ipairs(A.CHANNELS) do
		if c == now then return A.CHANNELS[i % #A.CHANNELS + 1] end
	end
	return A.CHANNELS[1]
end

-- The small line under a box: "187 of 255 · 1 left out to fit · sent 4, requests after 3".
local function measure(row, text, i)
	if not text or text:gsub("%s", "") == "" then row.info:SetText("") return end
	local saved = i and A.List()[i]
	local ok, len, dropped, filled = pcall(A.Measure, text, nil, (saved and saved.module) or (not saved and row.newScope) or nil)
	if not ok then row.info:SetText("") return end
	local parts = { (len > A.MAX and "|cffff5555" or "|cff40e659") .. L["%d of 255"]:format(len) .. "|r" }
	if dropped > 0 then parts[#parts + 1] = "|cffffd100" .. L["%d left out to fit"]:format(dropped) .. "|r" end
	if len > A.MAX then parts[#parts + 1] = L["sent in %d lines"]:format(#ns.Text.split(filled, A.MAX)) end
	if i and A.List()[i] then
		local sent, leads = A.Results(i)
		parts[#parts + 1] = L["sent %d, requests after %d"]:format(sent, leads)
	end
	if saved and saved.off then parts[#parts + 1] = "|cffff5555" .. L["switched off"] .. "|r"
	elseif saved and not A.Usable(saved) then parts[#parts + 1] = "|cffffd100" .. L["not sent now: nothing of this is on sale"] .. "|r" end
	row.info:SetText(table.concat(parts, "  \194\183  "))
	row.tipTitle, row.tipText = L["They read"], filled
end

local TOP = 86 -- where the rows start inside the list: under the two builder strips
-- Ready-made adverts in different styles, to start from: { name, text, about (a module id, or nil for everything) }.
local EXAMPLES = {
	en = {
		{ "Classic", "WTS {offer}! /w me what you need" },
		{ "Short", "{offer} - /w me" },
		{ "Friendly", "Need {offer}? Whisper me, I invite right away" },
		{ "For tips", "{offer}, tips welcome - whisper me" },
		{ "Portals only", "Portals open now: {offer}. /w me the city", "mage" },
		{ "Enchanting, with my book", "{book} open: {featured} - /w me", "enchanting" },
		{ "Professions only", "Crafting: {offer} - /w me what you need", "professions" },
	},
	fr = {
		{ "Classique", "Vends {offer} ! /w moi ce qu'il vous faut" },
		{ "Courte", "{offer} - /w moi" },
		{ "Amicale", "Besoin de {offer} ? Chuchotez-moi, j'invite tout de suite" },
		{ "Au pourboire", "{offer}, pourboire bienvenu - chuchotez-moi" },
		{ "Portails seulement", "Portails ouverts : {offer}. /w moi la ville", "mage" },
		{ "Enchantement, avec mon livre", "{book} ouvert : {featured} - /w moi", "enchanting" },
		{ "Métiers seulement", "Artisanat : {offer} - /w moi ce qu'il vous faut", "professions" },
	},
}
-- The pieces that fill themselves in, as buttons: { token, label, tooltip, module id that must be active or nil }.
local PIECES = {
	{ "{offer}", "What I sell + prices", "Everything this advert is about, with your prices. It follows what is switched on at the Desk." },
	{ "{book}", "My Enchanting book", "A link customers can click to browse your whole Enchanting book.", "enchanting" },
	{ "{featured}", "My starred enchants", "The enchants you starred on the Enchanting tab, as links.", "enchanting" },
	{ "ITEM", "One of my items...", "Pick one thing you make (a sword, a bag, an enchant) and its link goes into the advert, for an advert about a single item. You can also shift-click any item or recipe while typing." },
	{ "/w me", "\"/w me\"", "The usual ending: whisper me." },
}
local function hasScope(id)
	if not id then return true end
	for _, sc in ipairs(A.Scopes()) do
		if sc[1] == id then return true end
	end
	return false
end

-- Putting text where the user is typing (or on the first empty line).
local function typingBox()
	local box = page.lastBox
	if not (box and box:IsVisible()) then
		for _, row in ipairs(page.rows) do
			if row:IsShown() and (row.box:GetText() or "") == "" then box = row.box break end
		end
		box = box or page.rows[1].box
	end
	return box
end
local function insert(add)
	local box = typingBox()
	box:SetFocus()
	local text = box:GetText() or ""
	if box.Insert then box:Insert(((text ~= "" and not text:find("%s$")) and " " or "") .. add) else box:SetText(text .. " " .. add) end
end
-- One item in an advert: a link shift-clicked anywhere (bags, a profession window) while an advert is being typed
-- lands in it. The game's own chat line is not open then, so nothing is inserted twice.
local function takeLink(link)
	local box = page.lastBox
	if type(link) ~= "string" or not (box and box:IsVisible() and box:HasFocus()) then return end
	local now = GetTime and GetTime() or 0
	if page.linkWas == link and now - (page.linkAt or -1) < 0.2 then return end
	page.linkWas, page.linkAt = link, now
	box:Insert(link)
end
if hooksecurefunc then
	if ChatEdit_InsertLink then pcall(hooksecurefunc, "ChatEdit_InsertLink", takeLink) end
	if ChatFrameUtil and ChatFrameUtil.InsertLink then pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", takeLink) end
end
page.TakeLink = takeLink
-- The recipes of the modules, for the "One of my items" menu: professions first, then 18 recipes at a time.
local PER_MENU = 18
local function itemGroups()
	local out = {}
	for _, m in ipairs(ns.ActiveModules()) do
		if m.adItems then
			local ok, groups = pcall(m.adItems)
			for _, g in ipairs(ok and type(groups) == "table" and groups or {}) do out[#out + 1] = g end
		end
	end
	return out
end
local function openItems(anchor, group, from)
	local options = {}
	if not group then
		for _, g in ipairs(itemGroups()) do
			options[#options + 1] = { text = g.title .. "  |cff999999(" .. #g.items .. ")|r", pick = function() UI.CloseMenu() openItems(anchor, g, 1) end }
		end
	else
		for i = from, math.min(#group.items, from + PER_MENU - 1) do
			local it = group.items[i]
			options[#options + 1] = { text = it.name, pick = function()
				local ok, link = pcall(it.link)
				insert(ok and type(link) == "string" and link or ("[" .. it.name .. "]"))
			end }
		end
		if from + PER_MENU <= #group.items then
			options[#options + 1] = { text = "|cffffd100" .. L["More..."] .. "|r", pick = function() UI.CloseMenu() openItems(anchor, group, from + PER_MENU) end }
		end
		if from > 1 then
			options[#options + 1] = { text = "|cffffd100" .. L["Back to the start"] .. "|r", pick = function() UI.CloseMenu() openItems(anchor, group, 1) end }
		end
	end
	if #options > 0 then UI.OpenMenu(anchor, options) end
end
page.OpenItems, page.ItemGroups = openItems, itemGroups

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f

	-- 1. What goes out next, exactly as people will read it, and the button that sends it.
	local y = UI.Section(f, L["What people will read next"], -2)
	page.send = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.send:SetSize(130, 22)
	page.send:SetPoint("TOPRIGHT", 0, y - 2)
	page.send:SetScript("OnClick", function()
		A.Send()
		UI.Refresh()
	end)
	page.preview = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	page.preview:SetPoint("TOPLEFT", 6, y - 2)
	page.preview:SetPoint("RIGHT", page.send, "LEFT", -10, 0)
	page.preview:SetHeight(44)
	page.preview:SetJustifyH("LEFT")
	page.preview:SetJustifyV("TOP")
	page.preview:SetWordWrap(true)
	page.previewInfo = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.previewInfo:SetPoint("TOPLEFT", 6, y - 48)
	page.previewInfo:SetPoint("RIGHT", -4, 0)
	page.previewInfo:SetJustifyH("LEFT")
	y = y - 70

	-- 2. My adverts: as many as you like (up to 8), sent in turn.
	y = UI.Section(f, L["My adverts"], y)
	page.bodyTop = y
	local own = CreateFrame("Frame", nil, f)
	page.own = own
	own:SetPoint("TOPLEFT", 0, y)
	own:SetPoint("RIGHT")
	own:SetHeight(TOP + A.MAX_ADS * ROW_H)
	page.how = own:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.how:SetPoint("TOPLEFT", 4, -2)
	page.how:SetPoint("RIGHT", -210, 0)
	page.how:SetJustifyH("LEFT")
	page.how:SetText(L["Keep several and they are sent one after another. Untick one to rest it. For one item, shift-click it (bags or profession window) while typing."])
	-- start a new advert from a ready-made one
	page.example = CreateFrame("Button", nil, own, "UIPanelButtonTemplate")
	page.example:SetSize(200, 22)
	page.example:SetPoint("TOPRIGHT", 0, -2)
	page.example:SetText(L["+ New advert from an example"])
	page.example:SetScript("OnClick", function(self)
		local options = {}
		for _, e in ipairs(EXAMPLES[ns.Lang()] or EXAMPLES.en) do
			if hasScope(e[3]) then
				options[#options + 1] = { text = e[1] .. ":  |cff999999" .. e[2] .. "|r", pick = function()
					local ad = A.Add(e[2], ns.db.ad.channel)
					if ad then ad.module = e[3] end
					UI.Refresh()
				end }
			end
		end
		UI.OpenMenu(self, options)
	end)
	-- the pieces that fill themselves in: a click puts one where you are typing
	page.piecesLabel = own:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	page.piecesLabel:SetPoint("TOPLEFT", 4, -40)
	page.piecesLabel:SetText(L["Click to add where you are typing:"])
	page.pieces = {}
	for n, piece in ipairs(PIECES) do
		local b = CreateFrame("Button", nil, own, "UIPanelButtonTemplate")
		b:SetHeight(20)
		b:SetText(L[piece[2]])
		b:SetWidth(math.max(70, ((b.GetTextWidth and b:GetTextWidth()) or 100) + 22))
		b.piece = piece
		b:SetScript("OnClick", function(self)
			if piece[1] == "ITEM" then openItems(self) else insert(piece[1]) end
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(L[piece[2]] .. (piece[1] ~= "ITEM" and ("  |cff999999" .. piece[1] .. "|r") or ""))
			GameTooltip:AddLine(L[piece[3]], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		page.pieces[n] = b
	end
	for i = 1, A.MAX_ADS do
		local row = UI.Row(own, ROW_H, i)
		row:SetPoint("TOPLEFT", 0, -TOP - (i - 1) * ROW_H)
		row:SetPoint("RIGHT", 0, 0)
		row.del = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		row.del:SetSize(76, 20)
		row.del:SetPoint("TOPRIGHT", -2, -4)
		row.del:SetText(L["Delete"])
		row.del:SetScript("OnClick", function()
			A.Remove(i)
			UI.Refresh()
		end)
		row.channel = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		row.channel:SetSize(120, 20)
		row.channel:SetPoint("RIGHT", row.del, "LEFT", -4, 0)
		row.channel:SetScript("OnClick", function()
			local ad = A.List()[i]
			if ad then A.SetChannel(i, nextChannel(ad.channel)) else row.newChannel = nextChannel(row.newChannel or ns.db.ad.channel) end
			UI.Refresh()
		end)
		-- on/off, and what this advert is about (everything, or one of the things you sell)
		row.on = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
		row.on:SetSize(22, 22)
		row.on:SetPoint("TOPLEFT", 0, -3)
		row.on:SetScript("OnClick", function(self)
			A.SetOn(i, self:GetChecked() and true or false)
			UI.Refresh()
		end)
		row.scope = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		row.scope:SetSize(200, 18)
		row.scope:SetPoint("BOTTOMRIGHT", -2, 4)
		row.scope:SetScript("OnClick", function(self)
			local options, ad = {}, A.List()[i]
			local now = ad and (ad.module or false) or (row.newScope or false)
			for _, s in ipairs(A.Scopes()) do
				options[#options + 1] = { text = s[2], checked = s[1] == now, pick = function()
					if A.List()[i] then A.SetScope(i, s[1]) else row.newScope = s[1] or nil end
					UI.Refresh()
				end }
			end
			UI.OpenMenu(self, options)
		end)
		row.box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
		row.box:SetHeight(20)
		row.box:SetPoint("TOPLEFT", 30, -4)
		row.box:SetPoint("RIGHT", row.channel, "LEFT", -8, 0)
		row.box:SetAutoFocus(false)
		row.box:SetMaxLetters(400)
		row.info = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		row.info:SetPoint("TOPLEFT", 10, -30)
		row.info:SetPoint("RIGHT", row.scope, "LEFT", -6, 0)
		row.info:SetJustifyH("LEFT")
		row.info:SetWordWrap(false)
		-- the live count while typing
		row.box:SetScript("OnTextChanged", function(self) measure(row, self:GetText(), i) end)
		local function save(self)
			local text = (self:GetText() or ""):gsub("[\r\n]+", " ")
			if A.List()[i] then A.SetText(i, text)
			elseif text:gsub("%s", "") ~= "" then
				local ad = A.Add(text, row.newChannel)
				if ad then ad.module = row.newScope or nil end
				row.newChannel, row.newScope = nil, nil
			end
			self:ClearFocus()
			UI.Refresh()
		end
		row.box:SetScript("OnEnterPressed", save)
		row.box:SetScript("OnEditFocusLost", function(self)
			if A.List()[i] then save(self) end -- a half-typed new advert is only added with Enter
		end)
		row.box:SetScript("OnEditFocusGained", function(self) page.lastBox, page.lastRow = self, i end)
		row.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() UI.Refresh() end)
		page.rows[i] = row
	end


	-- 3. The market, out of the way at the bottom.
	page.watch = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.watch:SetJustifyH("LEFT")
	page.watch:SetWordWrap(false)
	page.demand = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.demand:SetSize(150, 20)
	page.demand:SetText(L["Demand by hour"])
	page.demand:SetScript("OnClick", function() if ns.DemandPanel then ns.DemandPanel.Toggle() end end)
	page.foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.foot:SetJustifyH("LEFT")
	page.foot:SetText(L["Requests that arrive within 3 minutes of an advert are counted as its result."])
	return f
end

local function refresh()
	if not page.frame then return end
	-- the first time: the standard advert is put in the list, so there is something to edit and copy
	if #A.List() == 0 and not ns.db.ad.seeded then
		ns.db.ad.seeded = true
		A.Add(ns.Msg(ns.db.ad.key or "ad", ns.Lang()), ns.db.ad.channel)
	end
	local _, nextAd = A.Next()
	local text, dropped = A.Text()
	if text then
		page.preview:SetText(text)
		local where = tostring((nextAd and nextAd.channel) or ns.db.ad.channel or "trade"):lower()
		local parts = { L["Channel: %s"]:format(L[where]), ((#text > A.MAX) and "|cffff5555" or "|cff40e659") .. L["%d of 255"]:format(#text) .. "|r" }
		if (dropped or 0) > 0 then parts[#parts + 1] = "|cffffd100" .. L["%d left out to fit"]:format(dropped) .. "|r" end
		if #text > A.MAX then parts[#parts + 1] = L["sent in %d lines"]:format(#ns.Text.split(text, A.MAX)) end
		local ready = #A.Ready()
		if ready > 1 then parts[#parts + 1] = L["%d adverts take turns"]:format(ready) end
		page.previewInfo:SetText(table.concat(parts, "  \194\183  "))
	else
		page.preview:SetText("|cffff5555" .. L["Nothing to advertise right now."] .. "|r " .. L["Switch a service on at the Desk, or tick an advert below."])
		page.previewInfo:SetText("")
	end
	local since = A.SinceLast()
	local wait = since and (A.GUARD - since) or 0
	page.send:SetEnabled(text ~= nil and wait <= 0)
	page.send:SetText(wait > 0 and L["Wait %d s"]:format(math.ceil(wait)) or L["Send it now"])

	local x = 8 + ((page.piecesLabel.GetStringWidth and page.piecesLabel:GetStringWidth()) or 190)
	if x < 60 then x = 200 end
	for _, b in ipairs(page.pieces) do
		local on = hasScope(b.piece[4]) and (b.piece[1] ~= "ITEM" or #itemGroups() > 0)
		b:SetShown(on)
		if on then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", x, -36)
			x = x + ((b.GetWidth and b:GetWidth()) or 120) + 4
		end
	end
	page.example:SetEnabled(#A.List() < A.MAX_ADS)

	local list = A.List()
	for i, row in ipairs(page.rows) do
		local ad = list[i]
		row:SetShown(i <= #list + 1)
		row.del:SetShown(ad ~= nil)
		row.on:SetShown(ad ~= nil)
		row.on:SetChecked(ad ~= nil and not ad.off)
		row.scope:SetText(L["About: %s"]:format(A.ScopeTitle(ad and ad.module or (not ad and row.newScope) or nil)))
		local channel = ad and ad.channel or row.newChannel or ns.db.ad.channel or "trade"
		row.channel:SetText(L["Channel: %s"]:format(L[tostring(channel)]) .. ((ad and ad == nextAd and #list > 1) and (" |cff40e659" .. L["next"] .. "|r") or ""))
		if not row.box:HasFocus() then
			row.box:SetText(ad and ad.text or "")
			measure(row, ad and ad.text, i)
			if not ad then row.info:SetText("|cff808080" .. L["Another advert: type it here and press Enter, or start from an example"] .. "|r") end
		end
	end
	local bottom = page.bodyTop - (TOP + (math.min(A.MAX_ADS, #list + 1)) * ROW_H) - 14
	page.demand:ClearAllPoints()
	page.demand:SetPoint("TOPRIGHT", 0, bottom)
	page.watch:ClearAllPoints()
	page.watch:SetPoint("TOPLEFT", 4, bottom - 4)
	page.watch:SetPoint("RIGHT", page.demand, "LEFT", -8, 0)
	page.watch:SetText(ns.Watch and ns.Watch.Summary() or "")
	page.foot:ClearAllPoints()
	page.foot:SetPoint("TOPLEFT", 4, bottom - 26)
end

UI.AddPage({ minH = 120 + TOP + A.MAX_ADS * ROW_H + 60, id = "adverts", order = 86, title = L["Adverts"], build = build,
	refresh = refresh, status = function() return ns.Watch and ns.Watch.Summary() or "" end })
ns.Listen("WATCH_CHANGED", function()
	if page.frame and page.frame:IsShown() and page.watch then page.watch:SetText(ns.Watch.Summary()) end
end)
