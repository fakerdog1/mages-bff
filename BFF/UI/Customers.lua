-- The Customers tab: the list of everyone you served on the left, the selected customer's card on the right
-- (totals, how to treat them, your note, what they paid and when).
local ADDON, ns = ...
local L = ns.L
local UI, C = ns.UI, ns.Customers

ns.AddStrings("frFR", {
	["By tag"] = "Par étiquette", ["Any tag"] = "Toute étiquette", ["Tag"] = "Étiquette", ["Tags"] = "Étiquettes",
	["Tags: %s"] = "Étiquettes : %s", ["by rule"] = "par règle", ["none"] = "aucune",
	["Tags you tick here stay. Tags marked \"by rule\" come and go with the rules (button Rules, bottom left)."] = "Les étiquettes cochées ici restent. Celles marquées « par règle » suivent les règles (bouton Règles, en bas à gauche).",
	["Rules"] = "Règles", ["Export"] = "Exporter", ["Import"] = "Importer", ["Close"] = "Fermer",
	["Rules for tags, prices by tag, tooltips and trade warnings."] = "Règles des étiquettes, prix par étiquette, infobulles et alertes d'échange.",
	["Your customers as text, to copy to another account or keep as a backup."] = "Vos clients sous forme de texte, à copier vers un autre compte ou à garder en sauvegarde.",
	["Paste a text exported from BFF: new customers are added, known ones are merged."] = "Collez un texte exporté de BFF : les nouveaux clients sont ajoutés, les connus sont fusionnés.",
	["Export customers"] = "Exporter les clients", ["Import customers"] = "Importer les clients",
	["Press Ctrl+C to copy the selected text."] = "Appuyez sur Ctrl+C pour copier le texte sélectionné.",
	["Paste the text here (Ctrl+V), then press Import."] = "Collez le texte ici (Ctrl+V), puis appuyez sur Importer.",
	["Imported: %d new, %d merged, %d skipped."] = "Importé : %d nouveaux, %d fusionnés, %d ignorés.",
	["%s left owing %s."] = "%s est parti en devant %s.",
	["Block them? A blocked player is never invited or answered again."] = "Le bloquer ? Un joueur bloqué n'est plus jamais invité ni contacté.",
	["Not now"] = "Pas maintenant", ["They paid another way"] = "Il a payé autrement",
	["%s paid what they owed."] = "%s a payé ce qu'il devait.",
	["They are blocked. Unblock them?"] = "Il est bloqué. Le débloquer ?", ["Keep blocked"] = "Laisser bloqué",
	["Customer rules"] = "Règles clients",
	["Regular after this many visits"] = "Habitué après ce nombre de visites",
	["Big tipper when the average tip per visit is at least"] = "Gros pourboires quand le pourboire moyen par visite atteint",
	["Guildmates pay"] = "Les membres de la guilde paient", ["Friends pay"] = "Les amis paient",
	["the normal price"] = "le prix normal", ["nothing"] = "rien", ["%d%% less"] = "%d%% de moins",
	["Greet a returning customer with their usual order (\"Stormwind again?\")"] = "Accueillir un habitué avec sa commande habituelle (« encore Hurlevent ? »)",
	["Show the customer card in player tooltips"] = "Afficher la fiche client dans les infobulles des joueurs",
	["Warn me in a trade when"] = "M'avertir pendant un échange quand",
	["usual: %s"] = "habituel : %s",
})

local ROW_H, TOP, FOOT = 34, 78, 26
-- Core/Tags.lua may load after this file (or not at all in an old .toc): looked up when the game is ready.
local T = ns.Tags
local TAGLIST = T and T.LIST or { "regular", "free", "payFirst" }
ns.Listen("READY", function()
	T = ns.Tags
	TAGLIST = T and T.LIST or TAGLIST
end)
local function tagTitle(tag) return T and T.Title(tag) or tag end
local function hasTag(key, tag) return C.Tag(key, tag) end
local function tagRank(e)
	for i, tag in ipairs(TAGLIST) do
		if ns.db.customers[e.key] and hasTag(e.key, tag) then return i end
	end
	return 99
