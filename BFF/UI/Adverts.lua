-- The Adverts tab: up to 8 saved adverts, each with its channel. The Advertise button sends them in turn. Under
-- each one: how long it is once filled in (the game takes 255), and what it brought in (requests in the three
-- minutes after each send). At the top, what the other sellers are doing.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI
local A = ns.Advert
ns.AddStrings("frFR", {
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

local SIMPLE_H = 150
local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f

	-- 1. What goes out next, exactly as people will read it, and the button that sends it.
	local y = UI.Section(f, L["What people will read"], -2)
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

	-- 2. The two ways to advertise.
	y = UI.Section(f, L["How I advertise"], y)
	page.modes = {}
	for i, m in ipairs({ { "simple", L["Simple: one advert, written for me"] }, { "own", L["My own adverts"] } }) do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(250, 22)
		b:SetPoint("TOPLEFT", (i - 1) * 256, y - 2)
		b:SetText(m[2])
		b:SetScript("OnClick", function()
			A.SetMode(m[1])
			UI.Refresh()
		end)
		page.modes[m[1]] = b
	end
	y = y - 32
	page.bodyTop = y

	-- 2a. Simple: the words, what to include, where.
	local simple = CreateFrame("Frame", nil, f)
	page.simple = simple
	simple:SetPoint("TOPLEFT", 0, y)
	simple:SetPoint("RIGHT")
	simple:SetHeight(SIMPLE_H)
	local function label(text, x, yy)
		local fs = simple:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		fs:SetPoint("TOPLEFT", x, yy)
		fs:SetText(text)
		return fs
	end
	label(L["The words:"], 4, -6)
	page.words = CreateFrame("EditBox", nil, simple, "InputBoxTemplate")
	page.words:SetHeight(20)
	page.words:SetPoint("TOPLEFT", 110, -2)
	page.words:SetPoint("RIGHT", -6, 0)
	page.words:SetAutoFocus(false)
	page.words:SetMaxLetters(400)
	local function saveWords(self)
		local lang = ns.Lang()
		local text = (self:GetText() or ""):gsub("[\r\n]+", " ")
		ns.db.msg[lang] = ns.db.msg[lang] or {}
		if text:gsub("%s", "") == "" or text == ns.MSG_DEFAULTS[lang].ad then ns.db.msg[lang].ad = nil else ns.db.msg[lang].ad = text end
		self:ClearFocus()
		UI.Refresh()
	end
	page.words:SetScript("OnEnterPressed", saveWords)
	page.words:SetScript("OnEditFocusLost", saveWords)
	page.words:SetScript("OnEscapePressed", function(self) self:ClearFocus() UI.Refresh() end)
	local hint = simple:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("TOPLEFT", 110, -26)
	hint:SetPoint("RIGHT", -6, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText(L["{offer} becomes what you sell, with prices and your book link. Empty the box to get the standard words back."])
	label(L["Advertise:"], 4, -58)
	page.include = {}
	for i = 1, 4 do
		local c = CreateFrame("CheckButton", nil, simple, "UICheckButtonTemplate")
		c:SetSize(22, 22)
		c:SetPoint("TOPLEFT", 106 + (i - 1) * 150, -53)
		c.text = simple:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		c.text:SetPoint("LEFT", c, "RIGHT", 2, 0)
		c:SetScript("OnClick", function(self)
			if self.id then A.Simple().include[self.id] = self:GetChecked() and true or false end
			ns.db.ad.turn = 1
			UI.Refresh()
		end)
		page.include[i] = c
	end
	page.split = CreateFrame("CheckButton", nil, simple, "UICheckButtonTemplate")
	page.split:SetSize(22, 22)
	page.split:SetPoint("TOPLEFT", 106, -79)
	page.split.text = simple:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.split.text:SetPoint("LEFT", page.split, "RIGHT", 2, 0)
	page.split.text:SetText(L["One advert for each of them, sent in turn (shorter lines)"])
	page.split:SetScript("OnClick", function(self)
		A.Simple().split = self:GetChecked() and true or nil
		ns.db.ad.turn = 1
		UI.Refresh()
	end)
	label(L["Where:"], 4, -112)
	local choices = {}
	for _, c in ipairs(A.CHANNELS) do choices[#choices + 1] = { c, L[c] } end
	page.channel = UI.Dropdown(simple, 160, nil, choices, function() return tostring(ns.db.ad.channel or "trade"):lower() end,
		function(v)
			ns.db.ad.channel = v
			UI.Refresh()
		end)
	page.channel:SetPoint("TOPLEFT", 108, -107)

	-- 2b. My own adverts: saved texts, each with its channel and what it is about.
	local own = CreateFrame("Frame", nil, f)
	page.own = own
	own:SetPoint("TOPLEFT", 0, y)
	own:SetPoint("RIGHT")
	own:SetHeight(34 + A.MAX_ADS * ROW_H)
	page.how = own:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.how:SetPoint("TOPLEFT", 4, -2)
	page.how:SetPoint("RIGHT", -4, 0)
	page.how:SetJustifyH("LEFT")
	page.how:SetText(L["Each line is one advert, sent in turn. Tick = it is sent. 'About' = what {offer} is filled from; an advert about something you are not selling right now is skipped."])
	for i = 1, A.MAX_ADS do
		local row = UI.Row(own, ROW_H, i)
		row:SetPoint("TOPLEFT", 0, -34 - (i - 1) * ROW_H)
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
	local mode = A.Mode()
	local lang = ns.Lang()
	local _, nextAd = A.Next()
	-- the preview
	local text, dropped = A.Text()
	if text then
		page.preview:SetText(text)
		local where = tostring((nextAd and nextAd.channel) or ns.db.ad.channel or "trade"):lower()
		local sent, leads = A.Results(nil, where)
		local parts = { L["Channel: %s"]:format(L[where]), ((#text > A.MAX) and "|cffff5555" or "|cff40e659") .. L["%d of 255"]:format(#text) .. "|r" }
		if (dropped or 0) > 0 then parts[#parts + 1] = "|cffffd100" .. L["%d left out to fit"]:format(dropped) .. "|r" end
		if #text > A.MAX then parts[#parts + 1] = L["sent in %d lines"]:format(#ns.Text.split(text, A.MAX)) end
		if mode == "simple" then parts[#parts + 1] = L["sent %d, requests after %d"]:format(sent, leads) end
		page.previewInfo:SetText(table.concat(parts, "  \194\183  "))
	else
		page.preview:SetText("|cffff5555" .. L["Nothing to advertise right now."] .. "|r " .. L["Switch a service on at the Desk, or tick something below."])
		page.previewInfo:SetText("")
	end
	local since = A.SinceLast()
	local wait = since and (A.GUARD - since) or 0
	page.send:SetEnabled(text ~= nil and wait <= 0)
	page.send:SetText(wait > 0 and L["Wait %d s"]:format(math.ceil(wait)) or L["Send it now"])
	for id, b in pairs(page.modes) do b:SetEnabled(id ~= mode) end
	page.simple:SetShown(mode == "simple")
	page.own:SetShown(mode == "own")

	if mode == "simple" then
		if not page.words:HasFocus() then page.words:SetText(ns.Msg(ns.db.ad.key or "ad", lang)) end
		local s, n = A.Simple(), 0
		for _, sc in ipairs(A.Scopes()) do
			if sc[1] and n < #page.include then
				n = n + 1
				local c = page.include[n]
				c.id = sc[1]
				c:Show()
				c.text:Show()
				c:SetChecked(s.include[sc[1]] ~= false)
				local selling = ns.Desk.Offer(lang, sc[1]) ~= ""
				c.text:SetText(sc[2] .. (selling and "" or (" |cff808080(" .. L["not selling"] .. ")|r")))
			end
		end
		for i = n + 1, #page.include do page.include[i]:Hide() page.include[i].text:Hide() end
		page.split:SetChecked(s.split and true or false)
		page.channel.Update()
	else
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
				if not ad then row.info:SetText("|cff808080" .. L["New advert: type it here and press Enter"] .. "|r") end
			end
		end
	end
	-- the market line sits under whichever body is shown
	local bottom = page.bodyTop - (mode == "simple" and SIMPLE_H or (34 + (math.min(A.MAX_ADS, #A.List() + 1)) * ROW_H)) - 14
	page.demand:ClearAllPoints()
	page.demand:SetPoint("TOPRIGHT", 0, bottom)
	page.watch:ClearAllPoints()
	page.watch:SetPoint("TOPLEFT", 4, bottom - 4)
	page.watch:SetPoint("RIGHT", page.demand, "LEFT", -8, 0)
	page.watch:SetText(ns.Watch and ns.Watch.Summary() or "")
	page.foot:ClearAllPoints()
	page.foot:SetPoint("TOPLEFT", 4, bottom - 26)
end

UI.AddPage({ minH = 150 + 34 + A.MAX_ADS * ROW_H + 60, id = "adverts", order = 86, title = L["Adverts"], build = build,
	refresh = refresh, status = function() return ns.Watch and ns.Watch.Summary() or "" end })
ns.Listen("WATCH_CHANGED", function()
	if page.frame and page.frame:IsShown() and page.watch then page.watch:SetText(ns.Watch.Summary()) end
end)
