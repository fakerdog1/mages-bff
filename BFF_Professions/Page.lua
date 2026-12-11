-- The Professions tab: how I sell (per profession), orders and craft queue, my recipes, the selected recipe
-- (prices, craft, batch order), the shelf, cooldowns and what was asked for and is not in the book.
local ADDON, X = ...
local BFF = BFF
local L = BFF.L
local UI, Pr = BFF.UI, BFF.Pricing
local call = X.call

BFF.AddStrings("frFR", {
	["Profession"] = "Métier", ["Selling: ON"] = "Vente : OUI", ["Selling: OFF"] = "Vente : NON",
	["Their materials, tips only"] = "Leurs compos, pourboire seul", ["Their materials + my fee"] = "Leurs compos + mon tarif",
	["My materials: cost + my fee"] = "Mes compos : coût + mon tarif", ["From my stock, one price each"] = "De mon étal, un prix pièce",
	["Free"] = "Gratuit", ["Fee:"] = "Tarif :", ["Customers are told:"] = "On dit aux clients :",
	["Orders and craft queue"] = "Commandes et file de fabrication",
	["Nobody is waiting for a craft. Requests in chat land here and on the Desk."] = "Personne n'attend de fabrication. Les demandes du chat arrivent ici et sur le Comptoir.",
	["has not said what"] = "n'a pas dit quoi", ["not in your book"] = "pas dans votre livre", ["your character %s makes it"] = "votre personnage %s le fabrique",
	["ready to hand over"] = "prêt à donner", ["materials ready"] = "compos prêts", ["you lack: %s"] = "il vous manque : %s",
	["they bring the materials"] = "le client apporte les compos", ["on cooldown: %s"] = "en recharge : %s",
	["deposit %s"] = "acompte %s", ["due in %s"] = "dû dans %s", ["late"] = "en retard", ["Craft %d"] = "Fabriquer %d",
	["Chat"] = "Discussion", ["Tell"] = "Prévenir", ["Give"] = "Donner", ["and %d more"] = "et %d de plus", ["To buy for the queue: %s"] = "À acheter pour la file : %s",
	["My recipes (%d)"] = "Mes recettes (%d)", ["Search"] = "Recherche",
	["Search like a customer would: fire prot, mongoose, 16 slot."] = "Cherchez comme un client : protec feu, mangouste, sac 16.",
	["Show"] = "Afficher", ["All"] = "Toutes", ["Can make now"] = "Faisables maintenant", ["Not offered"] = "Non proposées",
	["On my shelf"] = "Sur mon étal", ["Best profit first"] = "Meilleur profit d'abord", ["My other characters"] = "Mes autres personnages",
	["Sell"] = "Vente", ["Recipe"] = "Recette", ["How"] = "Mode", ["Fee"] = "Tarif", ["My mats"] = "Mes compos", ["Done"] = "Faits",
	["Asked"] = "Demandés", ["In bags"] = "En sacs", ["Profit"] = "Profit", ["Materials"] = "Composants",
	["auto"] = "auto", ["theirs"] = "client", ["mine"] = "moi", ["stock"] = "étal",
	["Untick a recipe you know but do not want to sell. Requests for it are then treated like one you cannot do."] = "Décochez une recette que vous connaissez mais ne voulez pas vendre. Ses demandes sont alors traitées comme impossibles.",
	["How this recipe is sold. auto: the profession's rule above. theirs: the customer brings the materials. mine: you supply them. stock: finished goods from your bags."] = "Comment cette recette est vendue. auto : la règle du métier ci-dessus. client : le client apporte les compos. moi : vous les fournissez. étal : objets finis de vos sacs.",
	["Your fee per piece when the customer brings the materials. Empty: the profession's rule."] = "Votre tarif par pièce quand le client apporte les compos. Vide : la règle du métier.",
	["Your full price per piece with your own materials or from stock. Empty: material cost + the profession's fee."] = "Votre prix complet par pièce avec vos compos ou de l'étal. Vide : coût des compos + tarif du métier.",
	["Pieces handed to customers."] = "Pièces remises aux clients.", ["Times it was requested."] = "Nombre de fois demandé.",
	["Finished pieces in your bags, and how many more you can make."] = "Pièces finies dans vos sacs, et combien vous pouvez encore en faire.",
	["Sale price of one make minus its material cost (Auctionator prices, or the ones you typed below)."] = "Prix de vente d'une fabrication moins le coût des compos (prix Auctionator, ou ceux saisis ci-dessous).",
	["can make %d"] = "%d faisable(s)", ["have %d"] = "en sac : %d",
	["Click: select it (prices, craft, order). Shift-click: put its link in the chat line."] = "Clic : la sélectionner (prix, fabrication, commande). Maj-clic : mettre son lien dans la discussion.",
	["Click a recipe to set material prices, craft it or take an order with a deposit."] = "Cliquez une recette pour saisir les prix des compos, la fabriquer ou prendre une commande avec acompte.",
	["Shelf price:"] = "Prix à l'étal :", ["Craft"] = "Fabriquer", ["Order for:"] = "Commande pour :", ["Qty"] = "Qté", ["Deposit"] = "Acompte",
	["Due (h)"] = "Dû (h)", ["Add order"] = "Ajouter", ["Material prices:"] = "Prix des compos :",
	["Shelf:"] = "Étal :", ["Cooldowns:"] = "Recharges :", ["ready"] = "prêt", ["Asked for, not in your book:"] = "Demandés, pas dans votre livre :",
	["Open one of your profession windows once so BFF can read your recipes."] = "Ouvrez une fois une fenêtre de métier pour que BFF puisse lire vos recettes.",
	["Answer for my other characters"] = "Répondre pour mes autres personnages",
	["Requests for things only your other characters make are shown too, marked with the character's name."] = "Les demandes pour ce que seuls vos autres personnages fabriquent sont aussi affichées, avec le nom du personnage.",
	["Cooldown notices"] = "Avis de recharge", ["A line in your chat frame when a tracked cooldown comes off."] = "Une ligne dans votre fenêtre de discussion quand une recharge suivie se termine.",
	["alt: %s"] = "autre perso : %s",
})

