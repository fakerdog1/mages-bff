-- The Materials view of a conversation window: what this customer's order takes, what is here already and what is
-- still missing, in place of the conversation (the two tabs above it switch). Under the list: the missing ones to the
-- auction house (Auctionator when it is loaded), and the list to the customer. It is there for every customer; with
-- nothing on the order that takes materials it says so.
local ADDON, ns = ...
local L = ns.L
local P = {}
ns.MatsPanel = P

ns.AddStrings("frFR", {
	["They bring"] = "Le client apporte", ["From your bags"] = "De vos sacs",
	["Received, and not for anything on their order"] = "Reçu, et pour rien de sa commande",
	["Nothing on their order takes materials. Put an enchant or a craft on it and what it takes is listed here."] =
		"Rien de sa commande ne demande de compos. Ajoutez un enchantement ou une fabrication et ce qu'il faut s'affiche ici.",
	["Auctionator"] = "Auctionator", ["Auction house"] = "Hôtel des ventes", ["Send to customer"] = "Envoyer au client",
	["Find the missing materials at the auction house"] = "Trouver les compos manquantes à l'hôtel des ventes",
	["At the auction house: Auctionator searches for everything still missing, with the amounts. Anywhere else: the list is saved in Auctionator under this customer's name, and searched by itself when you open the auction house."] =
		"À l'hôtel des ventes : Auctionator cherche tout ce qui manque encore, avec les quantités. Ailleurs : la liste est enregistrée dans Auctionator au nom de ce client, et cherchée toute seule quand vous ouvrez l'hôtel des ventes.",
	["At an open auction house: searches for the first missing material. With the Auctionator addon, for all of them at once."] =
		"Hôtel des ventes ouvert : cherche la première compo manquante. Avec l'addon Auctionator, toutes à la fois.",
	["The materials go to this customer as item links: in party chat when they are in your group, whispered otherwise. Only what is still missing once part of it arrived."] =
		"Les compos partent vers ce client en liens d'objets : dans le groupe s'il est dans votre groupe, en chuchotement sinon. Seulement ce qui manque encore si une partie est arrivée.",
	["Auctionator is searching for what is missing."] = "Auctionator cherche ce qui manque.",
	["Saved in Auctionator as \"%s\". Open the auction house: it is searched by itself."] = "Enregistré dans Auctionator : « %s ». Ouvrez l'hôtel des ventes : la recherche part toute seule.",
	["Nothing to buy: nothing is missing."] = "Rien à acheter : il ne manque rien.",
	["The game is still loading a name. Press again in a moment."] = "Le jeu charge encore un nom. Recommencez dans un instant.",
	["Open the auction house first. (With the Auctionator addon the list can be saved from anywhere.)"] = "Ouvrez d'abord l'hôtel des ventes. (Avec l'addon Auctionator, la liste s'enregistre de partout.)",
	["Auctionator did not take the list."] = "Auctionator n'a pas pris la liste.",
	["Searched for the first one. With the Auctionator addon all are searched at once."] = "Premier objet cherché. Avec l'addon Auctionator, tous sont cherchés à la fois.",
	["Sent: %s"] = "Envoyé : %s",
	["Still to buy: about %s"] = "Reste à acheter : environ %s",
	["Click, with the auction house open: search for this one. Shift-click: its link in your chat line."] =
		"Clic, hôtel des ventes ouvert : chercher celui-ci. Maj-clic : son lien dans votre ligne de chat.",
	["price by Auctionator's last scan: %s each"] = "prix au dernier scan d'Auctionator : %s pièce",
})

local ROW_H, FOOT = 20, 42
local ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if r[1] then return unpack(r, 2) end
end
local function iconOf(id)
	return id and (call(C_Item and C_Item.GetItemIconByID, id) or call(GetItemIcon, id)) or ICON
end

