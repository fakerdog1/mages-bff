-- The Messages tab: every line the addon may say for you, where it is said, a switch to silence it, and a box to
-- reword it. English and French are edited separately; the customer gets the one matching their language.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI

ns.AddStrings("frFR", {
	["The same when they asked for several things I don't have"] = "La même chose quand ils ont demandé plusieurs choses que je n'ai pas",
	["When someone whispers for an enchant or a craft I don't have, and I have one close to it (a yes from them makes it their order)"] = "Quand on me chuchote un enchantement ou une fabrication que je n'ai pas, et que j'en ai un proche (un oui de leur part en fait leur commande)",
	["When an invited customer never arrived and was parked (off unless ticked)"] = "Quand un client invité n'est jamais venu et a été mis de côté (désactivé sauf si coché)",
	["When someone whispers a request while I am finishing an order (off unless ticked)"] = "Quand on me chuchote une demande pendant que je finis une commande (désactivé sauf si coché)",
	["When someone asks what I sell (off unless ticked)"] = "Quand on me demande ce que je vends (désactivé sauf si coché)",
	["When someone asks where I am (off unless ticked)"] = "Quand on me demande où je suis (désactivé sauf si coché)",
	["When someone asks whether I can do something, and I can (off unless ticked)"] = "Quand on me demande si je peux faire quelque chose, et que je peux (désactivé sauf si coché)",
	["When someone asks whether I can do something, and I cannot (off unless ticked)"] = "Quand on me demande si je peux faire quelque chose, et que je ne peux pas (désactivé sauf si coché)",
	["When a profession says their order is ready (off unless ticked)"] = "Quand un métier annonce que leur commande est prête (désactivé sauf si coché)",
	["The same notice in the group (follows the tick above)"] = "Le même avis dans le groupe (suit la case ci-dessus)",
	["They read"] = "Ils lisent",
	["Words"] = "Mots",
	["Your own words, in any language or alphabet, separated by commas (50 at most)."] = "Vos propres mots, dans n'importe quelle langue ou alphabet, séparés par des virgules (50 au plus).",
	["A public line with one of these counts as asking:"] = "Une ligne publique avec l'un de ces mots compte comme une demande :",
	["A line with one of these is never a request:"] = "Une ligne avec l'un de ces mots n'est jamais une demande :",
	["Quick replies"] = "Réponses rapides", ["You often type:"] = "Vous tapez souvent :",
	["The buttons in the conversation window. An empty box removes its button."] = "Les boutons de la fenêtre de conversation. Une case vide retire son bouton.",
	["Whisper tabs"] = "Onglets de chuchotement",
	["While the shop is open, close the game's whisper tabs that have been quiet for"] = "Quand la boutique est ouverte, fermer les onglets de chuchotement du jeu restés silencieux depuis",
	["minutes (never one with unread messages, never in combat)"] = "minutes (jamais un onglet avec des messages non lus, jamais en combat)",
	["%d of 255"] = "%d sur 255",
})

-- Sample values for the live example under each box: the template as a customer would read it.
local SAMPLE = {
	en = { name = "Anna", service = "a portal to Stormwind", price = "20s + tip if you like", dests = "Stormwind, Ironforge",
		dest = "Stormwind", gold = "20s", reason = "out of reagents", pos = "2", zone = "Ironforge, The Commons",
		offer = "portals to Stormwind / Ironforge (20s + tip if you like)", enchant = "Crusader", enchants = "42",
		wish = "superior stamina", pieces = "chest / bracer", featured = "[Enchant Weapon - Crusader]", other = "[Enchant Chest - Superior Intellect] (+8 int)" },
	fr = { name = "Anna", service = "un portail pour Hurlevent", price = "20pa + pourboire si vous voulez",
		dests = "Hurlevent, Forgefer", dest = "Hurlevent", gold = "20pa", reason = "je n'ai plus de composants", pos = "2",
		zone = "Forgefer, les Communes", offer = "portails pour Hurlevent / Forgefer (20pa + pourboire si vous voulez)",
		enchant = "Croisé", enchants = "42", featured = "[Enchantement d'arme - Croisé]",
		wish = "endurance excellente", pieces = "plastron / brassards", other = "[Enchantement de plastron - Intelligence excellente] (+8 intel)" },
}
if ns.enchantOnly then
	SAMPLE.en.service, SAMPLE.en.offer = "Crusader", "weapon enchants (your materials)"
	SAMPLE.fr.service, SAMPLE.fr.offer = "Croisé", "enchantements d'arme (vos composants)"
