-- The Adverts tab: up to 8 saved adverts, each with its channel. The Advertise button sends them in turn. Under
-- each one: how long it is once filled in (the game takes 255), and what it brought in (requests in the three
-- minutes after each send). At the top, what the other sellers are doing.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI
local A = ns.Advert
ns.AddStrings("frFR", {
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

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f
	page.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.hint:SetPoint("TOPLEFT", 2, -2)
	page.hint:SetPoint("RIGHT", -4, 0)
	page.hint:SetJustifyH("LEFT")
	page.hint:SetText(L["The Advertise button sends your saved adverts in turn. Words in {braces} are filled in: {offer} and the links your modules give ({dests}, {featured}, ...). A text that is too long loses the last items of the offer; a link is never cut."])

	local y = UI.Section(f, L["Other sellers"], -44)
	page.demand = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.demand:SetSize(150, 20)
	page.demand:SetPoint("TOPRIGHT", 0, y)
	page.demand:SetText(L["Demand by hour"])
	page.demand:SetScript("OnClick", function() if ns.DemandPanel then ns.DemandPanel.Toggle() end end)
	page.watch = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	page.watch:SetPoint("TOPLEFT", 4, y - 3)
	page.watch:SetPoint("RIGHT", page.demand, "LEFT", -8, 0)
	page.watch:SetJustifyH("LEFT")
	page.watch:SetWordWrap(false)
	y = y - 30

	y = UI.Section(f, L["Adverts"], y)
	page.plain = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.plain:SetPoint("TOPLEFT", 4, y)
	page.plain:SetPoint("RIGHT", -4, 0)
	page.plain:SetJustifyH("LEFT")
	page.plain:SetText("")
	page.how = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.how:SetPoint("TOPLEFT", 4, y - 14)
	page.how:SetPoint("RIGHT", -4, 0)
	page.how:SetJustifyH("LEFT")
	page.how:SetText(L["One advert per thing you sell: set 'About' to Mage or Enchanting and the advert is filled from that alone, and is skipped while you are not selling it. Untick an advert to stop sending it."])
	y = y - 46
	for i = 1, A.MAX_ADS do
		local row = UI.Row(f, ROW_H, i)
		row:SetPoint("TOPLEFT", 0, y - (i - 1) * ROW_H)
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
		row.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() UI.Refresh() end)
		page.rows[i] = row
	end
	page.foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.foot:SetPoint("TOPLEFT", 4, y - A.MAX_ADS * ROW_H - 4)
	page.foot:SetText(L["Requests that arrive within 3 minutes of an advert are counted as its result."])
	return f
end

local function refresh()
	if not page.frame then return end
	local list = A.List()
	local turn = A.Next()
	page.watch:SetText(ns.Watch and ns.Watch.Summary() or "")
	if #list == 0 then
		local sent, leads = A.Results()
		page.plain:SetText(L["No saved advert: the 'My advert' message is used (%s)."]:format(L["sent %d, requests after %d"]:format(sent, leads)))
	else
		page.plain:SetText("")
	end
	for i, row in ipairs(page.rows) do
		local ad = list[i]
		row:SetShown(i <= #list + 1)
		row.del:SetShown(ad ~= nil)
		row.on:SetShown(ad ~= nil)
		row.on:SetChecked(ad ~= nil and not ad.off)
		row.scope:SetText(L["About: %s"]:format(A.ScopeTitle(ad and ad.module or (not ad and row.newScope) or nil)))
		local channel = ad and ad.channel or row.newChannel or ns.db.ad.channel or "trade"
		row.channel:SetText(L["Channel: %s"]:format(L[tostring(channel)]) .. ((ad and i == turn and #list > 1) and (" |cff40e659" .. L["next"] .. "|r") or ""))
		if not row.box:HasFocus() then
			row.box:SetText(ad and ad.text or "")
			measure(row, ad and ad.text, i)
			if not ad then row.info:SetText("|cff808080" .. L["New advert: type it here and press Enter"] .. "|r") end
		end
	end
end

UI.AddPage({ minH = 44 + 54 + 70 + A.MAX_ADS * ROW_H + 30, id = "adverts", order = 86, title = L["Adverts"], build = build,
	refresh = refresh, status = function() return ns.Watch and ns.Watch.Summary() or "" end })
ns.Listen("WATCH_CHANGED", function()
	if page.frame and page.frame:IsShown() and page.watch then page.watch:SetText(ns.Watch.Summary()) end
end)