local SAID = {
	search = { "Auctionator is searching for what is missing.", 0.25, 0.9, 0.35 },
	list = { "Saved in Auctionator as \"%s\". Open the auction house: it is searched by itself.", 0.25, 0.9, 0.35 },
	none = { "Nothing to buy: nothing is missing.", 0.25, 0.9, 0.35 },
	browse = { "Searched for the first one. With the Auctionator addon all are searched at once.", 1, 0.82, 0 },
	names = { "The game is still loading a name. Press again in a moment.", 1, 0.82, 0 },
	closed = { "Open the auction house first. (With the Auctionator addon the list can be saved from anywhere.)", 1, 0.6, 0.1 },
	error = { "Auctionator did not take the list.", 1, 0.4, 0.4 },
}
local function say(p, text, r, g, b)
	p.said, p.saidAt = text, GetTime and GetTime() or 0
	p.msg:SetText(text)
	p.msg:SetTextColor(r or 1, g or 0.82, b or 0)
end
local function buy(p, list)
	local how, name = ns.Auction.Buy(p.owner.short or "?", list, p.owner.key)
	local s = SAID[how] or SAID.error
	say(p, L[s[1]]:format(name or ""), s[2], s[3], s[4])
	return L[s[1]]:format(name or "")
end
-- The same from the icon in the conversation window (small or large): what is still missing of their order to the
-- auction house. Returns what happened, in words.
function P.Shop(p)
	local t = ns.Desk.FindByUnitName(p.owner.key)
	return buy(p, ns.Mats.Sheet(t and t.stage ~= "done" and t or nil).buy)
end