end
-- The template filled with sample values (your real offer and module words when there are any).
function ns.MsgSample(template, lang)
	local v = {}
	for k, x in pairs(SAMPLE[lang] or SAMPLE.en) do v[k] = x end
	if ns.Advert and ns.Advert.Tokens then
		local ok, real = pcall(ns.Advert.Tokens, lang)
		if ok and type(real) == "table" then
			for k, x in pairs(real) do
				if x ~= nil and x ~= "" then v[k] = x end
			end
		end
	end
	local text = ns.Fill(template, v)
	if ns.Advert and ns.Advert.Fit and #text > 255 then text = ns.Advert.Fit(template, v, 255) end
	return text
end

local LIST = {
	{ "invite", "Whisper", "When I invite a customer (untick to invite without whispering)" },
	{ "inviteParty", "Party", "When the customer is already in my group" },
	{ "matsHint", "Whisper", "Added to the invitation when they bring the materials; the addon answers it with the list (untick for neither)" },
	{ "matsWhat", "Party", "When they hand over materials and no recipe takes exactly that (untick to ask nothing)" },
	{ "matsWhich", "Party", "When the materials they handed over fit several recipes (untick to ask nothing)" },
	{ "farAway", "Whisper", "When they whisper me from another city (untick to say nothing)" },
	{ "wrongCityParty", "Party", "When someone joins my group from another city" },
	{ "whereTo", "Whisper", "When they did not say which city" },
	{ "full", "Whisper", "When my group is full" },
	{ "priceAnswer", "Whisper", "When someone asks my prices" },
	{ "cannot", "Whisper", "When someone whispers for something I can't do" },
	{ "cannotClosest", "Whisper", "When someone whispers for an enchant or a craft I don't have, and I have one close to it (a yes from them makes it their order)" },
	{ "cannotClosestMany", "Whisper", "The same when they asked for several things I don't have" },
	{ "whereToParty", "Party", "In the group, when I still need the city" },
	{ "whatEnchant", "Whisper", "When they did not say which enchant" },
	{ "whatEnchantParty", "Party", "In the group, when I still need the enchant" },
	{ "whatPiece", "Whisper", "When they named an enchant that several pieces can have" },
	{ "whatPieceParty", "Party", "In the group, when I still need the piece" },
	{ "whatGuess", "Whisper", "When I only have a guess at which one they mean (a yes from them gets them invited)" },
	{ "whatGuessParty", "Party", "In the group, when I only have a guess at which one they mean" },
	{ "inviteGuess", "Whisper", "The same when I invite on a guess (Settings > What I sell)" },
	{ "payFirstParty", "Party", "In the group, when they pay first" },
	{ "thanksParty", "Party", "After they pay" },
	{ "collectParty", "Party", "Before a portal several people share" },
	{ "openingParty", "Party", "When I start casting a portal (off unless ticked)", true },
	{ "positionParty", "Party", "Their place in the queue when they join behind others (off unless ticked)", true },
	{ "noShow", "Whisper", "When an invited customer never arrived and was parked (off unless ticked)", true },
	{ "invitePartial", "Whisper", "Invite when only part of what they asked can be done" },
	{ "invitePartialParty", "Party", "In the group, when only part of what they asked can be done" },
	{ "raidLimitParty", "Party", "Raid supply: their free share is used up (off unless ticked)", true },
	{ "raidShareParty", "Party", "Raid supply: what their free share is (off unless ticked)", true },
	{ "lockboxParty", "Party", "Lockbox: how to hand it over (off unless ticked)", true },
	{ "inviteReferred", "Whisper", "When another BFF seller passed the customer on to me" },
	{ "inviteUsual", "Whisper", "Invite for a returning customer who always wants the same thing (off unless ticked)", true },
	{ "busy", "Whisper", "When someone whispers a request while I am finishing an order (off unless ticked)", true },
	{ "sellAnswer", "Whisper", "When someone asks what I sell (off unless ticked)", true },
	{ "whereAnswer", "Whisper", "When someone asks where I am (off unless ticked)", true },
	{ "canYes", "Whisper", "When someone asks whether I can do something, and I can (off unless ticked)", true },
	{ "canNo", "Whisper", "When someone asks whether I can do something, and I cannot (off unless ticked)", true },
	{ "ready", "Whisper", "When a profession says their order is ready (off unless ticked)", true },
	{ "readyParty", "Party", "The same notice in the group (follows the tick above)", false, true },
	{ "ad", "Advert", "My advert" },
}
if ns.enchantOnly then
	local omit = { whereTo = true, whereToParty = true, collectParty = true, openingParty = true,
		raidLimitParty = true, raidShareParty = true, lockboxParty = true, ready = true, readyParty = true }
	for i = #LIST, 1, -1 do
		if omit[LIST[i][1]] then table.remove(LIST, i) end
	end