end
local SORTS = {
	{ "recent", "Most recent", function(a, b) return math.max(a.card.lastAt or 0, a.card.seenAt or 0) > math.max(b.card.lastAt or 0, b.card.seenAt or 0) end },
	{ "paid", "Most money spent", function(a, b) return (a.card.paid or 0) > (b.card.paid or 0) end },
	{ "tips", "Biggest tippers", function(a, b) return (a.card.tips or 0) > (b.card.tips or 0) end },
	{ "visits", "Most visits", function(a, b) return (a.card.visits or 0) > (b.card.visits or 0) end },
	{ "average", "Highest average per visit", function(a, b)
		return (a.card.paid or 0) / math.max(1, a.card.visits or 0) > (b.card.paid or 0) / math.max(1, b.card.visits or 0) end },
	{ "owes", "Owes the most", function(a, b) return (a.card.owes or 0) > (b.card.owes or 0) end },
	{ "tag", "By tag", function(a, b) return tagRank(a) < tagRank(b) end },
	{ "name", "Name A to Z", function(a, b) return tostring(a.card.name):lower() < tostring(b.card.name):lower() end },
}
local function sortAt()
	for i, s in ipairs(SORTS) do
		if s[1] == ns.db.ui.custSort then return i end
	end
	return 1
end
local FILTERS = { { "all", "All" }, { "regular", "Regulars" }, { "owing", "Owing" }, { "blocked", "Blocked" } }
local TAGS = {
	{ "regular", "Regular", "Served before others in the queue." },
	{ "free", "Free of charge", "Pays nothing: a friend or a guildmate. Tips are still recorded." },
	{ "payFirst", "Pays first", "Always asked to pay before being served." },
}
local page = { rows = {}, filter = "all", search = "", tag = "", selected = nil, hist = {}, stats = {} }

local function button(parent, text, w)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, 22)
	b:SetText(text)
	return b
end
local function tip(widget, title, text)
	widget:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function passes(e)
	local c = e.card
	if page.search ~= "" and not tostring(c.name):lower():find(page.search, 1, true) then return false end
	if page.tag ~= "" and not (ns.db.customers[e.key] and hasTag(e.key, page.tag)) then return false end
	if page.filter == "regular" then return ns.db.customers[e.key] ~= nil and hasTag(e.key, "regular") end
	if page.filter == "owing" then return (c.owes or 0) > 0 end
	if page.filter == "blocked" then return C.Blocked(e.key) end
	return true