local function makeRow(p, i)
	local row = CreateFrame("Button", nil, p)
	row:SetHeight(ROW_H - 1)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", 3, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.count:SetPoint("RIGHT", -5, 0)
	row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.price:SetPoint("RIGHT", -62, 0)
	row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.label:SetJustifyH("LEFT")
	row.label:SetWordWrap(false)
	row:SetScript("OnClick", function(self)
		local e = self.entry
		if not e then return end
		local link = ns.Mats.ItemLink(e.id)
		if IsShiftKeyDown and IsShiftKeyDown() then
			local insert = (type(ChatFrameUtil) == "table" and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
			if link and insert then pcall(insert, link) end
			return
		end
		if not ns.Auction.IsOpen() then return say(p, L["Open the auction house first. (With the Auctionator addon the list can be saved from anywhere.)"], 1, 0.6, 0.1) end
		local short = math.max(0, (e.need or e.count or 1) - (e.have or 0))
		buy(p, { { id = e.id, name = e.name, count = short > 0 and short or (e.need or e.count or 1) } })
	end)
	row:SetScript("OnEnter", function(self)
		local e = self.entry
		if not e then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		local link = ns.Mats.ItemLink(e.id)
		if not (link and GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, link)) then GameTooltip:SetText(tostring(e.name)) end
		if e.price then GameTooltip:AddLine(L["price by Auctionator's last scan: %s each"]:format(ns.Coins(e.price)), 1, 0.82, 0) end
		GameTooltip:AddLine(L["Click, with the auction house open: search for this one. Shift-click: its link in your chat line."], 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	p.rows[i] = row
	return row
end
local function button(p, text, tipText, run)
	local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	b:SetHeight(22)
	b:SetText(text)
	b:SetScript("OnClick", run)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(self.tipTitle or text)
		GameTooltip:AddLine(self.tip or tipText, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

-- owner = the conversation window (its name, short and key are the customer's).
function P.Build(owner)
	local p = CreateFrame("Frame", nil, owner)
	p.owner, p.rows, p.offset = owner, {}, 0
	if p.SetClipsChildren then p:SetClipsChildren(true) end
	p.empty = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	p.empty:SetPoint("TOPLEFT", 4, -8)
	p.empty:SetPoint("TOPRIGHT", -4, -8)
	p.empty:SetJustifyH("LEFT")
	p.empty:SetJustifyV("TOP")
	p.empty:SetWordWrap(true)
	p.empty:SetText(L["Nothing on their order takes materials. Put an enchant or a craft on it and what it takes is listed here."])
	p.msg = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.msg:SetPoint("BOTTOMLEFT", 2, 25)
	p.msg:SetPoint("BOTTOMRIGHT", -2, 25)
	p.msg:SetJustifyH("LEFT")
	p.auction = button(p, L["Auctionator"], "", function() P.Shop(p) end)
	p.auction.tipTitle = L["Find the missing materials at the auction house"]
	p.auction:SetPoint("BOTTOMLEFT", 0, 0)
	p.send = button(p, L["Send to customer"], L["The materials go to this customer as item links: in party chat when they are in your group, whispered otherwise. Only what is still missing once part of it arrived."], function()
		local t = ns.Desk.FindByUnitName(owner.key)
		local text = t and ns.Mats.Chat(t)
		if text then say(p, L["Sent: %s"]:format(text), 0.25, 0.9, 0.35) end
	end)
	p.send:SetPoint("BOTTOMRIGHT", 0, 0)
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, delta)
		p.offset = math.max(0, p.offset - delta * 2)
		P.Paint(p, p.ticket, p.sheet)
	end)
	p:Hide()
	return p
end

function P.Paint(p, t, sheet)
	p.ticket, p.sheet = t, sheet
	local w, h = p.width or 300, p.height or 160
	local rows = {}
	local function section(title, list)
		if #list == 0 then return end
		rows[#rows + 1] = { head = title }
		for _, e in ipairs(list) do rows[#rows + 1] = e end
	end
	section(L["Received, and not for anything on their order"], sheet.loose) -- first: it waits for an answer
	section(L["They bring"], sheet.theirs)
	section(L["From your bags"], sheet.ours)
	p.empty:SetShown(#rows == 0)
	local has = ns.Auction.HasAuctionator()
	p.auction:SetText(has and L["Auctionator"] or L["Auction house"])
	p.auction.tip = has and L["At the auction house: Auctionator searches for everything still missing, with the amounts. Anywhere else: the list is saved in Auctionator under this customer's name, and searched by itself when you open the auction house."]
		or L["At an open auction house: searches for the first missing material. With the Auctionator addon, for all of them at once."]
	p.auction:SetShown(sheet.kinds > 0)
	p.auction:SetEnabled(#sheet.buy > 0)
	p.send:SetShown(sheet.kinds > 0)
	p.auction:SetWidth(w / 2 - 2)
	p.send:SetWidth(w / 2 - 2)
	-- what the missing ones cost, when every one has a price; a message of a click stands there for a while first
	local total = #sheet.buy > 0 and 0 or nil
	for _, e in ipairs(sheet.buy) do
		local price = ns.Auction.Price(e.id)
		total = total and price and (total + price * e.count) or nil
	end
	if not (p.said and (GetTime and GetTime() or 0) - (p.saidAt or 0) < 12) then
		p.said = nil
		p.msg:SetText(total and L["Still to buy: about %s"]:format(ns.Coins(total)) or "")
		p.msg:SetTextColor(1, 0.82, 0)
	end
	local fit = math.max(1, math.floor((h - FOOT) / ROW_H))
	p.offset = math.max(0, math.min(p.offset, #rows - fit))
	for i = 1, fit do
		local e = rows[p.offset + i]
		local row = p.rows[i] or (e and makeRow(p, i))
		if row then
			row:SetShown(e ~= nil)
			row.entry = e and not e.head and e or nil
			row:EnableMouse(e ~= nil and not e.head)
		end
		if e then
			row.label:ClearAllPoints()
			if e.head then
				row.icon:Hide()
				row.bg:SetColorTexture(0, 0, 0, 0)
				row.label:SetPoint("LEFT", 3, 0)
				row.label:SetPoint("RIGHT", -4, 0)
				row.label:SetText("|cffffd100" .. e.head .. "|r")
				row.count:SetText("")
				row.price:SetText("")
			else
				local full = e.need == nil or e.have >= e.need
				e.price = ns.Auction.Price(e.id)
				row.icon:Show()
				row.icon:SetTexture(iconOf(e.id))
				row.bg:SetColorTexture(1, 1, 1, 0.05)
				row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
				row.label:SetPoint("RIGHT", e.price and -128 or -62, 0)
				row.label:SetText(ns.Mats.ItemLink(e.id) or tostring(e.name))
				row.count:SetText(e.need and ((full and "|cff40e659" or "|cffff9919") .. e.have .. " / " .. e.need .. "|r") or ("|cffffd100" .. e.count .. "|r"))
				row.price:SetText(e.price and ns.Coins(e.price * (e.need or e.count)) or "")
			end
		end
	end
	for i = fit + 1, #p.rows do p.rows[i]:Hide() end
end
