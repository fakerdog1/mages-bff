-- The first-run setup, three screens: (1) what do you sell, (2) your prices, (3) how much may the addon do on its
-- own, and how do you like to work (from chats or from the Desk). Shown once to a new player; /bff setup shows it
-- again. Every answer applies at once and can be changed later in Settings.
local ADDON, ns = ...
local L = ns.L
local S = { step = 1 }
ns.Setup = S

local MAX_ROWS = 9
local MODE_NAME = {
	free = "Free", tips = "Tips only", fixed = "Fixed price", fixed_tip = "Price + optional tip",
	mats_tip = "Their materials, tips only", mats_fee = "Their materials + my fee", own_mats = "My materials + my fee",
}
local HAS_AMOUNT = { fixed = true, fixed_tip = true, mats_fee = true, own_mats = true }
local AUTO = {
	{ 1, "Show me only", "Requests appear on the Desk. Nothing is whispered and nobody is invited until you click." },
	{ 2, "Reply and invite for me", "Customers are invited and told the price. You press one key to serve them." },
	{ 3, "Also fill trades for me", "As above, and their water, food or goods are placed in the trade window." },
}
local TITLES = { "What do you sell?", "Your prices", "How do you like to work?" }
local frame

-- The services of the modules this character can use (at most MAX_ROWS are shown; the rest is in Settings).
function S.Services()
	local out = {}
	for _, m in ipairs(ns.ActiveModules()) do
		for _, s in ipairs(m.services or {}) do out[#out + 1] = s end
	end
	return out
end
local function price(s)
	local db = ns.db
	if type(db.prices[s.id]) ~= "table" then
		local p = s.price or {}
		db.prices[s.id] = { mode = p.mode or "tips", amount = p.amount, first = p.first }
	end
	return db.prices[s.id]
end

-- The answers, usable without the window (the tests and the buttons both go through these).
function S.Sell(id, on) ns.db.sell[id] = on and true or false end
function S.Price(s, mode, amount)
	local p = price(s)
	if mode then p.mode = mode end
	if amount ~= nil then p.amount = tonumber(amount) end
end
function S.Auto(level) ns.db.auto = math.max(1, math.min(3, tonumber(level) or 2)) end
function S.Style(style) ns.db.ui.style = style == "chat" and "chat" or "desk" end
function S.Finish()
	local db = ns.db
	if db.ui.style == nil then db.ui.style = "desk" end
	db.setupDone = true
	if ns.News then ns.News.Seen() end
	if frame then frame:Hide() end
	ns.Print(L["Saved. Type /bff to open the window."])
	ns.Signal("DESK_CHANGED")
end

local function panel(f)
	local p = CreateFrame("Frame", nil, f)
	p:SetPoint("TOPLEFT", 24, -64)
	p:SetPoint("BOTTOMRIGHT", -24, 50)
	p.refreshers = {}
	return p
end
local function tick(parent, x, y, text, get, set)
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetSize(24, 24)
	c:SetPoint("TOPLEFT", x, y)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
	fs:SetPoint("RIGHT", parent, "RIGHT", -4, 0)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	fs:SetText(text)
	c:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		S.Refresh()
	end)
	parent.refreshers[#parent.refreshers + 1] = function() c:SetChecked(get() and true or false) end
	return c
end
local function none(p)
	ns.UI.Empty(p, L["No service module is active for this character. Install or enable a module (BFF_Mage, BFF_Enchanting), then type /bff setup."], -40)
end

local function buildSell(f)
	local p = panel(f)
	local list = S.Services()
	if #list == 0 then none(p) return p end
	for i, s in ipairs(list) do
		if i > MAX_ROWS then break end
		local c = tick(p, 0, -(i - 1) * 26, "      " .. ns.Tr(tostring(s.title or s.id)), function() return ns.db.sell[s.id] ~= false end,
			function(on) S.Sell(s.id, on) end)
		local icon = p:CreateTexture(nil, "ARTWORK")
		icon:SetSize(18, 18)
		icon:SetPoint("LEFT", c, "RIGHT", 2, 0)
		icon:SetTexture(s.icon)
	end
	return p
end

local function buildPrices(f)
	local p = panel(f)
	local list = S.Services()
	if #list == 0 then none(p) return p end
	local Pr = ns.Pricing
	for i, s in ipairs(list) do
		if i > MAX_ROWS then break end
		local y = -(i - 1) * 26
		local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		title:SetPoint("TOPLEFT", 2, y - 4)
		title:SetWidth(120)
		title:SetJustifyH("LEFT")
		title:SetWordWrap(false)
		title:SetText(ns.Tr(tostring(s.title or s.id)))
		local choices = {}
		for _, m in ipairs(s.modes or Pr.MODES) do choices[#choices + 1] = { m, L[MODE_NAME[m] or m] } end
		local mode = ns.UI.Dropdown(p, 220, nil, choices, function() return price(s).mode end, function(m)
			S.Price(s, m)
			S.Refresh()
		end)
		mode:SetPoint("TOPLEFT", 126, y)
		local amount = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
		amount:SetSize(70, 20)
		amount:SetPoint("LEFT", mode, "RIGHT", 14, 0)
		amount:SetAutoFocus(false)
		local function commit()
			local copper = Pr.parseMoney(amount:GetText())
			if copper then S.Price(s, nil, copper) end
			amount:ClearFocus()
			S.Refresh()
		end
		amount:SetScript("OnEnterPressed", commit)
		amount:SetScript("OnEditFocusLost", commit)
		amount:SetScript("OnEscapePressed", function(self) self:ClearFocus() S.Refresh() end)
		local per = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		per:SetPoint("LEFT", amount, "RIGHT", 4, 0)
		per:SetText(s.per or "")
		p.refreshers[#p.refreshers + 1] = function()
			local cfg = price(s)
			local needs = HAS_AMOUNT[cfg.mode] or false
			local on = ns.db.sell[s.id] ~= false
			mode.Update()
			mode:SetEnabled(on)
			title:SetAlpha(on and 1 or 0.4)
			amount:SetShown(needs and on)
			per:SetShown(needs and on)
			if needs and not amount:HasFocus() then amount:SetText(Pr.money(cfg.amount or 0, ns.Lang())) end
		end
	end
	local hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("BOTTOMLEFT", 2, 0)
	hint:SetPoint("RIGHT", -4, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText(L["Write an amount like 20s, 1g 50s or 2g. Tips are never asked for."])
	return p
end

local function buildWork(f)
	local p = panel(f)
	local head = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	head:SetPoint("TOPLEFT", 2, 0)
	head:SetText(L["How much BFF may do on its own"])
	for i, a in ipairs(AUTO) do
		tick(p, 0, -18 - (i - 1) * 24, L[a[2]] .. "  |cff999999" .. L[a[3]] .. "|r", function() return (tonumber(ns.db.auto) or 2) == a[1] end,
			function() S.Auto(a[1]) end)
	end
	local head2 = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	head2:SetPoint("TOPLEFT", 2, -100)
	head2:SetText(L["BFF: how do you like to work?"])
	local function choice(x, style, name, text)
		local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
		b:SetSize(250, 26)
		b:SetPoint("TOPLEFT", x, -122)
		b:SetScript("OnClick", function()
			S.Style(style)
			S.Refresh()
			if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
		end)
		local fs = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 2, -8)
		fs:SetWidth(246)
		fs:SetJustifyH("LEFT")
		fs:SetText(text)
		p.refreshers[#p.refreshers + 1] = function()
			b:SetText((ns.db.ui.style == style and "|TInterface\\Buttons\\UI-CheckBox-Check:16|t " or "") .. name)
		end
		return b
	end
	f.chat = choice(0, "chat", L["From chats"], L["A conversation window opens for each customer when they are invited or whisper you. Their order, the buttons to act on it and the enchant list are in that window."])
	f.desk = choice(290, "desk", L["From the Desk"], L["One list of everyone: serving, waiting, asking. Nothing opens on its own; you click Chat on a row when you want the conversation."])
	return p
end

local function build()
	local f = CreateFrame("Frame", "BFFWelcome", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(620, 390)
	f:SetPoint("CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
		f:SetBackdropColor(0, 0, 0, 1)
	end
	f.bffTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.bffTitle:SetPoint("TOP", 0, -18)
	f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.sub:SetPoint("TOP", f.bffTitle, "BOTTOM", 0, -6)
	f.panels = { buildSell(f), buildPrices(f), buildWork(f) }
	local function button(text, x, anchor, run)
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(110, 24)
		b:SetPoint(anchor, x, 18)
		b:SetText(text)
		b:SetScript("OnClick", run)
		return b
	end
	f.back = button(L["Back"], 22, "BOTTOMLEFT", function() S.Show(S.step - 1) end)
	f.next = button(L["Next"], -22, "BOTTOMRIGHT", function() S.Show(S.step + 1) end)
	f.done = button(L["Done"], -22, "BOTTOMRIGHT", S.Finish)
	f.later = button(L["Later"], -140, "BOTTOMRIGHT", function() f:Hide() end)
	if ns.Look then ns.Look.Apply(f) end
	frame = f
end

function S.Refresh()
	if not frame then return end
	for i, p in ipairs(frame.panels) do
		p:SetShown(i == S.step)
		if i == S.step then
			for _, fn in ipairs(p.refreshers) do fn() end
		end
	end
	frame.bffTitle:SetText(L[TITLES[S.step]])
	frame.sub:SetText(L["Step %d of 3. You can change all of this any time in Settings."]:format(S.step))
	frame.back:SetShown(S.step > 1)
	frame.next:SetShown(S.step < 3)
	frame.done:SetShown(S.step == 3)
end
function S.Show(step)
	if not frame then build() end
	S.step = math.max(1, math.min(3, tonumber(step) or 1))
	frame:Show()
	S.Refresh()
end
function S.Open() S.Show(1) end
function S.Shown() return frame and frame:IsShown() or false end

-- Only a player who has never answered sees it on its own; an existing user (work style already chosen) does not.
local function ask()
	if ns.db.ui.style ~= nil or frame then return end
	S.Open()
end
ns.Listen("READY", function()
	if C_Timer and C_Timer.After then C_Timer.After(4, ask) else ask() end
end)

ns.AddStrings("frFR", {
	["What do you sell?"] = "Que vendez-vous ?",
	["Your prices"] = "Vos prix",
	["How do you like to work?"] = "Comment aimez-vous travailler ?",
	["Step %d of 3. You can change all of this any time in Settings."] = "Étape %d sur 3. Tout cela se change à tout moment dans les Réglages.",
	["Back"] = "Retour", ["Next"] = "Suivant", ["Done"] = "Terminé", ["Later"] = "Plus tard",
	["Write an amount like 20s, 1g 50s or 2g. Tips are never asked for."] = "Écrivez un montant comme 20s, 1g 50s ou 2g. Les pourboires ne sont jamais réclamés.",
	["No service module is active for this character. Install or enable a module (BFF_Mage, BFF_Enchanting), then type /bff setup."] = "Aucun module de service n'est actif pour ce personnage. Installez ou activez un module (BFF_Mage, BFF_Enchanting), puis tapez /bff setup.",
})
