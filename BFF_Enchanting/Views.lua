-- Enchanter's BFF, the two other views of the Enchanting tab: the shopping list, and prices with the options.
-- No secure button lives in the BFF window (it could then not be closed in combat): "Cast on my gear" arms the
-- small floating button of Bar.lua instead.
local ADDON, E = ...
local BFF = BFF
local L = BFF.L
local UI = BFF.UI
local db = E.db

BFF.AddStrings("frFR", {
	["Enchants I want materials for"] = "Enchantements pour lesquels je veux des compos",
	["To buy"] = "À acheter", ["Need"] = "Besoin", ["Buy"] = "Acheter", ["Each"] = "Pièce", ["Want"] = "Voulus", ["Cost"] = "Coût",
	["Nothing to buy. Set how many of an enchant you want with + on the left."] = "Rien à acheter. Indiquez à gauche, avec +, combien de chaque enchantement vous voulez.",
	["Total to buy: %s"] = "Total à acheter : %s", ["Total to buy: a price is missing"] = "Total à acheter : il manque un prix",
	["Search all at the auction house"] = "Tout chercher à l'hôtel des ventes",
	["Open the auction house to search for these."] = "Ouvrez l'hôtel des ventes pour chercher ces objets.",
	["Find"] = "Chercher", ["Search the auction house for this material."] = "Cherche ce composant à l'hôtel des ventes.",
	["Cast on my gear"] = "Lancer sur mon équipement",
	["Shows a button for this enchant in the middle of the screen: click it, then click the item on your character or in your bags."] = "Affiche un bouton pour cet enchantement au milieu de l'écran : cliquez-le, puis cliquez l'objet sur votre personnage ou dans vos sacs.",
	["Mine"] = "Moi", ["One more cast to gather materials for."] = "Un lancer de plus pour lequel réunir les compos.",
	["One cast fewer."] = "Un lancer de moins.",
	["Material prices"] = "Prix des composants", ["Options"] = "Options", ["Material"] = "Composant", ["Price each"] = "Prix pièce",
	["Auctionator is loaded: prices come from its last scan. Type a price only for what it does not know."] = "Auctionator est chargé : les prix viennent de son dernier scan. Tapez un prix seulement pour ce qu'il ne connaît pas.",
	["Auctionator is not loaded: type what each material costs you."] = "Auctionator n'est pas chargé : tapez ce que chaque composant vous coûte.",
	["Only invite on their own for starred enchants"] = "N'inviter automatiquement que pour les enchantements étoilés",
	["A request in public chat for an enchant without a star is still listed on the Desk; nobody is invited until you accept it."] = "Une demande en canal public pour un enchantement sans étoile reste listée sur le Comptoir ; personne n'est invité tant que vous ne l'acceptez pas.",
	["Advertise only what I can cast now"] = "N'annoncer que ce que je peux lancer maintenant",
	["Let customers browse with !ench"] = "Parcourir mes enchants avec !ench",
	["Preview whisper replies"] = "Tester les réponses privées",
	["Preview all slots"] = "Toutes les pièces",
	["My book"] = "Mon livre",
	["Show every slot and every page of your current whisper menu in your own chat. Nothing is sent."] =
		"Affiche toutes les pièces et toutes les pages du menu dans votre discussion. Aucun message envoyé.",
	["Open your full scanned book in Shopper's BFF with prices and materials. Orders are disabled."] =
		"Affiche tout votre livre dans Shopper's BFF avec les prix et les composants. Les commandes sont désactivées.",
	["Preview the two !ench messages and five searches in your own chat. Nothing is sent. Try /bff test !boots for one search."] =
		"Affiche les deux messages de !ench et cinq recherches dans votre discussion. Rien n'est envoyé. Essayez /bff test !bottes pour une seule recherche.",
	["Adds !ench to your offer. Two private replies explain browsing and the cart. Buyers use !add to save an enchant, !mats to total materials and !checkout to request one invite."] =
		"Ajoute !ench à votre offre. Deux réponses privées expliquent la recherche et le panier. Les clients utilisent !ajouter pour garder un enchantement, !compos pour le total et !commander pour demander une invitation.",
	["Link my Enchanting book in my advert"] = "Lier mon livre d'Enchantement dans mon annonce",
	["The advert says [Enchanting] as a link customers can click to browse your book, in place of the word 'enchants'. Open your book once so the link is saved. {book} puts the same link anywhere in a text."] = "L'annonce affiche [Enchantement] en lien cliquable pour parcourir votre livre, à la place du mot « enchantements ». Ouvrez votre livre une fois pour enregistrer le lien. {book} place ce même lien n'importe où dans un texte.",
	["Your advert and {featured} name enchants only while your bags hold their materials."] = "Votre annonce et {featured} ne citent des enchantements que tant que vos sacs contiennent leurs compos.",
	["Quote both ways: their materials, or mine"] = "Donner les deux prix : leurs compos, ou les miens",
	["When the cost of the materials is known and the customer has not said who brings them: \"your mats, tips welcome. my mats: 4g 50s\"."] = "Quand le coût des compos est connu et que le client n'a pas dit qui les apporte : « vos compos, pourboire bienvenu. mes compos : 4po 50pa ».",
	["My fee on top of my materials:"] = "Mon tarif en plus de mes compos :",
	["Added to the cost of the materials when a customer wants yours and the general rule is not \"My materials + my fee\"."] = "Ajouté au coût des compos quand un client veut les vôtres et que la règle générale n'est pas « Mes compos + mon tarif ».",
	["and %d more"] = "et %d de plus",
})