end
local ROW_H = 54
local page = { rows = {}, lang = nil }
local refresh

local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f
	page.lang = ns.Lang()
	page.langButton = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.langButton:SetSize(150, 22)
	page.langButton:SetPoint("TOPLEFT", 0, -2)
	page.langButton:SetScript("OnClick", function()
		page.lang = page.lang == "fr" and "en" or "fr"
		refresh()
	end)
	page.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.hint:SetPoint("LEFT", page.langButton, "RIGHT", 10, 0)
	page.hint:SetPoint("RIGHT", -4, 0)
	page.hint:SetJustifyH("LEFT")
	page.hint:SetText(ns.enchantOnly and L["BFF fills in {name}, {service}, {price}, {offer} and {reason} for you."] or L["A customer gets one whisper per visit. Words in {braces} are filled in: {name} {service} {price} {dests} {offer} {reason}."])

	-- modules bring their own messages (MSG_ROWS on the module table), listed before the advert
	if not page.merged then
		page.merged = true
		local have = {}
		for _, m in ipairs(LIST) do have[m[1]] = true end
		for _, mod in ipairs(ns.DisplayModules()) do
			for _, row in ipairs(type(mod.MSG_ROWS) == "table" and mod.MSG_ROWS or {}) do
				if not have[row[1]] then
					have[row[1]] = true
					table.insert(LIST, #LIST, row)
				end
			end
		end
	end
	for i, m in ipairs(LIST) do
		local key = m[1]
		local y = -32 - (i - 1) * ROW_H
		local row = {}
		row.on = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
		row.on:SetSize(22, 22)
		row.on:SetPoint("TOPLEFT", 0, y + 2)
		row.on:SetScript("OnClick", function(self)
			if m[4] then ns.db.msgOn[key] = self:GetChecked() and true or nil
			else ns.db.msgOff[key] = (not self:GetChecked()) or nil end
		end)
		row.on:SetShown(key ~= "ad" and not m[5])
		row.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		row.label:SetPoint("TOPLEFT", 26, y - 2)
		row.label:SetText(L[m[3]] .. "  |cff999999" .. L[m[2]] .. "|r")
		row.reset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		row.reset:SetSize(70, 20)
		row.reset:SetPoint("TOPRIGHT", 0, y - 18)
		row.reset:SetText(L["Default"])
		row.box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
		row.box:SetHeight(20)
		row.box:SetPoint("TOPLEFT", 32, y - 18)
		row.box:SetPoint("RIGHT", row.reset, "LEFT", -8, 0)
		row.box:SetAutoFocus(false)
		row.box:SetMaxLetters(255)
		-- the live example: this text as the customer reads it
		row.example = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		row.example:SetPoint("TOPLEFT", 34, y - 39)
		row.example:SetPoint("RIGHT", -4, 0)
		row.example:SetJustifyH("LEFT")
		row.example:SetWordWrap(false)
		function row.show(text)
			local ok, sample = pcall(ns.MsgSample, text or "", page.lang)
			sample = ok and sample or ""
			-- what the addon puts behind it, the first time a day
			if sample ~= "" and ns.SIGNS[key] and ns.db.sign ~= false and not sample:lower():find(ns.productName:lower(), 1, true) then
				sample = sample .. (ns.SIGNATURE[page.lang] or ns.SIGNATURE.en)
			end
			local over = #sample > 255
			row.example:SetText(L["They read"] .. ": |cffcccccc" .. sample:gsub("|", "||") .. "|r  "
				.. (over and "|cffff5555" or "|cff808080") .. L["%d of 255"]:format(#sample) .. "|r")
		end
		row.box:SetScript("OnTextChanged", function(self) row.show(self:GetText()) end)
		local function save()
			local text = row.box:GetText() or ""
			local own = ns.db.msg[page.lang]
			if text == "" or text == ns.MSG_DEFAULTS[page.lang][key] then own[key] = nil else own[key] = text end
			row.box:ClearFocus()
			refresh()
		end
		row.box:SetScript("OnEnterPressed", save)
		row.box:SetScript("OnEditFocusLost", save)
		row.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		row.reset:SetScript("OnClick", function()
			ns.db.msg[page.lang][key] = nil
			refresh()
		end)
		row.key, row.optIn = key, m[4]
		page.rows[i] = row
	end

	local y = -32 - #LIST * ROW_H - 8
	local function note(text, yy, x)
		local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("TOPLEFT", x or 2, yy)
		fs:SetPoint("RIGHT", -4, 0)
		fs:SetJustifyH("LEFT")
		fs:SetText(text)
		return fs
	end
	local function box(yy, x, width, max)
		local b = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
		b:SetHeight(20)
		b:SetPoint("TOPLEFT", x, yy)
		if width then b:SetWidth(width) else b:SetPoint("RIGHT", -6, 0) end
		b:SetAutoFocus(false)
		b:SetMaxLetters(max)
		b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
		b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		return b
	end

	-- Words: the user's own trigger and ignore words
	y = UI.Section(f, L["Words"], y)
	note(L["Your own words, in any language or alphabet, separated by commas (50 at most)."], y)
	page.words = {}
	for i, w in ipairs({ { "trigger", "A public line with one of these counts as asking:" },
		{ "ignore", "A line with one of these is never a request:" } }) do
		note(L[w[2]], y - 18)
		local b = box(y - 34, 8, nil, 1200)
		b:SetScript("OnEditFocusLost", function(self)
			ns.Radar.SetWords(w[1], self:GetText())
			self:SetText(table.concat(ns.db.words[w[1]], ", "))
		end)
		page.words[w[1]] = b
		y = y - 44
	end
	y = y - 26

	-- Quick replies
	y = UI.Section(f, L["Quick replies"], y)
	note(L["The buttons in the conversation window. An empty box removes its button."], y)
	page.quick = {}
	for i = 1, ns.QUICK_MAX do
		local b = box(y - 20 - math.floor((i - 1) / 2) * 24, 8 + ((i - 1) % 2) * 250, 230, 60)
		b:SetScript("OnEditFocusLost", function(self)
			local lang = page.lang
			if type(ns.db.quick) ~= "table" then ns.db.quick = {} end
			local own = ns.db.quick[lang] or {}
			ns.db.quick[lang] = own
			local text = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
			-- every slot is written so the list stays a plain array of six strings ("" = no button)
			for n = 1, ns.QUICK_MAX do
				if own[n] == nil then own[n] = ns.QUICK_DEFAULTS[lang][n] or "" end
			end
			own[i] = text
			ns.Signal("DESK_CHANGED")
		end)
		page.quick[i] = b
	end
	page.quickReset = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	page.quickReset:SetSize(70, 20)
	page.quickReset:SetPoint("TOPRIGHT", 0, y - 20)
	page.quickReset:SetText(L["Default"])
	page.quickReset:SetScript("OnClick", function()
		if type(ns.db.quick) == "table" then ns.db.quick[page.lang] = nil end
		refresh()
	end)
	y = y - 20 - 3 * 24 - 4
	-- lines you keep typing yourself, offered as quick replies: a click puts one in the first free box (or the last)
	page.learned = note("", y, 0)
	page.suggest = {}
	for i = 1, 3 do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(150, 20)
		b:SetPoint("TOPLEFT", 130 + (i - 1) * 154, y + 3)
		local fs = b.GetFontString and b:GetFontString()
		if fs and fs.SetWordWrap then fs:SetWordWrap(false) end
		b:SetScript("OnClick", function(self)
			if not self.line then return end
			local lang = page.lang
			if type(ns.db.quick) ~= "table" then ns.db.quick = {} end
			local own = ns.db.quick[lang] or {}
			ns.db.quick[lang] = own
			local slot = ns.QUICK_MAX
			for n = 1, ns.QUICK_MAX do
				if own[n] == nil then own[n] = ns.QUICK_DEFAULTS[lang][n] or "" end
			end
			for n = ns.QUICK_MAX, 1, -1 do
				if own[n] == "" then slot = n end
			end
			own[slot] = self.line
			ns.Signal("DESK_CHANGED")
			refresh()
		end)
		page.suggest[i] = b
	end
	y = y - 28

	-- Whisper tab cleanup
	y = UI.Section(f, L["Whisper tabs"], y)
	page.tabsOn = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	page.tabsOn:SetSize(22, 22)
	page.tabsOn:SetPoint("TOPLEFT", 0, y + 2)
	page.tabsOn:SetScript("OnClick", function(self) ns.Chats.TabSettings().on = self:GetChecked() and true or false end)
	local lead = note(L["While the shop is open, close the game's whisper tabs that have been quiet for"], y - 3, 26)
	lead:ClearAllPoints()
	lead:SetPoint("TOPLEFT", 26, y - 3)
	page.tabsMin = box(y, 0, 30, 2)
	page.tabsMin:ClearAllPoints()
	page.tabsMin:SetPoint("LEFT", lead, "RIGHT", 10, 0)
	if page.tabsMin.SetNumeric then page.tabsMin:SetNumeric(true) end
	page.tabsMin:SetScript("OnEditFocusLost", function(self)
		local s = ns.Chats.TabSettings()
		s.minutes = tonumber(self:GetText()) or s.minutes
		self:SetText(tostring(ns.Chats.TabSettings().minutes))
	end)
	local tail = note(L["minutes (never one with unread messages, never in combat)"], y - 22, 26)
	tail:SetTextColor(0.6, 0.6, 0.6)
	return f
end

function refresh()
	if not page.frame then return end
	ns.db.msg[page.lang] = ns.db.msg[page.lang] or {}
	page.langButton:SetText(page.lang == "fr" and L["Editing: French"] or L["Editing: English"])
	for _, row in ipairs(page.rows) do
		if row.optIn then row.on:SetChecked(ns.db.msgOn[row.key] and true or false)
		else row.on:SetChecked(not ns.db.msgOff[row.key]) end
		if not row.box:HasFocus() then row.box:SetText(ns.Msg(row.key, page.lang)) end
		row.show(row.box:HasFocus() and row.box:GetText() or ns.Msg(row.key, page.lang))
		row.reset:SetEnabled(ns.db.msg[page.lang][row.key] ~= nil)
	end
	ns.Radar.LoadWords()
	for kind, b in pairs(page.words) do
		if not b:HasFocus() then b:SetText(table.concat(ns.db.words[kind], ", ")) end
	end
	local own = type(ns.db.quick) == "table" and ns.db.quick[page.lang]
	for i, b in ipairs(page.quick) do
		local text = type(own) == "table" and own[i]
		if text == nil or text == false then text = ns.QUICK_DEFAULTS[page.lang][i] or "" end
		if not b:HasFocus() then b:SetText(text) end
	end
	local often = ns.Chats.Suggestions(page.lang, 3)
	page.learned:SetText(#often > 0 and L["You often type:"] or "")
	for i, b in ipairs(page.suggest) do
		local v = often[i]
		b:SetShown(v ~= nil)
		if v then
			b.line = v.text
			b:SetText(v.text)
		end
	end
	local tabs = ns.Chats.TabSettings()
	page.tabsOn:SetChecked(tabs.on and true or false)
	if not page.tabsMin:HasFocus() then page.tabsMin:SetText(tostring(tabs.minutes)) end
end

-- Every text the addon sends lives in its own window (Settings > General > "Open the texts", or /bff texts):
-- it is long, and it is something you set up once, so it does not take a tab.
local win
local WIN_W, WIN_H = 720, 580
local function open()
	if not win then
		win = CreateFrame("Frame", "BFFTexts", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		win:SetSize(WIN_W, WIN_H)
		win:SetPoint("CENTER")
		if win.SetBackdrop then
			win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
				edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
			win:SetBackdropColor(0.06, 0.05, 0.04, 1)
		end
		win:SetFrameStrata("HIGH")
		if win.SetToplevel then win:SetToplevel(true) end
		win:SetClampedToScreen(true)
		win:SetMovable(true)
		win:EnableMouse(true)
		win:RegisterForDrag("LeftButton")
		win:SetScript("OnDragStart", function(self) if ns.Look and ns.Look.Locked() then return end self:StartMoving() end)
		win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
		if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = "BFFTexts" end -- Escape closes it
		win.bffTitle = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		win.bffTitle:SetPoint("TOP", 0, -12)
		win.bffTitle:SetText(L["Every text the addon sends"])
		local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 0, 0)
		local scroll = CreateFrame("ScrollFrame", "BFFTextsScroll", win, "UIPanelScrollFrameTemplate")
		scroll:SetPoint("TOPLEFT", 14, -38)
		scroll:SetPoint("BOTTOMRIGHT", -34, 12)
		local child = CreateFrame("Frame", nil, scroll)
		child:SetSize(WIN_W - 56, 32 + (#LIST + 12) * ROW_H + 8 + 138 + 154 + 60)
		scroll:SetScrollChild(child)
		build(child)
		child:SetHeight(32 + #LIST * ROW_H + 8 + 138 + 154 + 60) -- the modules' own messages are in the list by now
		if ns.Look then ns.Look.Apply(win) end
	end
	win:Show()
	if win.Raise then win:Raise() end
	refresh()
end
ns.Texts = { Open = open, Toggle = function() if win and win:IsShown() then win:Hide() else open() end end,
	Refresh = function() if win and win:IsShown() then refresh() end end }
ns.Listen("READY", function() ns.Listen("MODULES_CHANGED", ns.Texts.Refresh) end)
