-- The Adverts tab: an advert builder.
--   Left:  "My adverts" - up to 8, each with a name and an ACTIVE switch. The active ones take turns.
--   Right: the builder for the advert picked on the left - how it starts, what it advertises, links (the Enchanting
--          book, starred enchants, single items), how it ends, where it is sent - with what people will read
--          underneath. The words can also be typed by hand.
-- An advert is { text = , channel = , module = nil | id | { id = true }, off = , name = , parts = , custom = ,
-- sent = , leads = }: `text` is what the core sends; `parts` are the builder's choices it was made from.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI
local A = ns.Advert
ns.AddStrings("frFR", {
	["My adverts"] = "Mes annonces", ["Adverts"] = "Annonces",
	["+ New advert"] = "+ Nouvelle annonce", ["Advert %d"] = "Annonce %d",
	["ACTIVE"] = "ACTIVE", ["resting"] = "au repos",
	["Active: it is sent when its turn comes. Click to rest it."] = "Active : elle part quand vient son tour. Cliquez pour la mettre au repos.",
	["Resting: it is kept but not sent. Click to make it active."] = "Au repos : gardée mais pas envoyée. Cliquez pour l'activer.",
	["Active adverts take turns, one per click on Advertise."] = "Les annonces actives partent à tour de rôle, une par clic sur Annoncer.",
	["Name:"] = "Nom :", ["A name for you only; customers never see it."] = "Un nom pour vous seul ; les clients ne le voient jamais.",
	["1. It starts with"] = "1. Elle commence par", ["2. It advertises"] = "2. Elle annonce", ["3. Links in it"] = "3. Liens dedans",
	["4. It ends with"] = "4. Elle finit par", ["5. It is sent in"] = "5. Elle part dans",
	["(nothing)"] = "(rien)", ["Everything I sell"] = "Tout ce que je vends", ["Only links"] = "Seulement des liens",
	["My Enchanting book"] = "Mon livre d'Enchantement", ["My starred enchants"] = "Mes enchantements étoilés",
	["+ An item I make..."] = "+ Un objet que je fabrique...", ["Remove the last item"] = "Retirer le dernier objet",
	["Items: %s"] = "Objets : %s", ["No single item yet. Pick one, or shift-click any item or recipe while this tab is open."] = "Aucun objet pour l'instant. Choisissez-en un, ou Maj-cliquez un objet ou une recette pendant que cet onglet est ouvert.",
	["Or write it yourself:"] = "Ou écrivez-la vous-même :", ["Back to the builder"] = "Revenir au constructeur",
	["Written by hand. Any choice above builds it again from the choices."] = "Écrite à la main. Tout choix ci-dessus la reconstruit à partir des choix.",
	["People will read:"] = "Les gens liront :",
	["Send this one now"] = "Envoyer celle-ci", ["Duplicate"] = "Dupliquer", ["Delete"] = "Supprimer",
	["Advertise (next in turn)"] = "Annoncer (la suivante)", ["Wait %d s"] = "Attendre %d s",
	["Button for my bars"] = "Bouton pour mes barres",
	["Makes a macro named 'BFF Ad' and puts it on your cursor: drop it on an action bar. Each click sends the next active advert. You can also write /bff ad in a macro of your own."] = "Crée une macro « BFF Ad » et la met sur votre curseur : déposez-la sur une barre d'action. Chaque clic envoie l'annonce active suivante. Vous pouvez aussi écrire /bff ad dans votre propre macro.",
	["The macro 'BFF Ad' is on your cursor: drop it on an action bar."] = "La macro « BFF Ad » est sur votre curseur : déposez-la sur une barre d'action.",
	["The macro could not be made (not in combat, and a free macro slot is needed). You can write /bff ad in a macro yourself."] = "La macro n'a pas pu être créée (hors combat, et il faut un emplacement de macro libre). Vous pouvez écrire /bff ad dans une macro vous-même.",
	["Nothing of this advert is on sale right now, so it waits. Switch the service on at the Desk."] = "Rien de cette annonce n'est en vente en ce moment, elle attend donc. Activez le service au Comptoir.",
	["%d of 255"] = "%d sur 255", ["%d left out to fit"] = "%d retiré(s) pour tenir", ["sent in %d lines"] = "envoyée en %d lignes",
	["sent %d, requests after %d"] = "envoyée %d, demandes ensuite %d", ["next"] = "suivante",
	["trade"] = "commerce", ["general"] = "général", ["say"] = "dire", ["yell"] = "crier",
	["More..."] = "Suite...", ["Back to the start"] = "Retour au début", ["Demand by hour"] = "Demande par heure",
	["Requests that arrive within 3 minutes of an advert are counted as its result."] = "Les demandes reçues dans les 3 minutes après une annonce comptent comme son résultat.",
	["No advert yet. Press '+ New advert'."] = "Pas encore d'annonce. Appuyez sur « + Nouvelle annonce ».",
})