end

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f

	-- left: search, filters, list
	page.left = CreateFrame("Frame", nil, f)
	page.search_box = CreateFrame("EditBox", nil, page.left, "InputBoxTemplate")
	page.search_box:SetHeight(20)
	page.search_box:SetPoint("TOPLEFT", 8, -2)
	page.search_box:SetPoint("RIGHT", -4, 0)
	page.search_box:SetAutoFocus(false)
	page.search_box:SetScript("OnTextChanged", function(self)
		page.search = (self:GetText() or ""):lower()
		UI.Refresh()
	end)
	page.search_box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	page.search_box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	tip(page.search_box, L["Search a name"])
	page.filters = {}
	for i, fl in ipairs(FILTERS) do
		local b = button(page.left, L[fl[2]], 10)
		b:SetHeight(20)
		b:SetScript("OnClick", function() page.filter = fl[1] UI.Refresh() end)
		page.filters[i] = b
	end
	local choices = {}
	for i, so in ipairs(SORTS) do choices[i] = { so[1], L[so[2]] } end
	page.sort = UI.Dropdown(page.left, 10, L["Sorted by"], choices, function() return SORTS[sortAt()][1] end, function(v)
		ns.db.ui.custSort = v
		UI.Refresh()
	end)
	page.sort:SetHeight(20)
	local tagChoices = { { "", L["Any tag"] } }
	for _, tag in ipairs(TAGLIST) do tagChoices[#tagChoices + 1] = { tag, tagTitle(tag) } end
	page.tagFilter = UI.Dropdown(page.left, 10, nil, tagChoices, function() return page.tag end, function(v)
		page.tag = v
		UI.Refresh()
	end)
	page.tagFilter:SetHeight(20)
	page.foot = {}
	for i, def in ipairs({
		{ "Rules", "Rules for tags, prices by tag, tooltips and trade warnings.", function() page.OpenRules() end },
		{ "Export", "Your customers as text, to copy to another account or keep as a backup.", function() page.OpenCopy(false) end },
		{ "Import", "Paste a text exported from BFF: new customers are added, known ones are merged.", function() page.OpenCopy(true) end },
	}) do
		local b = button(page.left, L[def[1]], 10)
		b:SetHeight(20)
		b:SetScript("OnClick", def[3])
		tip(b, L[def[1]], L[def[2]])
		page.foot[i] = b
	end
	page.empty = page.left:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	page.empty:SetPoint("TOPLEFT", 6, -TOP - 8)
	page.empty:SetPoint("RIGHT", -6, 0)
	page.empty:SetJustifyH("LEFT")

	-- right: the card
	local d = CreateFrame("Frame", nil, f)
	page.card = d
	page.divider = f:CreateTexture(nil, "ARTWORK")
	page.divider:SetWidth(1)
	page.divider:SetColorTexture(1, 0.82, 0, 0.3)
	d.name = d:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	d.name:SetPoint("TOPLEFT", 12, -2)
	d.seen = d:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	d.seen:SetPoint("TOPLEFT", 12, -28)
	d.block = button(d, "", 80)
	d.block:SetPoint("TOPRIGHT", 0, -2)
	d.block:SetScript("OnClick", function()
		local e = page.current
		if e then C.Block(e.key, e.card.name, not C.Blocked(e.key)) UI.Refresh() end
	end)
	tip(d.block, L["Block"], L["A blocked player's requests are never shown and they are never invited or answered."])
	d.delete = button(d, L["Delete"], 64)
	d.delete:SetPoint("TOPRIGHT", 0, -26)
	d.delete:SetScript("OnClick", function(self)
		local e = page.current
		if not e then return end
		if self.armed == e.key then
			self.armed = nil
			ns.Data.DeleteCustomer(e.key)
			page.selected = nil
			UI.Refresh()
		else
			self.armed = e.key
			self:SetText("|cffff4c4c" .. L["Sure?"] .. "|r")
		end
	end)
	tip(d.delete, L["Delete"], L["Removes this customer's card, note, tags, block and payments. Click twice."])
	d.chat = button(d, L["Chat"], 64)
	d.chat:SetPoint("RIGHT", d.block, "LEFT", -4, 0)
	d.chat:SetScript("OnClick", function() if page.current then ns.ChatWindows.Open(page.current.key) end end)
	d.invite = button(d, L["Invite"], 64)
	d.invite:SetPoint("RIGHT", d.chat, "LEFT", -4, 0)
	d.invite:SetScript("OnClick", function() if page.current then ns.Group.InviteClicked(page.current.key) end end)

	for i, label in ipairs({ "visits", "paid in total", "of that, tips", "usual order" }) do
		local box = CreateFrame("Frame", nil, d)
		box:SetHeight(46)
		box.bg = box:CreateTexture(nil, "BACKGROUND")
		box.bg:SetAllPoints()
		box.bg:SetColorTexture(1, 0.82, 0, 0.07)
		box.value = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
		box.value:SetPoint("TOPLEFT", 8, -6)
		box.value:SetPoint("RIGHT", -4, 0)
		box.value:SetJustifyH("LEFT")
		box.value:SetWordWrap(false)
		box.label = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		box.label:SetPoint("BOTTOMLEFT", 8, 6)
		box.label:SetText(L[label])
		page.stats[i] = box
	end

	d.treat = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	d.treat:SetPoint("TOPLEFT", 12, -108)
	d.treat:SetText(L["How I treat them"])
	d.tags = {}
	for i, tg in ipairs(TAGS) do
		local c = CreateFrame("CheckButton", nil, d, "UICheckButtonTemplate")
		c:SetSize(24, 24)
		c:SetPoint("TOPLEFT", 8 + (i - 1) * 150, -126)
		local fs = d:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
		fs:SetText(L[tg[2]])
		c:SetScript("OnClick", function(self)
			local e = page.current
			if e then C.SetTag(e.key, e.card.name, tg[1], self:GetChecked() and true or false) end
		end)
		tip(c, L[tg[2]], L[tg[3]])
		d.tags[i] = c
	end

	d.tagLine = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	d.tagLine:SetPoint("TOPLEFT", 12, -154)
	d.tagLine:SetPoint("RIGHT", -92, 0)
	d.tagLine:SetJustifyH("LEFT")
	d.tagLine:SetWordWrap(false)
	d.tagMenu = button(d, L["Tags"] .. "  |TInterface\\ChatFrame\\ChatFrameExpandArrow:10|t", 84)
	d.tagMenu:SetHeight(20)
	d.tagMenu:SetPoint("TOPRIGHT", 0, -150)
	d.tagMenu:SetScript("OnClick", function(self)
		local e = page.current
		if not e then return end
		local options = {}
		for i, tag in ipairs(TAGLIST) do
			local hand = C.HandTag(e.key, tag) and true or false
			local auto = T and T.Auto(e.key, tag)
			options[i] = { text = tagTitle(tag) .. (auto and ("  |cff999999(" .. L["by rule"] .. ")|r") or ""), checked = hand,
				pick = function() C.SetTag(e.key, e.card.name, tag, not hand) UI.Refresh() end }
		end
		UI.OpenMenu(self, options)
	end)
	tip(d.tagMenu, L["Tags"], L["Tags you tick here stay. Tags marked \"by rule\" come and go with the rules (button Rules, bottom left)."])

	d.noteLabel = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	d.noteLabel:SetPoint("TOPLEFT", 12, -180)
	d.noteLabel:SetText(L["My note (shown on the Desk and in the chat window)"])
	d.note = CreateFrame("EditBox", nil, d, "InputBoxTemplate")
	d.note:SetHeight(20)
	d.note:SetPoint("TOPLEFT", 18, -198)
	d.note:SetPoint("RIGHT", -4, 0)
	d.note:SetAutoFocus(false)
	d.note:SetMaxLetters(120)
	local function saveNote(self)
		local e = page.current
		if e then
			local text = self:GetText() or ""
			C.Card(e.key, e.card.name, true).note = text ~= "" and text or nil
		end
		self:ClearFocus()
	end
	d.note:SetScript("OnEnterPressed", saveNote)
	d.note:SetScript("OnEditFocusLost", saveNote)
	d.note:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

	d.histLabel = d:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	d.histLabel:SetPoint("TOPLEFT", 12, -230)
	d.histLabel:SetText(L["Payments"])
	d.histLine = d:CreateTexture(nil, "ARTWORK")
	d.histLine:SetHeight(1)
	d.histLine:SetPoint("TOPLEFT", 10, -247)
	d.histLine:SetPoint("TOPRIGHT", 0, -247)
	d.histLine:SetColorTexture(1, 0.82, 0, 0.35)
	d.histEmpty = d:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	d.histEmpty:SetPoint("TOPLEFT", 12, -256)
	d.histEmpty:SetText(L["No payment recorded yet."])
	d.pick = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	d.pick:SetText(L["Pick a customer on the left to see their card."])
	return f
end

-- The list shows as many rows as fit; the mouse wheel moves through the rest, and a thin gold mark on the right
-- edge shows where you are.
local function wheel(host, top)
	if host.wheelSet then return end
	host.wheelSet = true
	host:EnableMouseWheel(true)
	host:SetScript("OnMouseWheel", function(_, delta)
		page.offset = math.max(0, (page.offset or 0) - delta * 3)
		UI.Refresh()
	end)
	host.thumbTop = top
	host.track = host:CreateTexture(nil, "ARTWORK")
	host.track:SetColorTexture(1, 1, 1, 0.06)
	host.track:SetWidth(8)
	local thumb = CreateFrame("Button", nil, host)
	host.thumb = thumb
	thumb:SetWidth(8)
	thumb:SetFrameLevel((host:GetFrameLevel() or 1) + 20)
	thumb.tex = thumb:CreateTexture(nil, "OVERLAY")
	thumb.tex:SetAllPoints()
	thumb.tex:SetColorTexture(1, 0.82, 0, 0.75)
	-- drag it like any scrollbar
	thumb:SetScript("OnMouseDown", function(self) self.drag = true end)
	thumb:SetScript("OnMouseUp", function(self) self.drag = nil end)
	thumb:SetScript("OnHide", function(self) self.drag = nil end)
	thumb:SetScript("OnUpdate", function(self)
		if not self.drag then return end
		if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then self.drag = nil return end
		local _, y = GetCursorPosition()
		y = y / (host:GetEffectiveScale() or 1)
		local room = math.max(1, (host.trackH or 1) - self:GetHeight())
		local frac = ((host:GetTop() or 0) - host.thumbTop - y - self:GetHeight() / 2) / room
		local off = math.floor(math.max(0, math.min(1, frac)) * (host.maxOff or 0) + 0.5)
		if off ~= page.offset then
			page.offset = off
			UI.Refresh()
		end
	end)
end
local function clampOffset(host, total, fit, rowH)
	page.offset = math.max(0, math.min(page.offset or 0, math.max(0, total - fit)))
	local t = host.thumb
	if t then
		t:SetShown(total > fit)
		host.track:SetShown(total > fit)
		host.rowInset = total > fit and -12 or 0 -- rows stop short of the scrollbar, so it never covers their text
		if total > fit then
			local track = fit * rowH
			local th = math.max(18, track * fit / total)
			host.trackH, host.maxOff = track, total - fit
			host.track:ClearAllPoints()
			host.track:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -host.thumbTop)
			host.track:SetHeight(track)
			t:ClearAllPoints()
			t:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -host.thumbTop - (track - th) * page.offset / (total - fit))
			t:SetHeight(th)
		end
	end
	return page.offset