local view = { shop = { rows = {}, buys = {} }, prices = { rows = {}, checks = {} } }
local ROW_H = 22

local function text(parent, font, x, w, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	fs:SetPoint("LEFT", x, 0)
	if w then fs:SetWidth(w) end
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	return fs
end
local function button(parent, w, label, tipTitle, tipText)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 18)
	b:SetText(label)
	if tipTitle then E.tipOn(b, tipTitle, tipText) end
	return b
end
local function scroller(parent)
	local s = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
	s.child = CreateFrame("Frame", nil, s)
	s.child:SetSize(300, 10)
	s:SetScrollChild(s.child)
	s:SetScript("OnSizeChanged", function(self, w) if w and w > 50 then self.child:SetWidth(w) end end)
	return s
end
local function fit(s, rows)
	local w = s:GetWidth()
	w = tonumber(w) or 0
	s.child:SetSize(w > 50 and w or 300, math.max(10, rows * ROW_H + 4))
end
local function coins(copper) return copper and BFF.Coins(copper) or "|cff606060-|r" end

-- ---------------------------------------------------------------------------------------------
-- Shopping list. Left: every enchant with how many you want. Right: what that makes you buy.
local function buildShop(v)
	local s = view.shop
	local left = CreateFrame("Frame", nil, v)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMRIGHT", v, "BOTTOM", -8, 0)
	local right = CreateFrame("Frame", nil, v)
	right:SetPoint("TOPLEFT", v, "TOP", 8, 0)
	right:SetPoint("BOTTOMRIGHT")
	local y = UI.Section(left, L["Enchants I want materials for"], 0)
	s.scroll = scroller(left)
	s.scroll:SetPoint("TOPLEFT", 0, y)
	s.scroll:SetPoint("BOTTOMRIGHT", -26, 0)
	y = UI.Section(right, L["To buy"], 0)
	s.heads = CreateFrame("Frame", nil, right)
	s.heads:SetHeight(14)
	s.heads:SetPoint("TOPLEFT", 0, y)
	s.heads:SetPoint("RIGHT")
	text(s.heads, "GameFontDisableSmall", 4):SetText(L["Material"])
	text(s.heads, "GameFontDisableSmall", 160):SetText(L["Need"])
	text(s.heads, "GameFontDisableSmall", 200):SetText(L["In bags"])
	text(s.heads, "GameFontDisableSmall", 250):SetText(L["Buy"])
	text(s.heads, "GameFontDisableSmall", 290):SetText(L["Cost"])
	s.buyTop = y - 16
	s.right = right
	s.none = right:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	s.none:SetPoint("TOPLEFT", 4, y - 2)
	s.none:SetPoint("RIGHT", -4, 0)
	s.none:SetJustifyH("LEFT")
	s.none:SetText(L["Nothing to buy. Set how many of an enchant you want with + on the left."])
	s.total = right:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	s.total:SetPoint("BOTTOMLEFT", 4, 28)
	s.more = right:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	s.more:SetPoint("BOTTOMLEFT", 4, 48)
	s.all = button(right, 240, L["Search all at the auction house"], L["Search all at the auction house"], L["Open the auction house to search for these."])
	s.all:SetHeight(22)
	s.all:SetPoint("BOTTOMLEFT", 0, 0)
	s.all:SetScript("OnClick", function()
		local names = {}
		for _, m in ipairs((E.Shopping())) do
			if m.buy > 0 then names[#names + 1] = m.name end
		end
		if not E.SearchAH(names) then BFF.Print(L["Open the auction house to search for these."]) end
	end)
end

local function wantRow(child, i)
	local row = UI.Row(child, ROW_H, i)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("RIGHT")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", 2, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = text(row, "GameFontHighlight", 24, 170)
	row.minus = button(row, 20, "-", L["Want"], L["One cast fewer."])
	row.minus:SetPoint("LEFT", 198, 0)
	row.count = text(row, "GameFontNormal", 220, 22, "CENTER")
	row.plus = button(row, 20, "+", L["Want"], L["One more cast to gather materials for."])
	row.plus:SetPoint("LEFT", 244, 0)
	local function bump(by)
		if not row.recipe then return end
		E.Want(row.recipe.key, E.Want(row.recipe.key) + by)
		UI.Refresh()
	end
	row.minus:SetScript("OnClick", function() bump(-1) end)
	row.plus:SetScript("OnClick", function() bump(1) end)
	row.cost = text(row, "GameFontHighlightSmall", 270, 70)
	row.cast = button(row, 44, L["Mine"], L["Cast on my gear"],
		L["Shows a button for this enchant in the middle of the screen: click it, then click the item on your character or in your bags."])
	row.cast:SetPoint("RIGHT", -2, 0)
	row.cast:SetScript("OnClick", function() if row.recipe and E.ArmSelfCast then E.ArmSelfCast(row.recipe) end end)
	return row
end
local function buyRow(parent, i, top)
	local row = UI.Row(parent, ROW_H, i)
	row:SetPoint("TOPLEFT", 0, top - (i - 1) * ROW_H)
	row:SetPoint("RIGHT")
	row.name = text(row, "GameFontHighlightSmall", 4, 152)
	row.need = text(row, "GameFontHighlightSmall", 160, 36)
	row.have = text(row, "GameFontHighlightSmall", 200, 46)
	row.buy = text(row, "GameFontNormalSmall", 250, 36)
	row.cost = text(row, "GameFontHighlightSmall", 290, 70)
	row.find = button(row, 60, L["Find"], L["Find"], L["Search the auction house for this material."])
	row.find:SetPoint("RIGHT", -2, 0)
	row.find:SetScript("OnClick", function()
		if row.item and not E.SearchAH({ row.item.name }) then BFF.Print(L["Open the auction house to search for these."]) end
	end)
	return row
end

local BUY_ROWS = 10
local function refreshShop()
	local s = view.shop
	-- wanted ones first, then the book's own order
	local list, rest = {}, {}
	for _, r in ipairs(E.known()) do
		if E.Want(r.key) > 0 then list[#list + 1] = r else rest[#rest + 1] = r end
	end
	for _, r in ipairs(rest) do list[#list + 1] = r end
	fit(s.scroll, #list)
	for i, recipe in ipairs(list) do
		local row = s.rows[i] or wantRow(s.scroll.child, i)
		s.rows[i] = row
		row.recipe = recipe
		local n = E.Want(recipe.key)
		local label = E.say(recipe.key, BFF.Lang())
		row.icon:SetTexture(E.spellIcon(recipe.id))
		row.name:SetText(label:sub(1, 1):upper() .. label:sub(2))
		row.count:SetText(n > 0 and tostring(n) or "|cff6060600|r")
		row.minus:SetEnabled(n > 0)
		row.cost:SetText(coins(E.Cost(recipe)))
		row.tipTitle, row.tipText = recipe.name, table.concat(E.reagentText(recipe, true), "\n")
		row:Show()
	end
	for i = #list + 1, #s.rows do s.rows[i]:Hide() end
	local buy, total = E.Shopping()
	s.none:SetShown(#buy == 0)
	s.heads:SetShown(#buy > 0)
	for i = 1, math.max(BUY_ROWS, #s.buys) do
		local m = i <= BUY_ROWS and buy[i] or nil
		local row = s.buys[i]
		if m and not row then
			row = buyRow(s.right, i, s.buyTop)
			s.buys[i] = row
		end
		if row then
			row:SetShown(m ~= nil)
			row.item = m
			if m then
				row.name:SetText(tostring(m.name))
				row.need:SetText(tostring(m.need))
				row.have:SetText(tostring(m.have))
				row.buy:SetText(m.buy > 0 and ("|cffff9919" .. m.buy .. "|r") or "|cff40e6590|r")
				row.cost:SetText(m.buy > 0 and coins(m.cost) or "")
				row.find:SetShown(m.buy > 0)
			end
		end
	end
	s.more:SetText(#buy > BUY_ROWS and L["and %d more"]:format(#buy - BUY_ROWS) or "")
	local anyBuy = false
	for _, m in ipairs(buy) do anyBuy = anyBuy or m.buy > 0 end
	s.total:SetText(not anyBuy and "" or (total and L["Total to buy: %s"]:format(BFF.Coins(total)) or L["Total to buy: a price is missing"]))
	s.all:SetShown(anyBuy)
	s.all:SetEnabled(E.AHOpen())
end

-- ---------------------------------------------------------------------------------------------
-- Prices and options. Left: what each material costs. Right: the module's switches.
local OPTIONS = {
	{ "starOnly", "Only invite on their own for starred enchants",
		"A request in public chat for an enchant without a star is still listed on the Desk; nobody is invited until you accept it." },
	{ "linkBook", "Link my Enchanting book in my advert",
		"The advert says [Enchanting] as a link customers can click to browse your book, in place of the word 'enchants'. Open your book once so the link is saved. {book} puts the same link anywhere in a text." },
	{ "browse", "Let customers browse with !ench",
		"Adds !ench to your offer. Two private replies explain browsing and the cart. Buyers use !add to save an enchant, !mats to total materials and !checkout to request one invite." },
	{ "castNow", "Advertise only what I can cast now", "Your advert and {featured} name enchants only while your bags hold their materials." },
	{ "twoOffers", "Quote both ways: their materials, or mine",
		"When the cost of the materials is known and the customer has not said who brings them: \"your mats, tips welcome. my mats: 4g 50s\"." },
}
local function buildPrices(v)
	local p = view.prices
	local left = CreateFrame("Frame", nil, v)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMRIGHT", v, "BOTTOM", -8, 0)
	local right = CreateFrame("Frame", nil, v)
	right:SetPoint("TOPLEFT", v, "TOP", 8, 0)
	right:SetPoint("BOTTOMRIGHT")
	local y = UI.Section(left, L["Material prices"], 0)
	p.source = left:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	p.source:SetPoint("TOPLEFT", 4, y)
	p.source:SetPoint("RIGHT", -4, 0)
	p.source:SetJustifyH("LEFT")
	p.source:SetHeight(24)
	p.scroll = scroller(left)
	p.scroll:SetPoint("TOPLEFT", 0, y - 28)
	p.scroll:SetPoint("BOTTOMRIGHT", -26, 0)
	y = UI.Section(right, L["Options"], 0)
	for i, o in ipairs(OPTIONS) do
		local c = CreateFrame("CheckButton", nil, right, "UICheckButtonTemplate")
		c:SetSize(22, 22)
		c:SetPoint("TOPLEFT", 0, y - (i - 1) * 26)
		c.label = right:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		c.label:SetPoint("LEFT", c, "RIGHT", 4, 0)
		c.label:SetText(L[o[2]])
		c.key = o[1]
		c:SetScript("OnClick", function(self)
			db().opt[self.key] = self:GetChecked() and true or false
			BFF.Signal("DESK_CHANGED")
			UI.Refresh()
		end)
		E.tipOn(c, L[o[2]], L[o[3]])
		p.checks[i] = c
	end
	y = y - #OPTIONS * 26 - 6
	p.feeLabel = right:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	p.feeLabel:SetPoint("TOPLEFT", 4, y)
	p.feeLabel:SetText(L["My fee on top of my materials:"])
	p.fee = E.moneyBox(right, nil, function(c) db().opt.ownFee = c end)
	p.fee:SetPoint("TOPLEFT", p.feeLabel, "BOTTOMLEFT", 0, -5)
	p.fee:Tip(L["My fee on top of my materials:"],
		L["Added to the cost of the materials when a customer wants yours and the general rule is not \"My materials + my fee\"."])
	if E.Browse then
		local preview = button(right, 206, L["Preview whisper replies"], L["Preview whisper replies"],
			L["Preview the two !ench messages and five searches in your own chat. Nothing is sent. Try /bff test !boots for one search."])
		preview:SetPoint("TOPLEFT", p.fee, "BOTTOMLEFT", 0, -14)
		preview:SetScript("OnClick", function() E.Browse.Preview() end)
		local all = button(right, 122, L["Preview all slots"], L["Preview all slots"],
			L["Show every slot and every page of your current whisper menu in your own chat. Nothing is sent."])
		all:SetPoint("TOPLEFT", preview, "BOTTOMLEFT", 0, -6)
		all:SetScript("OnClick", function() E.Browse.Preview("all") end)
		local shopper = SlashCmdList and SlashCmdList.BFFSHOPPER
		if shopper then
			local book = button(right, 80, L["My book"], L["My book"],
				L["Open your full scanned book in Shopper's BFF with prices and materials. Orders are disabled."])
			book:SetPoint("LEFT", all, "RIGHT", 4, 0)
			book:SetScript("OnClick", function() shopper("booktest") end)
		end
	end
end
local function priceRow(child, i)
	local row = UI.Row(child, ROW_H, i)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("RIGHT")
	row.name = text(row, "GameFontHighlightSmall", 4, 170)
	row.have = text(row, "GameFontDisableSmall", 178, 50)
	row.ah = text(row, "GameFontHighlightSmall", 232, 90)
	row.box = E.moneyBox(row, 86, function(c) if row.item then E.SetPrice(row.item.id, c) end end)
	row.box:SetPoint("LEFT", 236, 0)
	return row
end
local function refreshPrices()
	local p = view.prices
	p.source:SetText(E.HasAuctionator() and L["Auctionator is loaded: prices come from its last scan. Type a price only for what it does not know."]
		or L["Auctionator is not loaded: type what each material costs you."])
	local list = E.Reagents()
	fit(p.scroll, #list)
	for i, m in ipairs(list) do
		local row = p.rows[i] or priceRow(p.scroll.child, i)
		p.rows[i] = row
		row.item = m
		row.name:SetText(m.name)
		row.have:SetText("x" .. m.have)
		local fromAH = m.source == "ah"
		row.ah:SetText(fromAH and BFF.Coins(m.price) or "")
		row.box:SetShown(not fromAH)
		row.box.Show_(db().matPrice[m.id])
		row:Show()
	end
	for i = #list + 1, #p.rows do p.rows[i]:Hide() end
	for _, c in ipairs(p.checks) do c:SetChecked(E.opt(c.key) and true or false) end
	p.fee.Show_(tonumber(E.opt("ownFee")))
end

function E.BuildViews(f, page)
	for _, id in ipairs({ "shop", "prices" }) do
		local v = CreateFrame("Frame", nil, f)
		v:SetPoint("TOPLEFT", 0, -26)
		v:SetPoint("BOTTOMRIGHT")
		v:Hide()
		page.views[id] = v
	end
	buildShop(page.views.shop)
	buildPrices(page.views.prices)
end
function E.RefreshView(id)
	if id == "shop" then refreshShop() elseif id == "prices" then refreshPrices() end
end