local page = { rows = {}, orders = {}, filter = "", show = "all", profChoices = {}, mats = {} }
local ROW_H, ORDER_ROWS, MAT_BOXES = 22, 4, 5
local COL = { offer = 2, icon = 24, name = 46, way = 222, fee = 284, price = 346, done = 410, asked = 446, bags = 484, profit = 566, mats = 636 }
local WAYS = { "theirs", "mine", "stock" }

local function tipOn(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function label(parent, text, font)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	if text then fs:SetText(text) end
	return fs
end
local function button(parent, width, text, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(width, 20)
	b:SetText(text)
	b:SetScript("OnClick", onClick)
	return b
end
-- An amount of money; empty = none. store(copper or nil). Three fields (gold, silver, copper) where there is room
-- (width nil); in a tight row the amount is shown and a click opens the three fields.
local function money(parent, width, store)
	local m
	local function keep(copper)
		copper = (copper and copper > 0) and copper or nil
		if width then m:SetCopper(copper) else m.value = copper end
		if store then store(copper) UI.Refresh() end
	end
	if width then
		m = UI.MoneyButton(parent, width, keep)
	else
		m = UI.MoneyBox(parent, keep, function() UI.Refresh() end)
		m.Show_ = function(copper) m:SetCopper(copper) end
	end
	return m
end
-- A small box. kind "number" -> a number; "text". store(value or nil).
local function box(parent, width, kind, store)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	e:SetSize(width, 18)
	e:SetAutoFocus(false)
	local function commit(self)
		local text = self:GetText() or ""
		local v
		if kind == "number" then v = tonumber(text)
		else v = text ~= "" and text or nil end
		if kind ~= "text" and v and v <= 0 then v = nil end
		e.value = v
		if store then store(v) end
		self:ClearFocus()
		if store then UI.Refresh() end
	end
	e:SetScript("OnEnterPressed", commit)
	e:SetScript("OnEditFocusLost", function(self) if self.dirty then self.dirty = nil commit(self) end end)
	e:SetScript("OnTextChanged", function(self, user) if user then self.dirty = true end end)
	e:SetScript("OnEscapePressed", function(self) self.dirty = nil self:ClearFocus() UI.Refresh() end)
	function e.Show_(v)
		if e.HasFocus and e:HasFocus() then return end
		e.value = v
		e:SetText(v and tostring(v) or "")
	end
	return e
end

local function prof()
	local list = X.myProfs()
	local want = X.db().opt.tab
	for _, pid in ipairs(list) do if pid == want then return pid end end
	return list[1]
end
local function service() local pid = prof() return pid and X.profInfo(pid).service end
local function cfg()
	local s = service()
	BFF.db.prices[s] = BFF.db.prices[s] or { mode = "mats_tip" }
	return BFF.db.prices[s]
end
local function selected()
	local e = page.sel and X.recipe(page.sel)
	return e and e.prof == prof() and e or nil
end

local function linkToChat(e)
	local link = X.link(e)
	if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then ChatEdit_InsertLink(link)
	elseif ChatFrame_OpenChat then ChatFrame_OpenChat(link)
	else BFF.Print(link) end
end
local function matsText(e)
	local parts = {}
	for _, r in ipairs(e.reagents or {}) do parts[#parts + 1] = (r.count or 1) .. " " .. (r.name or (r.id and X.itemName(r.id)) or "?") end
	return table.concat(parts, ", ")
end

local function makeRow(child, i)
	local row = UI.Row(child, ROW_H, i)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("RIGHT")
	row.offer = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.offer:SetSize(20, 20)
	row.offer:SetPoint("LEFT", COL.offer, 0)
	row.offer:SetScript("OnClick", function(self)
		X.db().off[row.e.key] = (not self:GetChecked()) or nil
		BFF.Signal("DESK_CHANGED")
		UI.Refresh()
	end)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", COL.icon, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local function cell(x, w, font)
		local fs = label(row, nil, font)
		fs:SetPoint("LEFT", x, 0)
		fs:SetWidth(w)
		return fs
	end
	row.name = cell(COL.name, COL.way - COL.name - 6, "GameFontHighlight")
	row.way = button(row, 56, "", function()
		local key, now = row.e.key, X.db().way[row.e.key]
		local nextWay = WAYS[1]
		for n, w in ipairs(WAYS) do if w == now then nextWay = WAYS[n + 1] end end
		X.db().way[key] = nextWay
		BFF.Signal("DESK_CHANGED")
		UI.Refresh()
	end)
	row.way:SetPoint("LEFT", COL.way, 0)
	row.fee = money(row, 56, function(c) X.db().fee[row.e.key] = c end)
	row.fee:SetPoint("LEFT", COL.fee + 4, 0)
	row.price = money(row, 56, function(c) X.db().price[row.e.key] = c end)
	row.price:SetPoint("LEFT", COL.price + 4, 0)
	row.done = cell(COL.done, 34)
	row.asked = cell(COL.asked, 36)
	row.bags = cell(COL.bags, 80, "GameFontNormalSmall")
	row.profit = cell(COL.profit, 68)
	row.mats = cell(COL.mats, 100, "GameFontDisableSmall")
	row.mats:SetPoint("RIGHT", -8, 0)
	row.pick = row:CreateTexture(nil, "BACKGROUND")
	row.pick:SetAllPoints()
	row.pick:SetColorTexture(1, 0.82, 0, 0.12)
	row:SetScript("OnMouseUp", function(self)
		if not self.e then return end
		if IsShiftKeyDown and IsShiftKeyDown() then linkToChat(self.e) return end
		page.sel = (not self.e.alt) and self.e.key or nil
		UI.Refresh()
	end)
	row:SetScript("OnEnter", function(self)
		local e = self.e
		if not e then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if not (e.id and GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, e.id)) then
			GameTooltip:SetText(e.name)
			if e.desc then GameTooltip:AddLine(e.desc, 1, 1, 1, true) end
		end
		GameTooltip:AddLine(" ")
		for _, r in ipairs(e.reagents or {}) do
			local have = X.count(r.id)
			GameTooltip:AddLine((r.count or 1) .. " " .. (r.name or "?") .. (have and ("  (" .. L["have %d"]:format(have) .. ")") or ""), 0.8, 0.8, 0.8)
		end
		GameTooltip:AddLine(L["Click: select it (prices, craft, order). Shift-click: put its link in the chat line."], 0.5, 0.5, 0.5, true)
		GameTooltip:Show()
	end)
	return row
end

-- The recipes the list shows: the profession's own, searched and filtered; or the other characters'.
local function listed()
	local pid = prof()
	local list
	if page.show == "alts" then
		list = {}
		for _, e in ipairs(X.book()) do if e.alt then list[#list + 1] = e end end
		table.sort(list, function(a, b) if a.alt ~= b.alt then return a.alt < b.alt end return a.name < b.name end)
	elseif page.show == "profit" then
		list = {}
		for _, r in ipairs(X.ranked(pid)) do list[#list + 1] = r.e end
	else
		list = X.own(pid)
	end
	if page.filter ~= "" then list = X.search(page.filter, list, 400) end
	if page.show == "all" or page.show == "alts" or page.show == "profit" then return list end
	local out = {}
	for _, e in ipairs(list) do
		local keep = (page.show == "can" and (X.canMake(e) or 0) > 0) or (page.show == "off" and X.db().off[e.key])
			or (page.show == "shelf" and e.item and (X.count(e.item) or 0) > 0)
		if keep then out[#out + 1] = e end
	end
	return out
end

local function drawList()
	local list = listed()
	if not page.child then
		page.child = CreateFrame("Frame", nil, page.scroll)
		page.scroll:SetScrollChild(page.child)
	end
	local width = (page.scroll.GetWidth and page.scroll:GetWidth()) or 0
	page.child:SetSize(width > 50 and width or 640, math.max(10, #list * ROW_H + 4))
	local d = X.db()
	for i, e in ipairs(list) do
		local row = page.rows[i] or makeRow(page.child, i)
		page.rows[i] = row
		row.e = e
		local own = not e.alt
		local off = d.off[e.key]
		row.offer:SetShown(own)
		row.way:SetShown(own)
		row.fee:SetShown(own)
		row.price:SetShown(own)
		row.offer:SetChecked(not off)
		row.icon:SetTexture(X.icon(e))
		row.icon:SetDesaturated((off or not own) and true or false)
		row.name:SetText((off or not own) and ("|cff808080" .. e.name .. "|r") or e.name)
		row.way:SetText(L[d.way[e.key] or "auto"])
		row.fee.Show_(d.fee[e.key])
		row.price.Show_(d.price[e.key])
		local dn, a = d.done[e.key] or 0, d.asked[e.key] or 0
		row.done:SetText(own and (dn > 0 and ("x" .. dn) or "|cff606060-|r") or "")
		row.asked:SetText(own and (a > 0 and tostring(a) or "|cff606060-|r") or "")
		local have, can = e.item and X.count(e.item) or 0, own and X.canMake(e) or nil
		local cd = own and X.cooldownLeft(e.key)
		local bags = (have > 0 and ("|cff40e659" .. have .. "|r") or "|cff606060-|r")
		if cd then bags = bags .. "  |cffff9919" .. X.duration(cd) .. "|r"
		elseif can and can > 0 then bags = bags .. "  |cffffffff+" .. can .. "|r" end
		row.bags:SetText(own and bags or "")
		local profit = own and X.profit(e)
		row.profit:SetText(profit and ((profit < 0 and "|cffff4c4c-" or "") .. BFF.Coins(math.abs(profit)) .. (profit < 0 and "|r" or "")) or "")
		row.mats:SetText(own and matsText(e) or L["alt: %s"]:format(e.alt))
		row.pick:SetShown(page.sel == e.key)
		row:Show()
	end
	for i = #list + 1, #page.rows do page.rows[i]:Hide() end
end

local function stateText(job)
	local l, e = job.line, job.e
	if l and not l.item then return "|cffffd100" .. L["has not said what"] .. "|r" end
	if not e then
		local alt = l and (l.alt or X.altFor(l.item, l.label))
		return "|cffff4c4c" .. (alt and L["your character %s makes it"]:format(alt) or L["not in your book"]) .. "|r"
	end
	local parts = {}
	if job.order then
		local o = job.order
		if (o.deposit or 0) > 0 then parts[#parts + 1] = L["deposit %s"]:format(BFF.Coins(o.deposit)) end
		if o.due then parts[#parts + 1] = (o.due > X.now()) and L["due in %s"]:format(X.duration(o.due - X.now())) or ("|cffff4c4c" .. L["late"] .. "|r") end
	end
	if job.crafts <= 0 then
		parts[#parts + 1] = "|cff40e659" .. L["ready to hand over"] .. "|r"
	else
		local c = X.check(e, job.crafts)
		if c.cooldown then parts[#parts + 1] = "|cffff9919" .. L["on cooldown: %s"]:format(X.duration(c.cooldown)) .. "|r"
		elseif #c.missing == 0 then parts[#parts + 1] = "|cff40e659" .. L["materials ready"] .. "|r"
		elseif job.how == "theirs" then
			local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
			if tr and tr.ticket == job.t then parts[#parts + 1] = "|cffffd100" .. X.checkText(X.tradeCheck(job.t)) .. "|r"
			else parts[#parts + 1] = "|cff999999" .. L["they bring the materials"] .. "|r" end
		else parts[#parts + 1] = "|cffff9919" .. L["you lack: %s"]:format(X.shortList(c.missing)) .. "|r" end
	end
	return table.concat(parts, "  ")
end

local function buildPage(f)
	page.frame = f
	page.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
	page.empty:SetPoint("CENTER", 0, 20)
	page.empty:SetWidth(460)
	page.empty:SetText(L["Open one of your profession windows once so BFF can read your recipes."])
	local body = CreateFrame("Frame", nil, f)
	body:SetAllPoints()
	page.body = body

	-- 1. the profession and how it is sold
	page.profBtn = UI.Dropdown(body, 150, nil, page.profChoices, prof, function(v) X.db().opt.tab = v page.sel = nil UI.Refresh() end)
	page.profBtn:SetPoint("TOPLEFT", 0, 0)
	page.sell = button(body, 100, "", function()
		BFF.db.sell[service()] = not BFF.Desk.Sells(service())
		BFF.Signal("DESK_CHANGED")
		UI.Refresh()
	end)
	page.sell:SetSize(100, 22)
	page.sell:SetPoint("LEFT", page.profBtn, "RIGHT", 6, 0)
	page.mode = UI.Dropdown(body, 230, nil, {
		{ "mats_tip", L["Their materials, tips only"] }, { "mats_fee", L["Their materials + my fee"] },
		{ "own_mats", L["My materials: cost + my fee"] }, { "fixed", L["From my stock, one price each"] }, { "free", L["Free"] } },
		function() return cfg().mode end, function(v) cfg().mode = v BFF.Signal("DESK_CHANGED") UI.Refresh() end)
	page.mode:SetPoint("LEFT", page.sell, "RIGHT", 6, 0)
	page.feeLabel = label(body, L["Fee:"])
	page.feeLabel:SetPoint("LEFT", page.mode, "RIGHT", 8, 0)
	page.amount = money(body, nil, function(c) cfg().amount = c BFF.Signal("DESK_CHANGED") end)
	page.amount:SetPoint("LEFT", page.feeLabel, "RIGHT", 8, 0)
	page.says = label(body, nil, "GameFontDisableSmall")
	page.says:SetPoint("LEFT", page.amount, "RIGHT", 10, 0)
	page.says:SetPoint("RIGHT", -4, 0)

	-- 2. orders and craft queue
	local y = UI.Section(body, L["Orders and craft queue"], -30)
	page.ordersTop = y
	page.noOrders = label(body, L["Nobody is waiting for a craft. Requests in chat land here and on the Desk."], "GameFontDisableSmall")
	page.noOrders:SetPoint("TOPLEFT", 4, y - 2)
	for i = 1, ORDER_ROWS do
		local r = UI.Row(body, 20, i)
		r:SetPoint("TOPLEFT", 0, y - (i - 1) * 20)
		r:SetPoint("RIGHT")
		r.who = label(r, nil, "GameFontNormalSmall")
		r.who:SetPoint("LEFT", 4, 0)
		r.who:SetWidth(96)
		r.what = label(r)
		r.what:SetPoint("LEFT", 104, 0)
		r.what:SetWidth(200)
		r.x = button(r, 20, "x", function() if r.job and r.job.order then X.RemoveOrder(r.job.order) end end)
		r.x:SetPoint("RIGHT", -2, 0)
		r.chat = button(r, 64, L["Chat"], function()
			local job = r.job
			if not job then return end
			if job.order then
				local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
				if tr and job.e and job.e.item and TradeFrame and TradeFrame:IsShown() and BFF.KeyOf(tr.name or "") == BFF.KeyOf(job.order.who) then
					X.PlaceItems({ { item = job.e.item, qty = math.min(job.pieces, X.count(job.e.item) or 0) } })
				else
					X.TellPickup(job.order, true)
				end
			else
				BFF.ChatWindows.Open(job.t.name)
			end
		end)
		r.chat:SetPoint("RIGHT", -26, 0)
		-- a plain button: its OnClick is the hardware click the game wants for a craft
		-- or, on their materials when some are still missing, "Ask for mats": one line naming only what is missing
		r.craft = button(r, 84, "", function()
			if r.ask and r.job and r.job.t then BFF.Mats.Ask(r.job.t) UI.Refresh()
			elseif r.job and r.job.e then X.Craft(r.job.e, r.job.crafts) UI.Refresh() end
		end)
		r.craft:SetPoint("RIGHT", r.chat, "LEFT", -4, 0)
		r.state = label(r)
		r.state:SetPoint("LEFT", 310, 0)
		r.state:SetPoint("RIGHT", r.craft, "LEFT", -6, 0)
		page.orders[i] = r
	end
	page.more = label(body, nil, "GameFontDisableSmall")

	-- 3. the book
	page.bookTitle = body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	page.rule = body:CreateTexture(nil, "ARTWORK")
	page.rule:SetHeight(1)
	page.rule:SetColorTexture(1, 0.82, 0, 0.35)
	page.search = CreateFrame("EditBox", nil, body, "InputBoxTemplate")
	page.search:SetSize(160, 20)
	page.search:SetAutoFocus(false)
	page.search:SetScript("OnTextChanged", function(self) page.filter = self:GetText() or "" UI.Refresh() end)
	page.search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	tipOn(page.search, L["Search"], L["Search like a customer would: fire prot, mongoose, 16 slot."])
	page.showBtn = UI.Dropdown(body, 200, L["Show"], { { "all", L["All"] }, { "can", L["Can make now"] }, { "shelf", L["On my shelf"] },
		{ "profit", L["Best profit first"] }, { "off", L["Not offered"] }, { "alts", L["My other characters"] } },
		function() return page.show end, function(v) page.show = v UI.Refresh() end)
	page.heads = {}
	local HEADS = { { "offer", L["Sell"], L["Untick a recipe you know but do not want to sell. Requests for it are then treated like one you cannot do."] },
		{ "name", L["Recipe"] },
		{ "way", L["How"], L["How this recipe is sold. auto: the profession's rule above. theirs: the customer brings the materials. mine: you supply them. stock: finished goods from your bags."] },
		{ "fee", L["Fee"], L["Your fee per piece when the customer brings the materials. Empty: the profession's rule."] },
		{ "price", L["My mats"], L["Your full price per piece with your own materials or from stock. Empty: material cost + the profession's fee."] },
		{ "done", L["Done"], L["Pieces handed to customers."] }, { "asked", L["Asked"], L["Times it was requested."] },
		{ "bags", L["In bags"], L["Finished pieces in your bags, and how many more you can make."] },
		{ "profit", L["Profit"], L["Sale price of one make minus its material cost (Auctionator prices, or the ones you typed below)."] },
		{ "mats", L["Materials"] } }
	for _, h in ipairs(HEADS) do
		local b = CreateFrame("Frame", nil, body)
		b:SetSize(56, 14)
		b.text = label(b, h[2], "GameFontDisableSmall")
		b.text:SetPoint("LEFT")
		b.col = h[1]
		if h[3] then b:EnableMouse(true) tipOn(b, h[2], h[3]) end
		page.heads[#page.heads + 1] = b
	end
	page.scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
	page.scroll:SetScript("OnSizeChanged", function(_, w) if page.child and w and w > 50 then page.child:SetWidth(w) end end)

	-- 4. the selected recipe: shelf price, craft N, a batch order, material prices
	local det = CreateFrame("Frame", nil, body)
	det:SetHeight(44)
	det:SetPoint("BOTTOMLEFT", 0, 44)
	det:SetPoint("BOTTOMRIGHT", 0, 44)
	page.det = det
	page.hint = label(body, L["Click a recipe to set material prices, craft it or take an order with a deposit."], "GameFontDisableSmall")
	page.hint:SetPoint("BOTTOMLEFT", 2, 62)
	page.selName = label(det, nil, "GameFontNormalSmall")
	page.selName:SetPoint("TOPLEFT", 2, -3)
	page.selName:SetWidth(150)
	local shelfLabel = label(det, L["Shelf price:"])
	shelfLabel:SetPoint("TOPLEFT", 156, -3)
	page.shelfPrice = money(det, 62, function(c) local e = selected() if e and e.item then X.setShelfPrice(e.item, c) BFF.Signal("DESK_CHANGED") end end)
	page.shelfPrice:SetPoint("LEFT", shelfLabel, "RIGHT", 8, 0)
	page.craftN = box(det, 26, "number")
	page.craftN:SetPoint("LEFT", page.shelfPrice, "RIGHT", 14, 0)
	-- "craft N": the materials are checked first (X.Craft), the click is the hardware event
	page.craftBtn = button(det, 76, L["Craft"], function()
		local e = selected()
		if e then X.Craft(e, tonumber(page.craftN:GetText()) or 1) UI.Refresh() end
	end)
	page.craftBtn:SetPoint("LEFT", page.craftN, "RIGHT", 4, 0)
	local orderLabel = label(det, L["Order for:"])
	orderLabel:SetPoint("LEFT", page.craftBtn, "RIGHT", 12, 0)
	page.oWho = box(det, 80, "text")
	page.oWho:SetPoint("LEFT", orderLabel, "RIGHT", 8, 0)
	page.oQty = box(det, 28, "number")
	page.oQty:SetPoint("LEFT", page.oWho, "RIGHT", 8, 0)
	tipOn(page.oQty, L["Qty"])
	page.oDeposit = money(det, 56)
	page.oDeposit:SetPoint("LEFT", page.oQty, "RIGHT", 8, 0)
	tipOn(page.oDeposit, L["Deposit"])
	page.oDue = box(det, 28, "number")
	page.oDue:SetPoint("LEFT", page.oDeposit, "RIGHT", 8, 0)
	tipOn(page.oDue, L["Due (h)"])
	page.oAdd = button(det, 70, L["Add order"], function()
		local e = selected()
		if not e then return end
		local o = X.AddOrder(page.oWho:GetText(), e.key, tonumber(page.oQty:GetText()) or 1, page.oDeposit:GetCopper(),
			tonumber(page.oDue:GetText()))
		if o then page.oWho:SetText("") page.oQty:SetText("") page.oDeposit:SetCopper(nil) page.oDue:SetText("") end
	end)
	page.oAdd:SetPoint("LEFT", page.oDue, "RIGHT", 6, 0)
	page.matLabel = label(det, L["Material prices:"], "GameFontDisableSmall")
	page.matLabel:SetPoint("TOPLEFT", 2, -26)
	for i = 1, MAT_BOXES do
		local m = { name = label(det, nil, "GameFontHighlightSmall") }
		m.name:SetPoint("TOPLEFT", 96 + (i - 1) * 132, -26)
		m.name:SetWidth(74)
		m.box = money(det, 50, function(c) if m.id then X.setMatPrice(m.id, c) end end)
		m.box:SetPoint("LEFT", m.name, "RIGHT", 6, 0)
		page.mats[i] = m
	end

	-- 5. shelf, cooldowns, what is asked for and not in the book, two switches
	local function line(y2)
		local fs = label(body, nil, "GameFontDisableSmall")
		fs:SetPoint("BOTTOMLEFT", 2, y2)
		fs:SetPoint("RIGHT", -4, 0)
		return fs
	end
	page.shelf, page.cds, page.missed = line(28), line(14), line(0)
	page.cds:SetPoint("RIGHT", -330, 0)
	local function switch(text, tip, get, set)
		local c = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
		c:SetSize(20, 20)
		c.label = label(c, text, "GameFontDisableSmall")
		c.label:SetPoint("LEFT", c, "RIGHT", 0, 0)
		c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) X.forget() end)
		c.get = get
		tipOn(c, text, tip)
		return c
	end
	page.altSwitch = switch(L["Answer for my other characters"], L["Requests for things only your other characters make are shown too, marked with the character's name."],
		function() return X.db().opt.alts ~= false end, function(v) X.db().opt.alts = v end)
	page.altSwitch:SetPoint("BOTTOMRIGHT", -300, 10)
	page.cdSwitch = switch(L["Cooldown notices"], L["A line in your chat frame when a tracked cooldown comes off."],
		function() return X.db().opt.cdNotice ~= false end, function(v) X.db().opt.cdNotice = v end)
	page.cdSwitch:SetPoint("BOTTOMRIGHT", -120, 10)
end

local function refreshPage()
	if not page.frame then return end
	local pid = prof()
	page.empty:SetShown(not pid)
	page.body:SetShown(pid ~= nil)
	if not pid then return end
	local lang, d = BFF.Lang(), X.db()
	-- the profession switcher: this character's professions
	for i = #page.profChoices, 1, -1 do page.profChoices[i] = nil end
	for _, id in ipairs(X.myProfs()) do page.profChoices[#page.profChoices + 1] = { id, X.profTitle(id, d.profs[id].name) .. " (" .. #X.own(id) .. ")" } end
	page.profBtn.Update()
	local on = BFF.Desk.Sells(service())
	page.sell:SetText(on and ("|cff40e659" .. L["Selling: ON"] .. "|r") or ("|cffff4c4c" .. L["Selling: OFF"] .. "|r"))
	page.mode.Update()
	local p = cfg()
	local needsFee = p.mode == "mats_fee" or p.mode == "own_mats" or p.mode == "fixed"
	page.feeLabel:SetShown(needsFee)
	page.amount:SetShown(needsFee)
	page.amount.Show_(p.amount)
	page.says:SetText(L["Customers are told:"] .. " \"" .. Pr.phrase(p, lang) .. "\"")

	-- orders and craft queue (every profession: it is one queue)
	local jobs = X.queue()
	page.noOrders:SetShown(#jobs == 0)
	local shown = math.min(#jobs, ORDER_ROWS)
	local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
	for i, r in ipairs(page.orders) do
		local job = jobs[i]
		r:SetShown(job ~= nil)
		r.job = job
		if job then
			r.who:SetText(job.who)
			local what = job.e and job.e.name or (job.line and X.describe(job.line, lang)) or "?"
			r.what:SetText((job.pieces > 1 and (job.pieces .. " x ") or "") .. (job.line and not job.line.item and L["Craft?"] or what))
			r.state:SetText(stateText(job))
			r.craft:SetShown(job.e ~= nil and job.crafts > 0)
			r.ask = job.e and job.t and job.how == "theirs" and job.crafts > 0 and not (tr and tr.ticket == job.t)
				and #X.check(job.e, job.crafts).missing > 0 and BFF.Mats and BFF.Mats.AskLine(job.t, job.t.lang) ~= nil or false
			r.craft:SetText(r.ask and L["Ask for mats"] or L["Craft %d"]:format(job.crafts))
			r.x:SetShown(job.order ~= nil)
			local give = job.order and tr and TradeFrame and TradeFrame:IsShown() and BFF.KeyOf(tr.name or "") == BFF.KeyOf(job.order.who)
			r.chat:SetText(job.order and (give and L["Give"] or L["Tell"]) or L["Chat"])
		end
	end
	local y = page.ordersTop - math.max(1, shown) * 20
	local needs = X.queueNeeds()
	local more = {}
	if #jobs > ORDER_ROWS then more[#more + 1] = L["and %d more"]:format(#jobs - ORDER_ROWS) end
	if #needs > 0 then more[#more + 1] = "|cffff9919" .. L["To buy for the queue: %s"]:format(X.shortList(needs)) .. "|r" end
	page.more:ClearAllPoints()
	page.more:SetPoint("TOPLEFT", 4, y - 2)
	page.more:SetPoint("RIGHT", -4, 0)
	page.more:SetText(table.concat(more, "   "))
	if #more > 0 then y = y - 14 end

	-- the book
	y = y - 10
	page.bookTitle:ClearAllPoints()
	page.bookTitle:SetPoint("TOPLEFT", 2, y)
	page.bookTitle:SetText(L["My recipes (%d)"]:format(#X.own(pid)))
	page.showBtn:ClearAllPoints()
	page.showBtn:SetPoint("TOPRIGHT", -2, y + 4)
	page.search:ClearAllPoints()
	page.search:SetPoint("RIGHT", page.showBtn, "LEFT", -10, 0)
	page.showBtn.Update()
	page.rule:ClearAllPoints()
	page.rule:SetPoint("TOPLEFT", 0, y - 19)
	page.rule:SetPoint("TOPRIGHT", 0, y - 19)
	y = y - 24
	for _, h in ipairs(page.heads) do
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", COL[h.col] + (h.col == "offer" and 0 or 2), y)
	end
	page.scroll:ClearAllPoints()
	page.scroll:SetPoint("TOPLEFT", 0, y - 16)
	page.scroll:SetPoint("BOTTOMRIGHT", -26, 92)
	drawList()

	-- the selected recipe
	local e = selected()
	page.det:SetShown(e ~= nil)
	page.hint:SetShown(e == nil)
	if e then
		page.selName:SetText(e.name .. (e.makes > 1 and (" (x" .. e.makes .. ")") or ""))
		page.shelfPrice.Show_(e.item and d.shelf[e.item] and d.shelf[e.item].price)
		page.shelfPrice:SetShown(e.item ~= nil)
		for i, m in ipairs(page.mats) do
			local r = e.reagents[i]
			m.id = r and r.id or nil
			m.name:SetShown(m.id ~= nil)
			m.box:SetShown(m.id ~= nil)
			if m.id then
				local price, from = X.matPrice(m.id)
				m.name:SetText(r.name or X.itemName(r.id) or ("#" .. r.id))
				-- a typed price is shown as typed; Auctionator's is shown in the tooltip-grey of the label
				m.box.Show_(from == "typed" and price or nil)
				if from == "auction" then m.name:SetText((r.name or "?") .. " |cff808080" .. Pr.money(price, "en") .. "|r") end
			end
		end
	end

	-- shelf, cooldowns, asked for and not in the book
	local parts = {}
	for i, s in ipairs(X.shelf()) do
		if i <= 6 then parts[#parts + 1] = s.e.name .. " x" .. s.count .. (s.price and (" (" .. BFF.Coins(s.price) .. ")") or "") end
	end
	page.shelf:SetText(#parts > 0 and (L["Shelf:"] .. "  |cffffffff" .. table.concat(parts, ",  ") .. "|r") or "")
	parts = {}
	for i, c in ipairs(X.cooldowns()) do
		if i <= 5 then
			parts[#parts + 1] = (c.mine and "" or (c.who .. " - ")) .. tostring(c.name) .. ": "
				.. (c.left <= 0 and ("|cff40e659" .. L["ready"] .. "|r") or ("|cffff9919" .. X.duration(c.left) .. "|r"))
		end
	end
	page.cds:SetText(#parts > 0 and (L["Cooldowns:"] .. "  |cffffffff" .. table.concat(parts, ",  ") .. "|r") or "")
	local missed = {}
	for key, m in pairs(d.missed) do
		if type(m) == "table" and not X.recipe(key) then missed[#missed + 1] = m else d.missed[key] = nil end
	end
	table.sort(missed, function(a, b) if (a.n or 0) ~= (b.n or 0) then return (a.n or 0) > (b.n or 0) end return tostring(a.label) < tostring(b.label) end)
	parts = {}
	for i = 1, math.min(5, #missed) do
		local m = missed[i]
		parts[i] = tostring(m.label) .. " x" .. (m.n or 0) .. (m.alt and (" (" .. m.alt .. ")") or "")
	end
	page.missed:SetText(#parts > 0 and (L["Asked for, not in your book:"] .. "  |cffffd100" .. table.concat(parts, ",  ") .. "|r") or "")
	page.altSwitch:SetChecked(page.altSwitch.get())
	page.cdSwitch:SetChecked(page.cdSwitch.get())
end

X.page = page
X.module.buildPage = buildPage
X.module.refreshPage = refreshPage
BFF.RegisterModule(X.module)
BFF.Professions = BFF.modules[X.MODULE]