end

local function listRow(i)
	local r = page.rows[i]
	if r then return r end
	r = UI.Row(page.left, ROW_H, i)
	r:SetPoint("TOPLEFT", 0, -TOP - (i - 1) * ROW_H)
	r:SetPoint("RIGHT")
	r.sel = r:CreateTexture(nil, "BORDER")
	r.sel:SetAllPoints()
	r.sel:SetColorTexture(1, 0.82, 0, 0.18)
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	r.name:SetPoint("TOPLEFT", 8, -3)
	r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	r.sub:SetPoint("BOTTOMLEFT", 8, 4)
	r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.right:SetPoint("RIGHT", -6, 0)
	r:SetScript("OnMouseUp", function(self)
		page.selected = self.key
		if page.card.note then page.card.note:ClearFocus() end
		UI.Refresh()
	end)
	page.rows[i] = r
	return r
end

local function histRow(i)
	local h = page.hist[i]
	if h then return h end
	local d = page.card
	h = {}
	h.day = d:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	h.day:SetPoint("TOPLEFT", 12, -254 - (i - 1) * 18)
	h.what = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	h.what:SetPoint("TOPLEFT", 96, -254 - (i - 1) * 18)
	h.what:SetJustifyH("LEFT")
	h.what:SetWordWrap(false)
	h.paid = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	h.paid:SetPoint("TOPRIGHT", -4, -254 - (i - 1) * 18)
	h.what:SetPoint("RIGHT", h.paid, "LEFT", -8, 0)
	page.hist[i] = h
	return h