local B = {}
ns.AdBuilder = B
local page = { rows = {}, sel = 1 }
B.page = page

-- The ready-made beginnings and endings, in the seller's language. The chosen words are saved in the advert.
local WORDS = {
	en = { open = { "WTS", "Selling", "Offering", "Open now:", "" }, close = { "/w me", "whisper me what you need", "PST", "tips welcome, /w me", "" } },
	fr = { open = { "Vends", "Je propose", "Dispo :", "Ouvert :", "" }, close = { "/w moi", "chuchotez-moi ce qu'il vous faut", "MP", "pourboire bienvenu, /w moi", "" } },
}
local function words() return WORDS[ns.Lang()] or WORDS.en end

-- The text of an advert from the builder's choices.
function B.Compose(p)
	p = p or {}
	local main = (not p.noOffer) and "{offer}" or ""
	local links = {}
	if p.book then links[#links + 1] = "{book}" end
	if p.featured then links[#links + 1] = "{featured}" end
	for _, link in ipairs(p.items or {}) do links[#links + 1] = link end
	local body = main
	if #links > 0 then body = body .. (body ~= "" and " - " or "") .. table.concat(links, " ") end
	local open, close = p.open or "", p.close or ""
	local text = (open ~= "" and (open .. " ") or "") .. body
	if close ~= "" then text = text .. (body ~= "" and " - " or "") .. close end
	return text
end
-- What the advert is about, for the core: nil = everything, an id = one module, a set = several.
local function scopeOf(p)
	if p.noOffer or type(p.what) ~= "table" then return nil end
	local n, one = 0, nil
	for id, on in pairs(p.what) do
		if on then n, one = n + 1, id end
	end
	if n == 0 then return nil end
	if n == 1 then return one end
	local set = {}
	for id, on in pairs(p.what) do if on then set[id] = true end end
	return set
end
local function defaults()
	local w = words()
	return { open = w.open[1], close = w.close[1], items = {} }
end
local function partsOf(ad)
	if type(ad.parts) ~= "table" then ad.parts = defaults() end
	if type(ad.parts.items) ~= "table" then ad.parts.items = {} end
	return ad.parts
end
-- Rebuilds an advert from its choices. Its numbers start again when the words change.
local function rebuild(ad)
	local p = partsOf(ad)
	local text, scope = B.Compose(p), scopeOf(p)
	if text:gsub("%s", "") == "" then text = "{offer}" p.noOffer = nil end
	if ad.text ~= text then ad.sent, ad.leads = 0, 0 end
	ad.text, ad.module, ad.custom = text, scope, nil
end
function B.New(parts)
	local list = A.List()
	if #list >= A.MAX_ADS then return nil end
	local p = parts or defaults()
	local ad = A.Add(B.Compose(p), ns.db.ad.channel)
	if not ad then return nil end
	ad.parts, ad.module = p, scopeOf(p)
	ad.name = L["Advert %d"]:format(#list)
	return ad, #list
end
local function nameOf(ad, i)
	if ad.name and ad.name ~= "" then return ad.name end
	local plain = tostring(ad.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
	return (#plain > 24) and (plain:sub(1, 22) .. "..") or plain
end
local function selected()
	local list = A.List()
	if page.sel > #list then page.sel = math.max(1, #list) end
	return list[page.sel], page.sel
end
local function changed() ns.db.ad.turn = 1 UI.Refresh() end

-- One item in an advert. A link shift-clicked anywhere while this tab is open goes into the advert: into the
-- hand-written text when that is being typed, otherwise onto the list of items.
function B.AddItem(link)
	local ad = selected()
	if not ad or type(link) ~= "string" or link == "" then return false end
	local p = partsOf(ad)
	for _, have in ipairs(p.items) do if have == link then return false end end
	if #p.items >= 4 then table.remove(p.items, 1) end
	p.items[#p.items + 1] = link
	rebuild(ad)
	changed()
	return true
end
local function takeLink(link)
	if ns.SourcingPanel and ns.SourcingPanel.TakeLink(link) then return end
	if type(link) ~= "string" or not (page.frame and page.frame:IsVisible()) then return end
	local now = GetTime and GetTime() or 0
	if page.linkWas == link and now - (page.linkAt or -1) < 0.2 then return end
	if page.own and page.own:HasFocus() then
		page.linkWas, page.linkAt = link, now
		page.own:Insert(link)
	elseif not (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()) then
		page.linkWas, page.linkAt = link, now
		B.AddItem(link)
	end
end
if hooksecurefunc then
	if ChatEdit_InsertLink then pcall(hooksecurefunc, "ChatEdit_InsertLink", takeLink) end
	if ChatFrameUtil and ChatFrameUtil.InsertLink then pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", takeLink) end
end
B.TakeLink = takeLink

-- The recipes of the modules, for "+ An item I make": professions first, then 18 recipes at a time.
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
B.ItemGroups = itemGroups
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
				B.AddItem(ok and type(link) == "string" and link or ("[" .. it.name .. "]"))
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

-- A macro for the action bars: each click sends the next active advert.
function B.Macro()
	local ok = false
	if CreateMacro and PickupMacro and not (InCombatLockdown and InCombatLockdown()) then
		local name = "BFF Ad"
		local id = GetMacroIndexByName and GetMacroIndexByName(name) or 0
		if not id or id == 0 then
			local made, new = pcall(CreateMacro, name, "INV_Misc_Coin_02", "/bff ad", nil)
			id = made and new or 0
		end
		if id and id ~= 0 then ok = pcall(PickupMacro, id) end
	end
	ns.Print(ok and L["The macro 'BFF Ad' is on your cursor: drop it on an action bar."]
		or L["The macro could not be made (not in combat, and a free macro slot is needed). You can write /bff ad in a macro yourself."])
	return ok
end

-- ---------------------------------------------------------------------------------------------
-- Widgets
local function tipOn(w, title, text)
	w:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(type(title) == "function" and title() or title)
		local body = type(text) == "function" and text() or text
		if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	w:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
-- A choice: a round tick with its words. chip.Set(text, on) paints it; chip.pick is run on a click.
local function chip(parent)
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetSize(22, 22)
	c.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	c.label:SetPoint("LEFT", c, "RIGHT", 0, 0)
	c:SetScript("OnClick", function(self) if self.pick then self.pick(self:GetChecked() and true or false) end end)
	function c.Set(text, on)
		c.label:SetText(text)
		c:SetChecked(on and true or false)
		c:Show() c.label:Show()
	end
	function c.Off() c:Hide() c.label:Hide() end
	function c.Width()
		local w = c.label.GetStringWidth and c.label:GetStringWidth() or 0
		if not w or w < 4 then w = #(c.label:GetText() or "") * 6.2 end
		return 22 + w + 12
	end
	return c
end
-- Lays chips out left to right from x, on the line at y; returns nothing.
local function flow(chips, n, x, y)
	for i = 1, #chips do
		local c = chips[i]
		if i <= n then
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", x, y)
			x = x + c.Width()
		else c.Off() end
	end
end

local LIST_W, ROW_H = 236, 38
local LABEL_X, CHIP_X = 0, 150
local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f

	-- Left: my adverts.
	local left = CreateFrame("Frame", nil, f)
	left:SetPoint("TOPLEFT", 0, 0)
	left:SetPoint("BOTTOMLEFT", 0, 0)
	left:SetWidth(LIST_W)
	local y = UI.Section(left, L["My adverts"], -2)
	for i = 1, A.MAX_ADS do
		local row = CreateFrame("Button", nil, left)
		row:SetHeight(ROW_H - 2)
		row:SetPoint("TOPLEFT", 0, y - (i - 1) * ROW_H)
		row:SetPoint("RIGHT", 0, 0)
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
		row.on = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
		row.on:SetSize(24, 24)
		row.on:SetPoint("LEFT", 2, 0)
		row.on:SetScript("OnClick", function(self)
			A.SetOn(i, self:GetChecked() and true or false)
			changed()
		end)
		tipOn(row.on, function() local ad = A.List()[i] return (ad and not ad.off) and L["ACTIVE"] or L["resting"] end,
			function() local ad = A.List()[i] return (ad and not ad.off) and L["Active: it is sent when its turn comes. Click to rest it."] or L["Resting: it is kept but not sent. Click to make it active."] end)
		row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.name:SetPoint("TOPLEFT", 30, -4)
		row.name:SetPoint("RIGHT", -4, 0)
		row.name:SetJustifyH("LEFT")
		row.name:SetWordWrap(false)
		row.info = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		row.info:SetPoint("TOPLEFT", 30, -20)
		row.info:SetPoint("RIGHT", -4, 0)
		row.info:SetJustifyH("LEFT")
		row.info:SetWordWrap(false)
		row:SetScript("OnClick", function()
			page.sel = i
			if page.own then page.own:ClearFocus() end
			UI.Refresh()
		end)
		page.rows[i] = row
	end
	page.add = CreateFrame("Button", nil, left, "UIPanelButtonTemplate")
	page.add:SetSize(LIST_W - 4, 22)
	page.add:SetText(L["+ New advert"])
	page.add:SetScript("OnClick", function()
		local _, at = B.New()
		if at then page.sel = at end
		changed()
	end)
	page.send = CreateFrame("Button", nil, left, "UIPanelButtonTemplate")
	page.send:SetSize(LIST_W - 4, 24)
	page.send:SetScript("OnClick", function() A.Send() UI.Refresh() end)
	tipOn(page.send, L["Advertise (next in turn)"], L["Active adverts take turns, one per click on Advertise."])
	page.macro = CreateFrame("Button", nil, left, "UIPanelButtonTemplate")
	page.macro:SetSize(LIST_W - 4, 22)
	page.macro:SetText(L["Button for my bars"])
	page.macro:SetScript("OnClick", function() B.Macro() end)
	tipOn(page.macro, L["Button for my bars"], L["Makes a macro named 'BFF Ad' and puts it on your cursor: drop it on an action bar. Each click sends the next active advert. You can also write /bff ad in a macro of your own."])
	page.turns = left:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.turns:SetWidth(LIST_W - 8)
	page.turns:SetJustifyH("LEFT")
	page.turns:SetText(L["Active adverts take turns, one per click on Advertise."])

	-- Right: the builder.
	local r = CreateFrame("Frame", nil, f)
	page.right = r
	r:SetPoint("TOPLEFT", LIST_W + 16, 0)
	r:SetPoint("BOTTOMRIGHT", 0, 0)
	page.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	page.empty:SetPoint("TOPLEFT", LIST_W + 20, -40)
	page.empty:SetText(L["No advert yet. Press '+ New advert'."])

	local function label(text, yy)
		local fs = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetPoint("TOPLEFT", LABEL_X, yy - 5)
		fs:SetText(text)
		return fs
	end
	-- name and the big ACTIVE switch
	label(L["Name:"], -2)
	page.name = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
	page.name:SetSize(190, 20)
	page.name:SetPoint("TOPLEFT", 56, -3)
	page.name:SetAutoFocus(false)
	page.name:SetMaxLetters(30)
	local function saveName(self)
		local ad = selected()
		if ad then ad.name = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "") end
		self:ClearFocus()
		UI.Refresh()
	end
	page.name:SetScript("OnEnterPressed", saveName)
	page.name:SetScript("OnEditFocusLost", saveName)
	page.name:SetScript("OnEscapePressed", function(self) self:ClearFocus() UI.Refresh() end)
	tipOn(page.name, L["Name:"], L["A name for you only; customers never see it."])
	page.active = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	page.active:SetSize(150, 24)
	page.active:SetPoint("TOPRIGHT", 0, -1)
	page.active:SetScript("OnClick", function()
		local ad, i = selected()
		if ad then A.SetOn(i, ad.off and true or false) changed() end
	end)
	tipOn(page.active, function() local ad = selected() return (ad and not ad.off) and L["ACTIVE"] or L["resting"] end,
		function() local ad = selected() return (ad and not ad.off) and L["Active: it is sent when its turn comes. Click to rest it."] or L["Resting: it is kept but not sent. Click to make it active."] end)

	-- the five steps
	local STEP = 28
	local y1 = -36
	label(L["1. It starts with"], y1)
	page.opens = {}
	for i = 1, 5 do
		local c = chip(r)
		c.pick = function()
			local ad = selected()
			if ad then partsOf(ad).open = words().open[i] rebuild(ad) changed() end
		end
		page.opens[i] = c
	end
	local y2 = y1 - STEP
	label(L["2. It advertises"], y2)
	page.whats = {}
	for i = 1, 6 do page.whats[i] = chip(r) end
	local y3 = y2 - STEP
	label(L["3. Links in it"], y3)
	page.book, page.featured = chip(r), chip(r)
	page.book.pick = function(on) local ad = selected() if ad then partsOf(ad).book = on or nil rebuild(ad) changed() end end
	page.featured.pick = function(on) local ad = selected() if ad then partsOf(ad).featured = on or nil rebuild(ad) changed() end end
	page.item = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	page.item:SetSize(170, 20)
	page.item:SetText(L["+ An item I make..."])
	page.item:SetScript("OnClick", function(self) openItems(self) end)
	page.items = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.items:SetPoint("TOPLEFT", CHIP_X + 4, y3 - STEP + 2)
	page.items:SetPoint("RIGHT", -150, 0)
	page.items:SetJustifyH("LEFT")
	page.items:SetWordWrap(false)
	page.itemDel = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	page.itemDel:SetSize(144, 18)
	page.itemDel:SetPoint("TOPRIGHT", 0, y3 - STEP + 4)
	page.itemDel:SetText(L["Remove the last item"])
	page.itemDel:SetScript("OnClick", function()
		local ad = selected()
		if ad then table.remove(partsOf(ad).items) rebuild(ad) changed() end
	end)
	local y4 = y3 - STEP - 22
	label(L["4. It ends with"], y4)
	page.closes = {}
	for i = 1, 5 do
		local c = chip(r)
		c.pick = function()
			local ad = selected()
			if ad then partsOf(ad).close = words().close[i] rebuild(ad) changed() end
		end
		page.closes[i] = c
	end
	local y5 = y4 - STEP
	label(L["5. It is sent in"], y5)
	page.chans = {}
	for i, ch in ipairs(A.CHANNELS) do
		local c = chip(r)
		c.pick = function()
			local _, at = selected()
			if at then A.SetChannel(at, ch) changed() end
		end
		page.chans[i] = c
	end
	page.ys = { y1, y2, y3, y4, y5 }

	-- by hand
	local y6 = y5 - STEP - 6
	label(L["Or write it yourself:"], y6)
	page.own = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
	page.own:SetHeight(20)
	page.own:SetPoint("TOPLEFT", CHIP_X + 8, y6 - 1)
	page.own:SetPoint("RIGHT", -4, 0)
	page.own:SetAutoFocus(false)
	page.own:SetMaxLetters(600)
	local function saveOwn(self)
		local ad, i = selected()
		local text = (self:GetText() or ""):gsub("[\r\n]+", " ")
		if ad and text:gsub("%s", "") ~= "" and text ~= ad.text then
			A.SetText(i, text)
			ad.custom = true
		end
		self:ClearFocus()
		changed()
	end
	page.own:SetScript("OnEnterPressed", saveOwn)
	page.own:SetScript("OnEditFocusLost", saveOwn)
	page.own:SetScript("OnEscapePressed", function(self) self:ClearFocus() UI.Refresh() end)
	page.ownNote = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.ownNote:SetPoint("TOPLEFT", CHIP_X + 4, y6 - 24)
	page.ownNote:SetPoint("RIGHT", -4, 0)
	page.ownNote:SetJustifyH("LEFT")

	-- what people will read
	local y7 = UI.Section(r, L["People will read:"], y6 - 46)
	page.preview = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	page.preview:SetPoint("TOPLEFT", 4, y7)
	page.preview:SetPoint("RIGHT", -4, 0)
	page.preview:SetHeight(46)
	page.preview:SetJustifyH("LEFT")
	page.preview:SetJustifyV("TOP")
	page.preview:SetWordWrap(true)
	page.previewInfo = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.previewInfo:SetPoint("TOPLEFT", 4, y7 - 50)
	page.previewInfo:SetPoint("RIGHT", -4, 0)
	page.previewInfo:SetJustifyH("LEFT")
	local y8 = y7 - 72
	page.sendThis = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	page.sendThis:SetSize(160, 22)
	page.sendThis:SetPoint("TOPLEFT", 0, y8)
	page.sendThis:SetScript("OnClick", function()
		local _, i = selected()
		if i then A.Send(i) UI.Refresh() end
	end)
	page.dup = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	page.dup:SetSize(100, 22)
	page.dup:SetPoint("LEFT", page.sendThis, "RIGHT", 6, 0)
	page.dup:SetText(L["Duplicate"])
	page.dup:SetScript("OnClick", function()
		local ad = selected()
		if not ad then return end
		local p = { open = partsOf(ad).open, close = partsOf(ad).close, noOffer = partsOf(ad).noOffer, book = partsOf(ad).book, featured = partsOf(ad).featured, items = {}, what = nil }
		for _, l in ipairs(partsOf(ad).items) do p.items[#p.items + 1] = l end
		if type(partsOf(ad).what) == "table" then p.what = {} for k, v in pairs(partsOf(ad).what) do p.what[k] = v end end
		local copy, at = B.New(p)
		if copy then
			copy.text, copy.custom, copy.channel, copy.module = ad.text, ad.custom, ad.channel, ad.module
			page.sel = at
		end
		changed()
	end)
	page.del = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	page.del:SetSize(90, 22)
	page.del:SetPoint("LEFT", page.dup, "RIGHT", 6, 0)
	page.del:SetText(L["Delete"])
	page.del:SetScript("OnClick", function()
		local _, i = selected()
		if i then A.Remove(i) end
		changed()
	end)

	-- the market, out of the way at the bottom
	page.demand = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	page.demand:SetSize(150, 20)
	page.demand:SetPoint("TOPRIGHT", 0, y8)
	page.demand:SetText(L["Demand by hour"])
	page.demand:SetScript("OnClick", function() if ns.DemandPanel then ns.DemandPanel.Toggle() end end)
	page.watch = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.watch:SetPoint("TOPLEFT", 4, y8 - 30)
	page.watch:SetPoint("RIGHT", -4, 0)
	page.watch:SetJustifyH("LEFT")
	page.watch:SetWordWrap(false)
	page.foot = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.foot:SetPoint("TOPLEFT", 4, y8 - 46)
	page.foot:SetJustifyH("LEFT")
	page.foot:SetText(L["Requests that arrive within 3 minutes of an advert are counted as its result."])
	page.minH = -(y8 - 66)
	return f
end

local function refresh()
	if not page.frame then return end
	-- the first time: one advert, built from the usual choices, so there is something to look at
	if #A.List() == 0 and not ns.db.ad.seeded then
		ns.db.ad.seeded = true
		B.New()
	end
	local list = A.List()
	local ad, sel = selected()
	local _, nextAd = A.Next()
	local top = -26

	-- the list
	for i, row in ipairs(page.rows) do
		local a = list[i]
		row:SetShown(a ~= nil)
		if a then
			row.on:SetChecked(not a.off)
			row.name:SetText(nameOf(a, i))
			local state = a.off and ("|cff808080" .. L["resting"] .. "|r") or ("|cff40e659" .. L["ACTIVE"] .. "|r")
			if not a.off and a == nextAd and #A.Ready() > 1 then state = state .. "  |cffffd100" .. L["next"] .. "|r" end
			row.info:SetText(state .. "  |cff808080" .. L[tostring(a.channel or "trade")] .. "|r")
			row.bg:SetColorTexture(1, 0.82, 0, i == sel and 0.16 or 0.03)
		end
	end
	local below = top - #list * ROW_H - 4
	page.add:ClearAllPoints()
	page.add:SetPoint("TOPLEFT", 2, below)
	page.add:SetEnabled(#list < A.MAX_ADS)
	page.send:ClearAllPoints()
	page.send:SetPoint("TOPLEFT", 2, below - 34)
	page.macro:ClearAllPoints()
	page.macro:SetPoint("TOPLEFT", 2, below - 62)
	page.turns:ClearAllPoints()
	page.turns:SetPoint("TOPLEFT", 6, below - 90)
	local since = A.SinceLast()
	local wait = since and (A.GUARD - since) or 0
	local can = A.Text() ~= nil and wait <= 0
	page.send:SetEnabled(can)
	page.send:SetText(wait > 0 and L["Wait %d s"]:format(math.ceil(wait)) or L["Advertise (next in turn)"])

	-- the builder
	page.right:SetShown(ad ~= nil)
	page.empty:SetShown(ad == nil)
	if not ad then return end
	local p = partsOf(ad)
	if not ad.custom and ad.text ~= B.Compose(p) and not ad.partsMade then
		-- an advert saved before the builder existed: its words are kept as hand-written
		ad.custom = true
	end
	ad.partsMade = true
	if not page.name:HasFocus() then page.name:SetText(ad.name or "") end
	page.active:SetText(ad.off and ("|cffb0b0b0" .. L["resting"] .. "|r") or ("|cff40e659" .. L["ACTIVE"] .. "|r"))

	local w = words()
	local byHand = ad.custom and true or false
	for i, c in ipairs(page.opens) do c.Set(w.open[i] ~= "" and w.open[i] or L["(nothing)"], not byHand and (p.open or "") == w.open[i]) end
	flow(page.opens, 5, CHIP_X, page.ys[1])
	-- what it advertises: everything, each thing sold, or only links
	local scopes = A.Scopes()
	local n = 0
	local several = type(p.what) == "table"
	for _, sc in ipairs(scopes) do
		if n < #page.whats - 1 then
			n = n + 1
			local c = page.whats[n]
			local id = sc[1]
			if not id then
				c.Set(L["Everything I sell"], not byHand and not p.noOffer and not several)
				c.pick = function() p.what, p.noOffer = nil, nil rebuild(ad) changed() end
			else
				c.Set(sc[2], not byHand and not p.noOffer and several and p.what[id] and true or false)
				c.pick = function(on)
					if type(p.what) ~= "table" then p.what = {} end
					p.what[id] = on or nil
					p.noOffer = nil
					if next(p.what) == nil then p.what = nil end
					rebuild(ad) changed()
				end
			end
		end
	end
	n = n + 1
	page.whats[n].Set(L["Only links"], not byHand and p.noOffer and true or false)
	page.whats[n].pick = function(on) p.noOffer = on or nil rebuild(ad) changed() end
	flow(page.whats, n, CHIP_X, page.ys[2])
	-- links
	local x = CHIP_X
	local hasBook = false
	for _, sc in ipairs(scopes) do if sc[1] == "enchanting" then hasBook = true end end
	if hasBook then
		page.book.Set(L["My Enchanting book"], not byHand and p.book)
		page.book:ClearAllPoints() page.book:SetPoint("TOPLEFT", x, page.ys[3]) x = x + page.book.Width()
		page.featured.Set(L["My starred enchants"], not byHand and p.featured)
		page.featured:ClearAllPoints() page.featured:SetPoint("TOPLEFT", x, page.ys[3]) x = x + page.featured.Width()
	else page.book.Off() page.featured.Off() end
	page.item:ClearAllPoints()
	page.item:SetPoint("TOPLEFT", x + 2, page.ys[3] - 1)
	page.item:SetShown(#itemGroups() > 0)
	page.items:SetText(#p.items > 0 and L["Items: %s"]:format(table.concat(p.items, " ")) or ("|cff808080" .. L["No single item yet. Pick one, or shift-click any item or recipe while this tab is open."] .. "|r"))
	page.itemDel:SetShown(#p.items > 0)
	for i, c in ipairs(page.closes) do c.Set(w.close[i] ~= "" and w.close[i] or L["(nothing)"], not byHand and (p.close or "") == w.close[i]) end
	flow(page.closes, 5, CHIP_X, page.ys[4])
	for i, ch in ipairs(A.CHANNELS) do page.chans[i].Set(L[ch], tostring(ad.channel or "trade"):lower() == ch) end
	flow(page.chans, #A.CHANNELS, CHIP_X, page.ys[5])

	if not page.own:HasFocus() then page.own:SetText(ad.text or "") end
	page.ownNote:SetText(byHand and ("|cffffd100" .. L["Written by hand. Any choice above builds it again from the choices."] .. "|r") or "")

	-- what people will read
	local ok, len, dropped, filled = pcall(A.Measure, ad.text, nil, ad.module)
	local onSale = ns.Desk.Offer(ns.Lang(), ad.module) ~= ""
	if ok and filled and onSale then
		page.preview:SetText((filled:gsub("[\r\n]+", " ")))
		local sent, leads = A.Results(sel)
		local parts = { ((len > A.MAX) and "|cffff5555" or "|cff40e659") .. L["%d of 255"]:format(len) .. "|r" }
		if (dropped or 0) > 0 then parts[#parts + 1] = "|cffffd100" .. L["%d left out to fit"]:format(dropped) .. "|r" end
		if len > A.MAX then parts[#parts + 1] = L["sent in %d lines"]:format(#ns.Text.split(filled, A.MAX)) end
		parts[#parts + 1] = L["sent %d, requests after %d"]:format(sent, leads)
		page.previewInfo:SetText(table.concat(parts, "  \194\183  "))
	else
		page.preview:SetText("|cffffd100" .. L["Nothing of this advert is on sale right now, so it waits. Switch the service on at the Desk."] .. "|r")
		page.previewInfo:SetText("")
	end
	page.sendThis:SetEnabled(onSale and wait <= 0)
	page.sendThis:SetText(wait > 0 and L["Wait %d s"]:format(math.ceil(wait)) or L["Send this one now"])
	page.watch:SetText(ns.Watch and ns.Watch.Summary() or "")
end
B.Refresh = refresh

UI.AddPage({ minH = 430, id = "adverts", order = 86, title = L["Adverts"], build = build,
	refresh = refresh, status = function() return ns.Watch and ns.Watch.Summary() or "" end })
ns.Listen("WATCH_CHANGED", function()
	if page.frame and page.frame:IsShown() and page.watch then page.watch:SetText(ns.Watch.Summary()) end
end)