end

local function usual(c)
	local best, n = nil, 0
	for id, count in pairs(c.services or {}) do
		if count > n then best, n = id, count end
	end
	if not best then return "-" end
	for _, m in ipairs(ns.ActiveModules()) do
		for _, s in ipairs(m.services or {}) do
			if s.id == best then return s.title end
		end
	end
	return best
end

local function refresh()
	local f = page.frame
	if not f then return end
	local w, h = f:GetWidth() or 0, f:GetHeight() or 0
	if w <= 0 or h <= 0 then return end
	local lw = math.max(220, math.floor(w * 0.36))
	page.left:ClearAllPoints()
	page.left:SetPoint("TOPLEFT")
	page.left:SetPoint("BOTTOMLEFT")
	page.left:SetWidth(lw)
	page.divider:ClearAllPoints()
	page.divider:SetPoint("TOPLEFT", lw + 5, 0)
	page.divider:SetPoint("BOTTOMLEFT", lw + 5, 0)
	page.card:ClearAllPoints()
	page.card:SetPoint("TOPLEFT", lw + 6, 0)
	page.card:SetPoint("BOTTOMRIGHT")

	local all, list = C.List(), {}
	local counts = { all = #all, regular = 0, owing = 0, blocked = 0 }
	for _, e in ipairs(all) do
		if ns.db.customers[e.key] and hasTag(e.key, "regular") then counts.regular = counts.regular + 1 end
		if (e.card.owes or 0) > 0 then counts.owing = counts.owing + 1 end
		if C.Blocked(e.key) then counts.blocked = counts.blocked + 1 end
		if passes(e) then list[#list + 1] = e end
	end
	local sort = SORTS[sortAt()]
	page.sort.Update()
	page.tagFilter.Update()
	local split = math.floor((lw - 6) * 0.6)
	page.sort:ClearAllPoints()
	page.sort:SetPoint("TOPLEFT", 0, -52)
	page.sort:SetWidth(split - 2)
	page.tagFilter:ClearAllPoints()
	page.tagFilter:SetPoint("TOPLEFT", split, -52)
	page.tagFilter:SetWidth(lw - 6 - split)
	for i, b in ipairs(page.foot) do
		local fw = (lw - 6) / #page.foot
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", (i - 1) * fw, 2)
		b:SetWidth(fw - 2)
	end
	table.sort(list, function(a, b)
		if sort[3](a, b) then return true end
		if sort[3](b, a) then return false end
		return a.key < b.key
	end)
	local bw = (lw - 6) / #FILTERS
	for i, b in ipairs(page.filters) do
		local id = FILTERS[i][1]
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", (i - 1) * bw, -28)
		b:SetWidth(bw - 2)
		b:SetText(L[FILTERS[i][2]] .. " " .. counts[id])
		b:SetEnabled(page.filter ~= id)
	end

	local current
	for _, e in ipairs(list) do
		if e.key == page.selected then current = e end
	end
	current = current or list[1]
	page.selected = current and current.key or nil
	page.current = current

	local fit = math.max(1, math.floor((h - TOP - FOOT) / ROW_H))
	wheel(page.left, TOP)
	local off = clampOffset(page.left, #list, fit, ROW_H)
	for i = 1, math.max(fit, #page.rows) do
		local e = i <= fit and list[i + off] or nil
		if e or page.rows[i] then
			local r = listRow(i)
			r:SetPoint("RIGHT", page.left, "RIGHT", page.left.rowInset or 0, 0)
			r:SetShown(e ~= nil)
			if e then
				local c = e.card
				r.key = e.key
				r.sel:SetShown(e.key == page.selected)
				local mark = ""
				if C.Blocked(e.key) then mark = "  |cffff4c4c" .. L["blocked"] .. "|r"
				elseif T and ns.db.customers[e.key] then
					local tags = T.All(e.key)
					for k = 1, math.min(2, #tags) do
						mark = mark .. "  |cff" .. T.COLOR[tags[k].tag] .. T.Title(tags[k].tag):lower() .. "|r"
					end
				elseif c.tags and c.tags.regular then mark = "  |cff40e659" .. L["regular"] .. "|r" end
				r.name:SetText(tostring(c.name) .. mark)
				r.sub:SetText(L["%d visits"]:format(c.visits or 0) .. (c.last and (", " .. c.last) or ""))
				local value = ns.Coins(c.paid or 0)
				if sort[1] == "tips" then value = ns.Coins(c.tips or 0)
				elseif sort[1] == "average" then value = ns.Coins(math.floor((c.paid or 0) / math.max(1, c.visits or 0))) end
				r.right:SetText((c.owes or 0) > 0 and ("|cffff4c4c" .. L["owes %s"]:format(ns.Coins(c.owes)) .. "|r") or value)
			end
		end
	end
	page.empty:SetShown(#list == 0)
	page.empty:SetText(#all == 0 and L["No customers yet. Everyone you serve gets a card here."] or L["Nobody matches."])

	local d = page.card
	d:SetShown(current ~= nil)
	if not current then return end
	local c, cw = current.card, d:GetWidth() or (w - lw)
	d.name:SetText(c.name)
	d.seen:SetText(L["First seen"] .. ": " .. tostring(c.first or "?") .. "    " .. L["Last seen"] .. ": " .. tostring(c.last or "?")
		.. ((c.owes or 0) > 0 and ("    |cffff4c4c" .. L["owes %s"]:format(ns.Coins(c.owes)) .. "|r") or ""))
	d.block:SetText(C.Blocked(current.key) and L["Unblock"] or L["Block"])
	if d.delete.armed ~= current.key then d.delete.armed = nil d.delete:SetText(L["Delete"]) end
	local values = { tostring(c.visits or 0), ns.Coins(c.paid or 0), ns.Coins(c.tips or 0), usual(c) }
	local sw = (cw - 12 - 3 * 6) / 4
	for i, box in ipairs(page.stats) do
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", 12 + (i - 1) * (sw + 6), -50)
		box:SetWidth(math.max(40, sw))
		box.value:SetText(values[i])
	end
	for i, tg in ipairs(TAGS) do d.tags[i]:SetChecked(c.tags and c.tags[tg[1]] or false) end
	local shown = {}
	for _, tag in ipairs(TAGLIST) do
		local hand, auto = C.HandTag(current.key, tag), T and T.Auto(current.key, tag)
		if hand or auto then
			local color = T and T.COLOR[tag] or "ffffff"
			shown[#shown + 1] = "|cff" .. color .. tagTitle(tag) .. "|r" .. ((auto and not hand) and (" |cff999999(" .. L["by rule"] .. ")|r") or "")
		end
	end
	local usualLine, usualLabel = C.Usual(current.key)
	d.tagLine:SetText(L["Tags: %s"]:format(#shown > 0 and table.concat(shown, ", ") or ("|cff999999" .. L["none"] .. "|r"))
		.. (usualLine and ("    |cff999999" .. L["usual: %s"]:format(tostring(usualLabel)) .. "|r") or ""))
	if not d.note:HasFocus() then d.note:SetText(c.note or "") end
	local hist = C.History(current.key, math.max(1, math.floor((h - 260) / 18)))
	for i = 1, math.max(#hist, #page.hist) do
		local e = hist[i]
		if e or page.hist[i] then
			local row = histRow(i)
			for _, fs in pairs(row) do fs:SetShown(e ~= nil) end
			if e then
				row.day:SetText(e.day or "")
				row.what:SetText(e.what or "")
				row.paid:SetText(ns.Coins(e.copper or 0) .. ((e.tip or 0) > 0 and ("  |cff999999" .. L["tip %s"]:format(ns.Coins(e.tip)) .. "|r") or ""))
			end
		end
	end
	d.histEmpty:SetShown(#hist == 0)
end

local function status()
	local day = C.Day()
	local s = L["Today: %s from %d customers"]:format(ns.Coins(day.gold or 0), day.customers or 0)
	local mins = ((GetTime and GetTime() or 0) - ns.session.start) / 60
	if ns.session.gold > 0 and mins >= 15 then
		s = s .. "   " .. L["This session: %s per hour"]:format(ns.Coins(math.floor(ns.session.gold / mins * 60)))
	end
	return s
end

-- ---------------------------------------------------------------------------------------------
-- Small windows of this tab: the question when someone leaves owing, the copy box, the rules.
local function dialog(name, w, h, title)
	local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(w, h)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		f:SetBackdropColor(0, 0, 0, 0.95)
	end
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.title:SetPoint("TOPLEFT", 12, -10)
	f.title:SetText(title or "")
	if type(UISpecialFrames) == "table" and name then UISpecialFrames[#UISpecialFrames + 1] = name end
	f:Hide()
	return f
end

-- Someone left without paying a fixed price: Block / Not now / They paid another way. And the other way round:
-- a blocked player who pays what they owed can be unblocked.
local ask
local function askFrame()
	if ask then return ask end
	ask = dialog("BFFOwesPopup", 380, 96)
	ask.text = ask:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	ask.text:SetPoint("TOPLEFT", 12, -30)
	ask.text:SetPoint("RIGHT", -12, 0)
	ask.text:SetJustifyH("LEFT")
	ask.buttons = {}
	for i = 1, 3 do
		local b = button(ask, "", 116)
		b:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 120, 10)
		b:SetScript("OnClick", function(self)
			if self.run then self.run() end
			ask:Hide()
			UI.Refresh()
		end)
		ask.buttons[i] = b
	end
	return ask
end
local function askWith(title, text, choices)
	local f = askFrame()
	f.title:SetText(title)
	f.text:SetText(text)
	for i, b in ipairs(f.buttons) do
		local c = choices[i]
		b:SetShown(c ~= nil)
		if c then b:SetText(c[1]) b.run = c[2] end
	end
	f:Show()
end
function page.AskOwes(key, name, copper)
	if not key or (tonumber(copper) or 0) <= 0 or C.Blocked(key) then return end
	askWith(L["%s left owing %s."]:format(tostring(name), ns.Coins(copper)), L["Block them? A blocked player is never invited or answered again."], {
		{ L["Block"], function() C.Block(key, name, true) end },
		{ L["Not now"], function() end },
		{ L["They paid another way"], function() C.Settle(key, true) end },
	})
end
function page.AskUnblock(key, name)
	if not key or not C.Blocked(key) then return end
	askWith(L["%s paid what they owed."]:format(tostring(name)), L["They are blocked. Unblock them?"], {
		{ L["Unblock"], function() C.Block(key, name, false) end },
		{ L["Keep blocked"], function() end },
	})
end
ns.Listen("CUSTOMER_OWES", function(key, name, copper) page.AskOwes(key, name, copper) end)
ns.Listen("CUSTOMER_SETTLED", function(key, name, _, blocked) if blocked then page.AskUnblock(key, name) end end)

-- The copy box: export shows the text selected, import takes what is pasted.
local copy
function page.OpenCopy(import)
	if not copy then
		copy = dialog("BFFCopyBox", 460, 300)
		copy.hint = copy:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		copy.hint:SetPoint("TOPLEFT", 12, -28)
		copy.scroll = CreateFrame("ScrollFrame", "BFFCopyBoxScroll", copy, "UIPanelScrollFrameTemplate")
		copy.scroll:SetPoint("TOPLEFT", 12, -46)
		copy.scroll:SetPoint("BOTTOMRIGHT", -32, 40)
		copy.box = CreateFrame("EditBox", nil, copy.scroll)
		copy.box:SetMultiLine(true)
		copy.box:SetAutoFocus(false)
		copy.box:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
		copy.box:SetWidth(410)
		copy.box:SetMaxLetters(0)
		copy.box:SetScript("OnEscapePressed", function() copy:Hide() end)
		copy.scroll:SetScrollChild(copy.box)
		copy.close = button(copy, L["Close"], 90)
		copy.close:SetPoint("BOTTOMRIGHT", -12, 10)
		copy.close:SetScript("OnClick", function() copy:Hide() end)
		copy.go = button(copy, L["Import"], 90)
		copy.go:SetPoint("RIGHT", copy.close, "LEFT", -6, 0)
		copy.go:SetScript("OnClick", function()
			local added, merged, skipped = C.Import(copy.box:GetText() or "")
			ns.Print(L["Imported: %d new, %d merged, %d skipped."]:format(added, merged, skipped))
			copy:Hide()
			UI.Refresh()
		end)
	end
	copy.title:SetText(import and L["Import customers"] or L["Export customers"])
	copy.hint:SetText(import and L["Paste the text here (Ctrl+V), then press Import."] or L["Press Ctrl+C to copy the selected text."])
	copy.go:SetShown(import and true or false)
	copy.box:SetText(import and "" or C.Export())
	copy:Show()
	copy.box:SetFocus()
	if not import then copy.box:HighlightText() end
end

-- The rules: when a tag is given, what a tag changes in the price, the tooltip line, the trade warnings.
local rules
local DEALS = { { "normal", "the normal price" }, { "free", "nothing" }, { "p10", 10 }, { "p20", 20 }, { "p25", 25 }, { "p50", 50 } }
function page.OpenRules()
	if rules then rules:SetShown(not rules:IsShown()) if rules:IsShown() then rules.Update() end return end
	rules = dialog("BFFRules", 440, 330, L["Customer rules"])
	local y, updaters = -34, {}
	local function label(text, yy)
		local fs = rules:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		fs:SetPoint("TOPLEFT", 14, yy)
		fs:SetText(text)
		return fs
	end
	local function number(text, get, set)
		label(text, y - 4)
		local box = CreateFrame("EditBox", nil, rules, "InputBoxTemplate")
		box:SetSize(70, 20)
		box:SetPoint("TOPRIGHT", -14, y)
		box:SetAutoFocus(false)
		local function save(self)
			set(self:GetText() or "")
			self:ClearFocus()
			if T then T.RecomputeAll() end
			rules.Update()
		end
		box:SetScript("OnEnterPressed", save)
		box:SetScript("OnEditFocusLost", save)
		box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		updaters[#updaters + 1] = function() if not box:HasFocus() then box:SetText(get()) end end
		y = y - 26
	end
	local function coins(text, get, set)
		label(text, y - 4)
		local box = UI.MoneyBox(rules, function(copper)
			if copper then set(copper) end
			if T then T.RecomputeAll() end
			rules.Update()
		end)
		box:SetPoint("TOPRIGHT", -14, y)
		updaters[#updaters + 1] = function() box:SetCopper(get()) end
		y = y - 26
	end
	local function check(text, get, set, indent)
		local c = CreateFrame("CheckButton", nil, rules, "UICheckButtonTemplate")
		c:SetSize(22, 22)
		c:SetPoint("TOPLEFT", 10 + (indent or 0), y)
		local fs = rules:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
		fs:SetText(text)
		c:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) UI.Refresh() end)
		updaters[#updaters + 1] = function() c:SetChecked(get() and true or false) end
		y = y - 22
	end
	if T then
		number(L["Regular after this many visits"], function() return tostring(T.Rules().visits) end,
			function(v) T.Rules().visits = tonumber(v) or 3 end)
		coins(L["Big tipper when the average tip per visit is at least"], function() return T.Rules().tip end,
			function(copper) T.Rules().tip = copper end)
		local choices = {}
		for i, dl in ipairs(DEALS) do choices[i] = { dl[1], type(dl[2]) == "number" and L["%d%% less"]:format(dl[2]) or L[dl[2]] } end
		for _, row in ipairs({ { "guildmate", "Guildmates pay" }, { "friend", "Friends pay" } }) do
			local dd = UI.Dropdown(rules, 250, L[row[2]], choices, function()
				local deal = T.Rules().deals[row[1]]
				if not deal then return "normal" end
				return deal.kind == "free" and "free" or ("p" .. tostring(deal.pct))
			end, function(v)
				local pct = tonumber(v:match("^p(%d+)$"))
				T.SetDeal(row[1], v == "free" and "free" or (pct and "percent") or nil, pct)
			end)
			dd:SetPoint("TOPLEFT", 12, y)
			updaters[#updaters + 1] = dd.Update
			y = y - 26
		end
	end
	check(L["Greet a returning customer with their usual order (\"Stormwind again?\")"], function() return ns.db.msgOn.inviteUsual end,
		function(on) ns.db.msgOn.inviteUsual = on or nil end)
	check(L["Show the customer card in player tooltips"], function() return ns.db.ui.tooltip ~= false end,
		function(on) ns.db.ui.tooltip = on and true or false end)
	if ns.Guards then
		label("|cffffd100" .. L["Warn me in a trade when"] .. "|r", y - 6)
		y = y - 24
		for _, g in ipairs(ns.Guards.LIST) do
			check(L[g[2]], function() return ns.Guards.Enabled(g[1]) end, function(on) ns.Guards.Set(g[1], on) end, 10)
		end
	end
	local close = button(rules, L["Close"], 90)
	close:SetPoint("BOTTOMRIGHT", -12, 10)
	close:SetScript("OnClick", function() rules:Hide() end)
	rules:SetHeight(-y + 44)
	function rules.Update() for _, fn in ipairs(updaters) do fn() end end
	rules.Update()
	rules:Show()
end
ns.CustomersPage = page

UI.AddPage({ minH = 460, id = "customers", order = 80, title = L["Customers"], build = build, refresh = refresh, status = status })
