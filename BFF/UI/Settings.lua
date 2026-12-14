-- The Settings tab: a list of short sections on the left, the chosen one on the right. Each section shows the few
-- options most people change and folds the rest under "More options"; every option is a plain sentence with an
-- example in its tooltip, and each section has its own "Back to defaults". The search box finds an option by its
-- sentence. BFF.UI.Gear(parent, sectionId) is a small gear other tabs place to open their own section here.
local ADDON, ns = ...
local L = ns.L
local UI, Pr = ns.UI, ns.Pricing

local SECTIONS = {
	{ "general", "General" }, { "sell", "What I sell" }, { "listen", "Listening" }, { "advert", "Advert" },
	{ "auto", "Automation" }, { "queue", "Queue" }, { "look", "Look" }, { "data", "Data" }, { "stations", "Presets" },
	{ "language", "Language" },
}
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
local LIST_W, ROW_H = 132, 26
local page = { sections = {}, order = {}, options = {}, current = "general" }
UI.SettingsPage = page

local function changed() ns.Signal("DESK_CHANGED") end
local function tip(widget, title, text)
	widget:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 0.82, 0, 1, true)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ---------------------------------------------------------------------------------------------
-- Rows. A section is a column of rows; `more` rows are folded under "More options".
local function row(sec, h, text, tipText, more)
	local r = CreateFrame("Frame", nil, sec.frame)
	r.h, r.more = h or ROW_H, more and true or false
	r.glow = r:CreateTexture(nil, "BACKGROUND")
	r.glow:SetAllPoints()
	r.glow:SetColorTexture(1, 0.82, 0, 0.18)
	r.glow:Hide()
	sec.rows[#sec.rows + 1] = r
	if text then
		page.options[#page.options + 1] = { section = sec.id, text = text, tip = tipText, row = r, more = r.more,
			hay = (text .. " " .. (tipText or "")):lower() }
	end
	return r
end
local function label(r, text, x, font)
	local fs = r:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	fs:SetPoint("LEFT", x or 0, 0)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	fs:SetText(text)
	return fs
end
-- A tick: "Sentence."
local function tick(sec, text, tipText, get, set, more)
	local r = row(sec, ROW_H, text, tipText, more)
	local c = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
	c:SetSize(24, 24)
	c:SetPoint("LEFT", 0, 0)
	local fs = label(r, text, 26)
	fs:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	c:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		changed()
	end)
	tip(c, text, tipText)
	sec.refreshers[#sec.refreshers + 1] = function() c:SetChecked(get() and true or false) end
	r.check = c
	return r
end
-- A choice: "Sentence" and a drop-down on the right. choices = { { value, text }, ... }
local function pick(sec, text, tipText, choices, get, set, more, width)
	local r = row(sec, ROW_H, text, tipText, more)
	local d = UI.Dropdown(r, width or 190, nil, choices, get, function(v)
		set(v)
		changed()
	end)
	d:SetPoint("RIGHT", 0, 0)
	local fs = label(r, text, 4)
	fs:SetPoint("RIGHT", d, "LEFT", -8, 0)
	tip(d, text, tipText)
	sec.refreshers[#sec.refreshers + 1] = d.Update
	r.drop = d
	return r
end
-- A sentence with a button on the right.
local function action(sec, text, buttonText, tipText, run, more, width)
	local r = row(sec, ROW_H, text, tipText, more)
	local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	b:SetSize(width or 150, 22)
	b:SetPoint("RIGHT", 0, 0)
	b:SetText(buttonText)
	b:SetScript("OnClick", function(self) run(self) UI.Refresh() end)
	local fs = label(r, text, 4)
	fs:SetPoint("RIGHT", b, "LEFT", -8, 0)
	tip(b, text, tipText)
	r.button = b
	return r
end
-- A grey explanation. get() may give the text at each refresh.
local function note(sec, text, more, get, h)
	local r = row(sec, h or 20, nil, nil, more)
	local fs = label(r, text or "", 4, "GameFontDisableSmall")
	fs:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	fs:SetWordWrap(true)
	if get then sec.refreshers[#sec.refreshers + 1] = function() fs:SetText(get() or "") end end
	r.text = fs
	return r
end
-- A button that needs a second click within five seconds (deletions, back to defaults).
local function twice(b, text, run)
	b:SetText(text)
	b:SetScript("OnClick", function(self)
		if self.armed and GetTime() - self.armed < 5 then
			self.armed = nil
			self:SetText(text)
			run()
			UI.Refresh()
		else
			self.armed = GetTime()
			self:SetText("|cffff4c4c" .. L["Click again to confirm"] .. "|r")
			if C_Timer and C_Timer.After then C_Timer.After(5, function() if self.armed then self.armed = nil self:SetText(text) end end) end
		end
	end)
end

local function layout(sec)
	local y = 0
	for _, r in ipairs(sec.rows) do
		local show = (not r.more or sec.open) and (not r.visible or r.visible())
		r:SetShown(show)
		if show then
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, y)
			r:SetPoint("RIGHT", sec.frame, "RIGHT", 0, 0)
			r:SetHeight(r.h)
			y = y - r.h
		end
	end
	sec.height = -y
	if sec.toggle then
		sec.toggle:SetText((sec.open and "|TInterface\\Buttons\\UI-MinusButton-Up:14|t " or "|TInterface\\Buttons\\UI-PlusButton-Up:14|t ") .. L["More options"])
	end
end

-- Puts the rows in their final order: the usual ones, "More options", the folded ones, "Back to defaults".
local function finish(sec, reset)
	local main, more = {}, {}
	for _, r in ipairs(sec.rows) do
		if r.more then more[#more + 1] = r else main[#main + 1] = r end
	end
	sec.rows = main
	if #more > 0 then
		local r = row(sec, ROW_H + 4)
		sec.toggle = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
		sec.toggle:SetSize(160, 22)
		sec.toggle:SetPoint("LEFT", 0, -2)
		sec.toggle:SetScript("OnClick", function()
			sec.open = not sec.open
			UI.Refresh()
		end)
		for _, m in ipairs(more) do sec.rows[#sec.rows + 1] = m end
	end
	sec.reset = reset
	if reset then
		local r = row(sec, ROW_H + 10)
		local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
		b:SetSize(160, 22)
		b:SetPoint("BOTTOMLEFT", 0, 0)
		twice(b, L["Back to defaults"], function()
			reset()
			changed()
		end)
		tip(b, L["Back to defaults"], L["Only the options of this section go back to how a new install has them."])
		sec.resetButton = b
	end
end

-- ---------------------------------------------------------------------------------------------
-- The sections

local function services()
	local out = {}
	for _, m in ipairs(ns.ActiveModules()) do
		for _, s in ipairs(m.services or {}) do out[#out + 1] = s end
	end
	return out
end

local function buildGeneral(sec)
	local setup = row(sec, 44)
	setup.visible = function() return not ns.db.setupDone end
	local w = label(setup, L["Welcome! Check what you sell and your prices, choose how much BFF may do alone, and you are set."], 4)
	w:SetPoint("RIGHT", setup, "RIGHT", -120, 0)
	w:SetWordWrap(true)
	page.done = CreateFrame("Button", nil, setup, "UIPanelButtonTemplate")
	page.done:SetSize(110, 22)
	page.done:SetPoint("RIGHT", 0, 0)
	page.done:SetText(L["I'm set"])
	page.done:SetScript("OnClick", function()
		ns.db.setupDone = true
		UI.ShowPage("desk")
	end)

	pick(sec, L["How I like to work"], L["Example: 'From chats' opens a conversation window for each customer on its own; 'From the Desk' opens nothing until you click Chat on a row."],
		{ { "desk", L["From the Desk"] }, { "chat", L["From chats"] } }, function() return ns.db.ui.style or "desk" end,
		function(v) ns.db.ui.style = v end)
	do -- one drop-down: no sound, or which of the game's sounds (heard at once when picked)
		local sounds = { { "off", L["No sound"] } }
		for _, one in ipairs(ns.SOUNDS) do sounds[#sounds + 1] = { one[1], L[one[2]] } end
		pick(sec, L["Sound on a new request"], L["Example: pick 'Coins' and you hear it at once; that is the sound when someone in Trade asks for a portal from then on. 'No sound' is silence."],
			sounds, function() return ns.db.sound == false and "off" or ns.db.soundKit or "raid" end, function(v)
				if v == "off" then ns.db.sound = false else ns.db.sound, ns.db.soundKit = true, v ns.Chime(v) end
			end)
	end
	tick(sec, L["Pop up new requests"], L["Example: a small card 'Anna wants a portal to Stormwind' with Invite and Dismiss, even when the window is closed."],
		function() return ns.db.ui.alerts ~= false end, function(on) ns.db.ui.alerts = on end)
	tick(sec, L["Show the one-key bar"], L["The small bar with the button that does the next thing. Bind a key to it in Options > Keybindings > BFF."],
		function() return ns.db.ui.bar ~= false end, function(on)
			ns.db.ui.bar = on
			if ns.Bar then ns.Bar.Apply() end
		end)
	tick(sec, L["Show the minimap button"], L["Example: left click opens the window, right click opens these settings."],
		function() return ns.db.ui.minimap ~= false end, function(on)
			ns.db.ui.minimap = on
			if ns.MinimapRefresh then ns.MinimapRefresh() end
		end)
	tick(sec, L["Hide the window while I am in combat"], L["Example: a guard attacks you, the window goes away; it comes back when the fight is over."],
		function() return ns.db.ui.hideCombat end, function(on) ns.db.ui.hideCombat = on or nil end)
	action(sec, L["Edit every text the addon sends"], L["Open the texts"], L["Example: change the quick reply 'omw' to 'On my way!', or reword the invite whisper. Every whisper, party line, quick reply and advert is yours to edit, per language."],
		function() UI.ShowPage("messages") end)
	action(sec, L["See what the addon did (invites, whispers, trades)"], L["Open the log"], L["Example: 'To Anna: portal to Stormwind, 20s' with the time it was sent. Also /bff log."],
		function() if ns.LogWindow then ns.LogWindow.Open() end end, true)
	action(sec, L["Answer the first-run questions again"], L["Open the setup"], L["Example: what you sell, your prices, how much the addon does alone. Also /bff setup."],
		function() if ns.Setup then ns.Setup.Open() end end, true)
	action(sec, L["Read what changed in this version"], L["What's new"], L["Example: the short list shown once after an update."],
		function() if ns.News then ns.News.Open() end end, true)
	finish(sec, function()
		local db = ns.db
		db.soundKit, db.sound, db.ui.alerts, db.ui.bar, db.ui.minimap, db.ui.hideCombat, db.ui.style = nil, true, nil, nil, nil, nil, "desk"
		if ns.Bar then ns.Bar.Apply() end
		if ns.MinimapRefresh then ns.MinimapRefresh() end
	end)
end

-- One service: on/off, pricing mode, amount, pay first, and how the customer will read it.
local function serviceRow(sec, s)
	local function cfg()
		local db = ns.db
		if type(db.prices[s.id]) ~= "table" then db.prices[s.id] = { mode = (s.price and s.price.mode) or "tips", amount = s.price and s.price.amount } end
		return db.prices[s.id]
	end
	local title = ns.Tr(tostring(s.title or s.id)) -- module texts are fetched at load, before the language choice is known
	local r = row(sec, s.guesses and 126 or 100, L["I sell: %s"]:format(title), L["Example: untick Water to stop answering water requests; set Portals to 'Fixed price' and 1g."])
	local c = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
	c:SetSize(24, 24)
	c:SetPoint("TOPLEFT", 0, 0)
	c:SetScript("OnClick", function(self)
		ns.db.sell[s.id] = self:GetChecked() and true or false
		changed()
	end)
	tip(c, L["I sell: %s"]:format(title), L["Off: requests for it are still listed, but nobody is answered or invited for it."])
	local icon = r:CreateTexture(nil, "ARTWORK")
	icon:SetSize(20, 20)
	icon:SetPoint("LEFT", c, "RIGHT", 2, 0)
	icon:SetTexture(s.icon)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
	name:SetWidth(104)
	name:SetJustifyH("LEFT")
	name:SetWordWrap(false)
	name:SetText(title)
	local choices = {}
	for _, m in ipairs(s.modes or Pr.MODES) do choices[#choices + 1] = { m, L[MODE_NAME[m] or m] } end
	local mode = UI.Dropdown(r, 164, nil, choices, function() return cfg().mode end, function(m)
		cfg().mode = m
		changed()
	end)
	mode:SetPoint("LEFT", name, "RIGHT", 4, 0)
	tip(mode, L["How this is priced"], L["Click to change. Tips are never asked for, and nobody is marked unpaid for not tipping."])
	local amount = UI.MoneyBox(r, function(copper)
		if copper then cfg().amount = copper end
		changed()
	end, changed)
	amount:SetPoint("LEFT", mode, "RIGHT", 10, 0)
	amount:Tip(L["Amount"], L["Gold, silver and copper. Tab moves to the next field, Enter saves."])
	local per = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	per:SetPoint("LEFT", amount, "RIGHT", 4, 0)
	per:SetText(ns.Tr(s.per or ""))

	local first = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate")
	first:SetSize(20, 20)
	first:SetPoint("TOPLEFT", 26, -25)
	first:SetScript("OnClick", function(self)
		cfg().first = self:GetChecked() and true or nil
		changed()
	end)
	tip(first, L["pay first"], L["The customer pays before being served. Off: you serve first and the one-key button offers the trade after."])
	local firstLabel = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	firstLabel:SetPoint("LEFT", first, "RIGHT", 1, 0)
	firstLabel:SetText(L["pay first"])
	local preview = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	preview:SetPoint("TOPLEFT", 130, -29)
	preview:SetPoint("RIGHT", r, "RIGHT", -4, 0)
	preview:SetJustifyH("LEFT")
	preview:SetWordWrap(false)

	-- your own way of saying the price, in place of the wording the addon writes ("20s + tip if you like")
	local ownLabel = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	ownLabel:SetPoint("TOPLEFT", 26, -53)
	ownLabel:SetText(L["Say the price my way:"])
	local own = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
	own:SetHeight(20)
	own:SetPoint("LEFT", ownLabel, "RIGHT", 10, 0)
	own:SetPoint("RIGHT", r, "RIGHT", -6, 0)
	own:SetAutoFocus(false)
	own:SetMaxLetters(120)
	tip(own, L["Say the price my way:"], L["Example: type '20s, tips welcome :)' and customers read that instead of '20s + tip if you like'. Write {price} where the amount goes if it should follow the amount above. Empty: the addon's wording. Saved for the language you play in."])
	local function saveOwn()
		Pr.setPhrase(s.id, ns.Lang(), own:GetText())
		own:ClearFocus()
		changed()
	end
	own:SetScript("OnEnterPressed", saveOwn)
	own:SetScript("OnEditFocusLost", saveOwn)
	own:SetScript("OnEscapePressed", function(self) self:ClearFocus() changed() end)
	sec.refreshers[#sec.refreshers + 1] = function()
		if not own:HasFocus() then own:SetText(Pr.ownPhrase(s.id, ns.Lang()) or "") end
	end

	-- what the addon does on its own for a public request for this service
	local D = ns.Desk
	local autoLabel = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	autoLabel:SetPoint("TOPLEFT", 26, -79)
	autoLabel:SetText(s.unclear and L["When they do not say which one:"] or L["On a request in public chat:"])
	local hows = { { "both", L["invite and whisper"] } }
	if s.unclear then hows[#hows + 1] = { "whisper", L["whisper only"] } end
	hows[#hows + 1] = { "invite", L["invite only"] }
	hows[#hows + 1] = { "nothing", L["do nothing"] }
	local auto = UI.Dropdown(r, 170, nil, hows, function() return D.ApproachOf(s.id) end, function(v) D.SetApproach(s.id, v) changed() end)
	auto:SetPoint("LEFT", autoLabel, "RIGHT", 8, 0)
	tip(auto, autoLabel:GetText(), s.unclear
		and L["Example: \"LF enchanter\" or \"LF mage for a portal\" with nothing more. The whisper asks which one they need; once they name it they are invited. A request that says what they want is always invited and whispered, and so is a whisper to you. The request is listed on the Desk either way."]
		or L["What the addon does on its own when someone asks for this in public chat. A whisper to you is always answered. The request is listed on the Desk either way."])
	-- and when the nearest recipe we have is only a guess at what they mean
	local guess, guessLabel
	if s.guesses then
		guessLabel = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		guessLabel:SetPoint("TOPLEFT", 26, -105)
		guessLabel:SetText(L["When I can only guess which one:"])
		guess = UI.Dropdown(r, 170, nil, { { "whisper", L["whisper only"] }, { "both", L["invite and whisper"] }, { "nothing", L["do nothing"] } },
			function() return D.GuessOf(s.id) end, function(v) D.SetGuess(s.id, v) changed() end)
		guess:SetPoint("LEFT", guessLabel, "RIGHT", 8, 0)
		tip(guess, guessLabel:GetText(), L["Example: they ask for \"+6 stats on chest\" and the nearest you have is +4. The whisper asks whether that is the one they need; a yes gets them invited. When one thing they ask for is clear and another is a guess, they are invited as always."])
	end
	sec.refreshers[#sec.refreshers + 1] = function()
		local on = ns.db.sell[s.id] ~= false
		auto.Update()
		auto:SetEnabled(on)
		autoLabel:SetAlpha(on and 1 or 0.4)
		if guess then
			guess.Update()
			guess:SetEnabled(on)
			guessLabel:SetAlpha(on and 1 or 0.4)
		end
	end

	sec.refreshers[#sec.refreshers + 1] = function()
		local p = cfg()
		local on = ns.db.sell[s.id] ~= false
		local needs = HAS_AMOUNT[p.mode] or false
		c:SetChecked(on)
		mode.Update()
		mode:SetEnabled(on)
		amount:SetShown(needs)
		per:SetShown(needs)
		first:SetShown(needs)
		firstLabel:SetShown(needs)
		first:SetChecked(p.first and true or false)
		if needs then amount:SetCopper(p.amount or 0) end
		preview:SetText("|cff999999" .. L["They read"] .. ":|r  " .. Pr.phrase(p, ns.Lang(), nil, nil, s.id))
		for _, w in ipairs({ icon, name, preview }) do w:SetAlpha(on and 1 or 0.4) end
	end
end

local function buildSell(sec)
	local list = services()
	note(sec, L["These belong to this character. Customers, blocked players and earnings are shared by all your characters."])
	for _, s in ipairs(list) do serviceRow(sec, s) end
	if #list == 0 then
		note(sec, L["No service module is active for this character."] .. " " .. L["Enable BFF_Mage or BFF_Enchanting in the AddOns list, or log in with a character that can sell something."], false, nil, 44)
	end
	-- prices and the shop by place
	local Pr = ns.Pricing
	local function levels()
		local out = {}
		for _, lv in ipairs(Pr.LEVELS) do
			local pct = Pr.percentOf(lv)
			local name = lv == "low" and L["Low"] or lv == "high" and L["High"] or L["Normal"]
			out[#out + 1] = { lv, lv == "normal" and name or ("%s (%+d%%)"):format(name, pct) }
		end
		return out
	end
	local function level(key, text, tipText)
		return pick(sec, text, tipText, levels, function() local v = Pr.place()[key] return (v == "low" or v == "high") and v or "normal" end,
			function(v) Pr.place()[key] = v ~= "normal" and v or nil end)
	end
	note(sec, nil, false, function()
		local where = ns.Place and ns.Place.InCity()
		local lv, pct = Pr.level()
		local name = lv == "low" and L["Low"] or lv == "high" and L["High"] or L["Normal"]
		return (where == nil and L["Prices by place"] or where and L["Right now: in a major city"] or L["Right now: outside a major city"])
			.. (where ~= nil and (": " .. (pct ~= 0 and ("%s (%+d%%)"):format(name, pct) or name)) or "")
	end)
	level("inCity", L["My prices in a major city"], L["Example: 'Low (-20%)' in Stormwind, where other sellers stand: 20s becomes 16s. A price already told to a customer does not change."])
	level("outside", L["My prices outside a major city"], L["Example: 'High (+25%)' at a dungeon door, where you are the only one: 20s becomes 25s. Tips-only and free services stay as they are."])
	local function percent(key, text, tipText)
		local r = row(sec, ROW_H, text, tipText, true)
		local box = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
		box:SetSize(54, 20)
		box:SetPoint("RIGHT", -4, 0)
		box:SetAutoFocus(false)
		if box.SetMaxLetters then box:SetMaxLetters(5) end
		local fs = label(r, text, 4)
		fs:SetPoint("RIGHT", box, "LEFT", -12, 0)
		local function save(self)
			local v = tonumber(((self:GetText() or ""):gsub("[%%%s+]", "")))
			if v then
				if key == "low" then v = -math.abs(v) else v = math.abs(v) end
				Pr.place()[key] = math.max(-90, math.min(500, math.floor(v + 0.5)))
			end
			self:ClearFocus()
			changed()
			UI.Refresh()
		end
		box:SetScript("OnEnterPressed", save)
		box:SetScript("OnEditFocusLost", save)
		box:SetScript("OnEscapePressed", function(self) self:ClearFocus() UI.Refresh() end)
		tip(box, text, tipText)
		sec.refreshers[#sec.refreshers + 1] = function() if not box:HasFocus() then box:SetText(("%+d%%"):format(Pr.percentOf(key))) end end
		return r
	end
	percent("low", L["'Low' changes my prices by"], L["Example: -20% makes 20s into 16s. Amounts above one silver are rounded to whole silver."])
	percent("high", L["'High' changes my prices by"], L["Example: +25% makes 20s into 25s."])
	tick(sec, L["Work with other BFF sellers"], L["Your addon and theirs talk through a hidden channel, nothing shows in chat. Someone whispers you for a thing you cannot do: a seller nearby who can gets the request on their Desk, and their addon invites or whispers by its own settings; your communities and favourites first (the Community tab). The customer hears nothing extra from you. The Market panel also shows what is asked for in other zones. Sent: where you are, your class, what you sell, whether your shop is open, how many customers you passed on this week, thanks received, whether you teleport to customers in other cities, and the names of the communities you list. Never sent: prices, earnings, conversations, your customer list."],
		function() return ns.Net.Enabled() end, function(on)
			ns.db.net = on and true or false
			if on then ns.Net.Join() else ns.Net.Leave() end
		end)
	tick(sec, L["Remind me to open the shop after 5 minutes in a major city"], L["Example: you hearth to Ironforge with the shop closed: five minutes later one line in chat reminds you, without a sound. The shop never opens by itself."],
		function() return Pr.place().openIn end, function(v) Pr.place().openIn = v or nil end)
	tick(sec, L["Close the shop when I leave a major city"], L["Example: you take a portal out to go questing and stop being offered customers. Opening it by hand afterwards is respected."],
		function() return Pr.place().closeOut end, function(v) Pr.place().closeOut = v or nil end)
	tick(sec, L["Use BFF on this character"], L["Example: untick it on an alt that sells nothing: BFF then does nothing there, no chat reading, no buttons. Unticking reloads the interface. To turn it back on, type /bff on that character."],
		function() return ns.Switch.On() end, function(v) ns.Switch.Set(v) end)
	-- copy from another character
	local from
	local r = row(sec, ROW_H, L["Copy what another character sells and its prices"], L["Example: your second mage starts with the prices of the first. Stock targets and the automation level come too."], true)
	local function choices()
		local out = {}
		for _, key in ipairs(ns.Chars.List()) do out[#out + 1] = { key, key } end
		if #out == 0 then out[1] = { false, L["no other character yet"] } end
		return out
	end
	local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	b:SetSize(90, 22)
	b:SetPoint("RIGHT", 0, 0)
	twice(b, L["Copy"], function()
		if from and ns.Chars.CopyFrom(from) then ns.Print(L["Setup copied from %s."]:format(from)) end
	end)
	local d = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	d:SetSize(200, 22)
	d:SetPoint("RIGHT", b, "LEFT", -6, 0)
	d:SetScript("OnClick", function(self)
		local options = {}
		for i, c in ipairs(choices()) do
			options[i] = { text = c[2], checked = c[1] == from, pick = function() from = c[1] or nil UI.Refresh() end }
		end
		UI.OpenMenu(self, options)
	end)
	local fs = label(r, L["Copy from"], 4)
	fs:SetPoint("RIGHT", d, "LEFT", -8, 0)
	tip(d, L["Copy what another character sells and its prices"], L["Example: your second mage starts with the prices of the first. Stock targets and the automation level come too."])
	sec.refreshers[#sec.refreshers + 1] = function()
		if from and not (ns.db.chars and ns.db.chars[from]) then from = nil end
		d:SetText(from or L["choose a character"])
		b:SetEnabled(from and true or false)
	end
	page.copyFrom = function(key) from = key end
	finish(sec, function()
		for _, s in ipairs(services()) do
			local p = s.price or {}
			ns.db.prices[s.id] = { mode = p.mode or "tips", amount = p.amount, first = p.first }
			ns.db.sell[s.id] = true
		end
	end)
end

local function buildListen(sec)
	tick(sec, L["Tell me about requests while the shop is closed"], L["Off: a closed shop is silent, no sound and no pop-up; requests are still listed in the window. On: the sound and the pop-up come as usual, and you decide."],
		function() return ns.db.ui.closedAlerts == true end, function(on) ns.db.ui.closedAlerts = on or nil end)
	local LISTEN = {
		{ "trade", "I listen to the Trade channel", "Example: 'LF port to SW' said in Trade is read.", false },
		{ "general", "I listen to the General channel", "Example: 'any mage for water?' said in General is read.", false },
		{ "whisper", "I listen to whispers", "Example: someone whispers 'port IF pls': they are answered and invited.", false },
		{ "group", "I listen to my group", "Example: a customer in your party says 'and 2 stacks of water': it is added to their order.", false },
		{ "say", "I listen to Say and Yell", "Example: someone next to you says 'mage? portal please'.", true },
		{ "other", "I listen to the other channels", "Example: LookingForGroup or a custom channel you joined.", true },
	}
	for _, c in ipairs(LISTEN) do
		tick(sec, L[c[2]], L[c[3]], function() return ns.db.listen[c[1]] end, function(on) ns.db.listen[c[1]] = on end, c[4])
	end
	finish(sec, function()
		for _, c in ipairs(LISTEN) do ns.db.listen[c[1]] = true end
	end)
end

local function buildAdvert(sec)
	action(sec, L["Edit my adverts (one per thing I sell)"], L["Open the adverts"], L["Example: one advert for portals and one for enchanting, each with its own channel; untick one to stop sending it."],
		function() UI.ShowPage("adverts") end)
	pick(sec, L["My advert goes to"], L["Example: Trade in a city; Say when you stand at a meeting stone. It is only ever sent by your own click."],
		{ { "trade", L["Trade"] }, { "general", L["General"] }, { "say", L["Say"] }, { "yell", L["Yell"] } },
		function() return ns.db.ad.channel or "trade" end, function(v) ns.db.ad.channel = v end)
	note(sec, nil, false, function()
		return "|cff999999" .. L["They read"] .. ":|r  |cffffffff" .. ((ns.Advert and ns.Advert.Text()) or L["Nothing to advertise: no service is ready."]) .. "|r"
	end, 34)
	note(sec, L["The words of your adverts are written on the Adverts tab and in the Texts window (/bff texts)."])
	finish(sec, function() ns.db.ad.channel, ns.db.ad.key = "trade", nil end)
end

local function buildAuto(sec)
	note(sec, L["How much BFF may do on its own"]).text:SetFontObject("GameFontNormal")
	for _, a in ipairs(AUTO) do
		local r = tick(sec, L[a[2]], L[a[3]], function() return (tonumber(ns.db.auto) or 2) == a[1] end, function() ns.db.auto = a[1] end)
		r.check:SetScript("OnClick", function()
			ns.db.auto = a[1]
			changed()
		end)
	end
	tick(sec, L["Whisper the customer when inviting them"], L["Off: they are invited without a word, and get the price in party chat once they join."],
		function() return not ns.db.msgOff.invite end, function(on) ns.db.msgOff.invite = (not on) or nil end)
	tick(sec, L["Name the addon once a day per customer"], L["Example: \"hey Anna, inviting you for a portal to Stormwind - tips welcome (via Mage's BFF addon)\". The first whisper carries it, or the thank-you when there was none, whatever you wrote in your own texts. Never in your advert or a public channel."],
		function() return ns.db.sign ~= false end, function(on) if on then ns.db.sign = nil else ns.db.sign = false end end)
	tick(sec, L["Remove served customers from my group"], L["After the time set below, on your next key press. The game does not allow it without a key press."],
		function() return ns.db.autoKick end, function(on) ns.db.autoKick = on end)
	tick(sec, L["Mark the customer when I open the trade"], L["When the next step for a customer is opening the trade, your click on that step or your one-key press also puts a raid icon over their head, so you find them in a crowd: press once to mark them, walk over, press again to trade. The game lets an addon set an icon only on a press of yours. The icon button in their conversation window marks them at any time."],
		function() return ns.db.autoMark == true end, function(on) ns.db.autoMark = on and true or false end)
	local delays = {}
	for _, d in ipairs({ 10, 20, 30, 45, 60, 90, 120, 300 }) do
		delays[#delays + 1] = { d, d >= 120 and L["%d min"]:format(d / 60) or L["%d sec"]:format(d) }
	end
	local kick = pick(sec, L["Served customers stay in my group for"], L["Time for them to take the portal before the one-key button offers to remove them (or to leave, when someone else leads the group). Click to change."],
		delays, function() return tonumber(ns.db.kickDelay) or 45 end, function(v) ns.db.kickDelay = v end, false, 110)
	sec.refreshers[#sec.refreshers + 1] = function() kick.drop:SetEnabled(ns.db.autoKick and true or false) end
	local pauses = {}
	for _, d in ipairs({ 0, 60, 120, 300, 600, 1800, 3600 }) do
		pauses[#pauses + 1] = { d, d == 0 and L["no pause"] or L["%d min"]:format(d / 60) }
	end
	pick(sec, L["A customer who is in another city"], L["For everything you sell. 'Do not invite' lists people who say they are elsewhere (LF enchanter in IF, port from IF); Invite looks up where the others are, and someone who joins from another city is asked to come first. 'Only after my click' invites nobody by itself unless they are known to be here: your click on Invite looks them up, because the game allows that only on a click."],
		{ { "check", L["Do not invite"] }, { "click", L["Only after my click"] }, { "any", L["Invite anyway"] } },
		function() return ns.Where.Mode() end, function(v) ns.db.otherCity = v ~= "check" and v or nil ns.Signal("DESK_CHANGED") end, false, 150)
	pick(sec, L["After a declined invitation, leave them alone for"], L["Example: 2 min. Someone who declines your invitation and asks again in public chat within that time is only listed on the Desk: no invite, no whisper. A whisper to you is always answered, and you can still invite them yourself."],
		pauses, function() return tonumber(ns.db.declineQuiet) or 120 end, function(v) ns.db.declineQuiet = v end, false, 110)
	pick(sec, L["Do not whisper the same player again for"], L["Example: 2 min. Someone you whispered who never joined, and asks again within that time, is only listed on the Desk. Customers who joined your group are not held back."],
		pauses, function() return tonumber(ns.db.whisperQuiet) or 120 end, function(v) ns.db.whisperQuiet = v end, false, 110)
	pick(sec, L["After they leave my group, leave them alone for"], L["Example: 5 min. Someone who was in your group, left, and asks for the same thing again within that time is only listed on the Desk: no invite, no whisper. Asking for something else or whispering you makes them a customer again."],
		pauses, function() return ns.Desk.LeftQuiet() end, function(v) ns.db.leftQuiet = v ns.Signal("DESK_CHANGED") end, false, 110)
	tick(sec, L["Collect the price from everyone before a shared portal"], L["When two or more customers wait for the same portal, the one-key button trades each of them first and offers the portal when all have paid."],
		function() return ns.db.collectFirst == true end, function(on) ns.db.collectFirst = on end, true)
	tick(sec, L["Not the group leader: ask the leader to invite my customers"], L["Example: you are in Anna's group and Bob asks for a portal: the game asks Anna whether to invite Bob. Bob is not whispered before he joins. Once per customer, only while your shop is open. Off: only when you click Invite."],
		function() return ns.db.suggest ~= false end, function(on) if on then ns.db.suggest = nil else ns.db.suggest = false end end, true)
	tick(sec, L["Turn my party into a raid when it is full"], L["Example: a sixth customer asks while five are in the group: the party becomes a raid and they are invited."],
		function() return ns.db.autoRaid end, function(on) ns.db.autoRaid = on end, true)
	finish(sec, function()
		local db = ns.db
		db.auto, db.autoKick, db.kickDelay, db.collectFirst, db.autoRaid, db.msgOff.invite = 2, true, 45, false, false, nil
		db.declineQuiet, db.whisperQuiet, db.leftQuiet, db.otherCity, db.suggest, db.sign = nil, nil, nil, nil, nil, nil
	end)
end

local function rules()
	local db = ns.db
	if ns.queue and ns.queue.setRules then ns.queue:setRules(db.rules) end
end
local function buildQueue(sec)
	tick(sec, L["Quick jobs first"], L["Example: a portal is served before a six-enchant order that arrived earlier."],
		function() return ns.db.rules.quickFirst end, function(on) ns.db.rules.quickFirst = on or nil rules() end)
	tick(sec, L["Charge again when a customer misses what I cast for them"], L["Example: Otto stands there until your portal closes. Off: the second portal is on you. On: the price of the portal is added to what he owes."],
		function() return ns.db.missCharge == true end, function(on) ns.db.missCharge = on or nil end)
	local waits = { { 0, L["no limit"] } }
	for _, m in ipairs({ 2, 3, 5, 10, 15 }) do waits[#waits + 1] = { m * 60, L["%d min"]:format(m) } end
	pick(sec, L["Nobody waits longer than"], L["Example: with 5 min, a customer who has been ready for five minutes goes next, even behind quicker jobs."],
		waits, function() return tonumber(ns.db.rules.maxWait) or 0 end, function(v) ns.db.rules.maxWait = v > 0 and v or nil rules() end, false, 110)
	tick(sec, L["Customers I tagged 'regular' go first"], L["Example: Anna has the tag 'regular' on her card: she is served before strangers who asked earlier."],
		function() return ns.db.rules.priorityTags and ns.db.rules.priorityTags.regular end, function(on)
			ns.db.rules.priorityTags = ns.db.rules.priorityTags or {}
			ns.db.rules.priorityTags.regular = on or nil
			rules()
		end, true)
	note(sec, L["You can always drag a customer up or down on the Desk; that order wins."])
	finish(sec, function()
		ns.db.rules.quickFirst, ns.db.rules.maxWait, ns.db.rules.priorityTags = nil, nil, { regular = true }
		rules()
	end)
end

local function buildLook(sec)
	local Lk = ns.Look
	if not Lk then note(sec, L["This part of the addon is not loaded."]) finish(sec) return end
	tick(sec, L["Small one-key bar (one line)"], L["Example: a slim line 'Open trade with Anna' in place of the big button with four lines."],
		function() return ns.db.ui.barSize == "small" end, function(on)
			ns.db.ui.barSize = on and "small" or "full"
			if ns.Bar then ns.Bar.Apply() end
		end)
	tick(sec, L["Shrink the bar while there is nothing to do"], L["Example: with nobody to serve, the bar becomes a small pill that says 'listening' or '2 waiting'."],
		function() return ns.db.ui.barIdleMini ~= false end, function(on)
			ns.db.ui.barIdleMini = on
			if ns.Bar then ns.Bar.Apply() end
		end)
	tick(sec, L["Keep the bar on screen when the shop is closed"], L["Example: off, closing the shop also takes the bar away until you open again."],
		function() return ns.db.ui.barWhenClosed == true end, function(on)
			ns.db.ui.barWhenClosed = on or nil
			if ns.Bar then ns.Bar.Apply() end
		end)
	pick(sec, L["Customer conversations"], L["Example: 'Separate windows' gives each customer a small window of their own, all in one place on the screen; 'One window' keeps them as tabs in a single larger window."],
		{ { "separate", L["Separate windows"] }, { "tabs", L["One window with tabs"] } }, function() return ns.db.ui.chatWindows == "tabs" and "tabs" or "separate" end,
		function(v)
			ns.db.ui.chatWindows = v
			if ns.ChatWindows and ns.ChatWindows.Reset then ns.ChatWindows.Reset() end
		end)
	local function rearrange() if ns.ChatWindows and ns.ChatWindows.ApplyLook then ns.ChatWindows.ApplyLook() end end
	pick(sec, L["A conversation window starts"], L["With separate windows. Small: their name, the next step, 'Open trade' and the order, so five customers fit under each other. Large: with the conversation, the quick replies and all the buttons. The button in the corner of a window switches that one."],
		{ { "small", L["Small"] }, { "large", L["Large"] } },
		function() return ns.db.ui.chatLarge and "large" or "small" end,
		function(v) ns.db.ui.chatLarge = v == "large" or nil rearrange() end)
	pick(sec, L["Conversations open at once"], L["With separate windows. 'One customer at a time': whoever is next has the window, everyone else is one line beneath it, and a click on a line opens that one instead. 'As many as fit': windows under each other, the rest as lines. This is about the windows only: it does not change who is invited."],
		{ { "one", L["One customer at a time"] }, { "fit", L["As many as fit"] }, { "all", L["All, side by side"] } },
		function() local m = ns.db.ui.chatOpen return (m == "one" or m == "all") and m or "fit" end,
		function(v) ns.db.ui.chatOpen = v rearrange() end)
	pick(sec, L["Order of the conversations"], L["People in your group always come first (green), the others after them (purple). Within each: the same service together, or by whose turn it is, with their number."],
		{ { "service", L["Same service together"] }, { "turn", L["Served next first"] } },
		function() return ns.db.ui.chatOrder == "turn" and "turn" or "service" end,
		function(v) ns.db.ui.chatOrder = v == "turn" and v or nil rearrange() end)
	pick(sec, L["What I type to a customer in my group"], L["Where the typing line and the quick replies of a conversation start. The small list before the typing line changes it for one customer."],
		{ { "p", L["Goes to party chat"] }, { "w", L["Is whispered"] } },
		function() return ns.db.ui.chatVia == "w" and "w" or "p" end,
		function(v) ns.db.ui.chatVia = v == "w" and v or nil rearrange() end)
	for _, m in ipairs(ns.ActiveModules()) do
		if type(m.openOptions) == "function" then
			action(sec, m.optionsText or L["More options of this module"], L["Open"], m.optionsTip or L["Opens this module's own options window."], m.openOptions)
		end
	end
	tick(sec, L["Show the shop open/closed button"], L["Example: a small coin on screen, green OPEN or red CLOSED; one click opens or closes the shop. Drag it where you like."],
		function() return ns.db.ui.shopButtonOff ~= true end, function(on)
			ns.db.ui.shopButtonOff = (not on) or nil
			if ns.ShopButton then ns.ShopButton.Apply() end
		end)
	local chatSizes = {}
	for _, v in ipairs({ 0.8, 0.9, 1, 1.1, 1.25, 1.4, 1.6, 1.8, 2 }) do chatSizes[#chatSizes + 1] = { v, math.floor(v * 100 + 0.5) .. "%" } end
	pick(sec, L["Chat window size"], L["Example: 140% makes each customer's window, its buttons and its text larger."],
		chatSizes, function() return tonumber(ns.db.ui.chatScale) or 1 end,
		function(v)
			ns.db.ui.chatScale = v
			if ns.ChatWindows and ns.ChatWindows.ApplyLook then ns.ChatWindows.ApplyLook() end
		end)
	pick(sec, L["Chat text size"], L["Example: Large makes what the customer wrote easier to read without making the window bigger."],
		{ { "small", L["Small"] }, { "medium", L["Medium"] }, { "large", L["Large"] } }, function() return ns.db.ui.chatFont or "medium" end,
		function(v)
			ns.db.ui.chatFont = v
			if ns.ChatWindows and ns.ChatWindows.ApplyLook then ns.ChatWindows.ApplyLook() end
		end)
	tick(sec, L["Open customer chats during combat"], L["Example: off, a customer who whispers while you fight gets their window when the fight is over. On: it opens at once."],
		function() return ns.db.ui.chatCombat == true end, function(on) ns.db.ui.chatCombat = on or nil end)
	tick(sec, L["Keep a customer's chat tab after they leave the group"], L["Example: off, Anna's conversation tab closes when she takes her portal and leaves. It can be opened again from her card."],
		function() return ns.db.ui.chatKeep == true end, function(on) ns.db.ui.chatKeep = on or nil end)
	local accents, scales, alphas = {}, {}, {}
	for _, a in ipairs(Lk.ACCENTS) do accents[#accents + 1] = { a[1], ("|cff%02x%02x%02x%s|r"):format(a[3] * 255, a[4] * 255, a[5] * 255, L[a[2]]) } end
	for _, s in ipairs(Lk.SCALES) do scales[#scales + 1] = { s, ("%d%%"):format(s * 100 + 0.5) } end
	for _, a in ipairs(Lk.ALPHAS) do alphas[#alphas + 1] = { a, ("%d%%"):format(a * 100 + 0.5) } end
	pick(sec, L["Accent colour"], L["Example: 'Frost blue' draws the section titles and rules in blue instead of gold."],
		accents, function() return Lk.Get().accent end, function(v) Lk.Set("accent", v) end)
	pick(sec, L["Window size"], L["Example: 120% makes every BFF window a fifth larger; 80% suits a small screen."],
		scales, function() return Lk.Get().scale end, function(v) Lk.Set("scale", v) end, false, 110)
	pick(sec, L["Window opacity"], L["Example: 70% lets you see the world through the window."],
		alphas, function() return Lk.Get().alpha end, function(v) Lk.Set("alpha", v) end, false, 110)
	tick(sec, L["Lock the window where it is"], L["Example: dragging the title no longer moves the window, and the corner grip no longer resizes it."],
		function() return Lk.Get().lock end, function(on) Lk.Set("lock", on) end)
	action(sec, L["Put the window back in the middle at its usual size"], L["Reset the place"], L["Example: the window went off screen after you changed resolution. Also /bff reset."],
		function() UI.ResetPlace() end, true)
	finish(sec, function() Lk.Reset() end)
end

local function buildData(sec)
	note(sec, nil, false, function()
		local c = ns.Data.Counts()
		return "|cffffffff" .. L["Stored: %d customers (%d never bought), %d payments, %d days of totals, %d conversations."]:format(c.cards, c.strangers, c.payments, c.days, ns.Chats.Count()) .. "|r"
	end, 34)
	local function danger(text, tipText, run, more)
		local r = row(sec, ROW_H, L["Delete: %s"]:format(text), tipText, more)
		local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
		b:SetSize(150, 22)
		b:SetPoint("RIGHT", 0, 0)
		twice(b, L["Delete"], run)
		local fs = label(r, L["Delete: %s"]:format(text), 4)
		fs:SetPoint("RIGHT", b, "LEFT", -8, 0)
		tip(b, text, tipText)
	end
	danger(L["Contacts who never bought"], L["People who were invited or whispered you but never bought, paid or got a note. These are also removed on their own after two weeks."],
		function() ns.Print(L["%d contacts deleted."]:format(ns.Data.DeleteStrangers())) end)
	danger(L["All customers"], L["Every customer card, note, tag and block. Payments stay in Earnings."], function() ns.Data.DeleteCustomers() end)
	danger(L["Conversations"], L["Every saved conversation with a customer. Cards and payments stay."], function() ns.Chats.Forget() end)
	tick(sec, L["Keep conversations between sessions"], L["Example: tomorrow you open Anna's chat and still see what she ordered today. At most 40 conversations of 60 lines are kept. Off: they are forgotten when you log out."],
		function() return ns.db.keepChats ~= false end, function(on) ns.Chats.Keep(on and true or false) end)
	danger(L["Payment history"], L["Every recorded payment and the per-day totals. Customer cards stay, with their totals set to zero."], function() ns.Data.DeleteLedger() end)
	danger(L["Everything"], L["Settings, prices, messages, customers and payments: back to a fresh install. The interface reloads."], function() ns.Data.DeleteEverything() end, true)
	tick(sec, L["Keep the last 100 log lines when I log out"], L["Example: after a reload you can still see who was whispered before it. Off: the log starts empty each session."],
		function() return ns.db.logKeep end, function(on)
			if ns.LogBook then ns.LogBook.SetKeep(on) else ns.db.logKeep = on or nil end
		end, true)

	-- Share a setup
	local Sh = ns.Share
	local r = row(sec, 76, L["Share my setup with another player (export, import)"], L["Example: click Export, copy the text with Ctrl+C and send it to a friend; they paste it here and click Import. Prices, messages and switches come across; customers and earnings never do."])
	local head = label(r, L["Share my setup with another player (export, import)"], 4)
	head:ClearAllPoints()
	head:SetPoint("TOPLEFT", 4, -4)
	local box = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
	box:SetPoint("TOPLEFT", 8, -22)
	box:SetPoint("RIGHT", r, "RIGHT", -4, 0)
	box:SetHeight(20)
	box:SetAutoFocus(false)
	if box.SetMaxLetters then box:SetMaxLetters(0) end
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local msg = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	msg:SetPoint("BOTTOMLEFT", 220, 6)
	msg:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	msg:SetJustifyH("LEFT")
	msg:SetWordWrap(false)
	local WHY = { empty = "Paste a setup text in the box first.", prefix = "This is not a BFF setup text.",
		version = "This setup was made by a newer version of BFF. Update your addon to import it.", damaged = "The text is incomplete or was changed on the way.",
		size = "The text is too long to be a setup." }
	local export = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	export:SetSize(100, 22)
	export:SetPoint("BOTTOMLEFT", 4, 2)
	export:SetText(L["Export"])
	export:SetScript("OnClick", function()
		if not Sh then return end
		box:SetText(Sh.Export())
		box:SetFocus()
		box:HighlightText()
		msg:SetText(L["Copy it with Ctrl+C."])
	end)
	local import = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	import:SetSize(100, 22)
	import:SetPoint("LEFT", export, "RIGHT", 6, 0)
	twice(import, L["Import"], function()
		if not Sh then return end
		local ok, what, madeBy = Sh.Import(box:GetText())
		if not ok and what == "version" then
			-- say what to do about it, and which version when the text tells
			msg:SetText("|cffff4c4c" .. (madeBy and L["This setup was made with BFF %s. Update your addon to %s or higher to import it."]:format(madeBy, madeBy)
				or L["This setup was made by a newer version of BFF. Update your addon to import it."]) .. "|r")
			return
		end
		if ok then msg:SetText("|cff40ff40" .. L["Taken: %d prices, %d messages, %d presets, and the switches."]:format(what.prices, what.messages, what.presets or 0) .. "|r")
		else msg:SetText("|cffff4c4c" .. L[WHY[what] or WHY.damaged] .. "|r") end
	end)
	page.shareBox, page.shareMsg, page.importButton, page.exportButton = box, msg, import, export
	finish(sec, function()
		if ns.LogBook then ns.LogBook.SetKeep(false) else ns.db.logKeep = nil end
	end)
end

local function buildStations(sec)
	local St = ns.Stations
	if not St then note(sec, L["This part of the addon is not loaded."]) finish(sec) return end
	note(sec, L["A preset is a saved copy of your setup, so you can switch between ways of selling in one click. Nothing runs by itself. It keeps: which services are on, how much the addon does alone, where your advert goes and whether the bar shows."], false, nil, 34)
	local share = action(sec, L["Share my whole setup with a friend"], L["Share my setup"],
		L["Makes one text holding your whole setup: prices, messages, adverts, every switch and preset, and what each module has set (the mage's own prices, enchanting fees and stars, profession prices). Copy it with Ctrl+C and send it to a friend; they paste it under Settings > Data and click Import. Customers, earnings and conversations are never part of it."],
		function()
			UI.SettingsSection("data")
			if page.exportButton and page.exportButton:GetScript("OnClick") then page.exportButton:GetScript("OnClick")(page.exportButton) end
		end)
	page.shareSetup = share.button
	local listRow = row(sec, 24, L["My presets"], L["Example: 'Portal stand' turns portals on and water off in one click; 'Raid supply' turns everything on."])
	local lines = {}
	local LINE_H = 50 -- the name with Use and Delete, and under it the switches of what the preset holds
	local autoChoices = {}
	for _, au in ipairs(AUTO) do autoChoices[#autoChoices + 1] = { au[1], L[au[2]] } end
	for i = 1, St.MAX do
		local line = CreateFrame("Frame", nil, listRow)
		line:SetHeight(LINE_H)
		line:SetPoint("TOPLEFT", 0, -(i - 1) * LINE_H)
		line:SetPoint("RIGHT", listRow, "RIGHT", 0, 0)
		local function button(text, width, x, tipText, run)
			local b = CreateFrame("Button", nil, line, "UIPanelButtonTemplate")
			b:SetSize(width, 20)
			b:SetPoint("TOPRIGHT", x, -2)
			b:SetText(text)
			b:SetScript("OnClick", function() run(line.station) UI.Refresh() end)
			tip(b, text, tipText)
			return b
		end
		line.delete = button(L["Delete"], 70, 0, L["Removes this preset. Your current setup does not change."], function(name) St.Delete(name) end)
		line.use = button(L["Use"], 60, -74, L["Switches your services, automation, advert channel and bar to what this preset holds."], function(name) St.Apply(name) end)
		-- the name is a field: click it, type, Enter
		local nameBox = CreateFrame("EditBox", nil, line, "InputBoxTemplate")
		nameBox:SetSize(200, 20)
		nameBox:SetPoint("TOPLEFT", 10, -2)
		nameBox:SetAutoFocus(false)
		if nameBox.SetMaxLetters then nameBox:SetMaxLetters(30) end
		local function rename(self)
			local ok, why = St.Rename(line.station, self:GetText())
			if not ok and why == "taken" then ns.Print(L["Another preset already has that name."]) end
			self:ClearFocus()
			UI.Refresh()
		end
		nameBox:SetScript("OnEnterPressed", rename)
		nameBox:SetScript("OnEditFocusLost", function(self) if self:GetText() ~= (line.station or "") then rename(self) end end)
		nameBox:SetScript("OnEscapePressed", function(self) self:SetText(line.station or "") self:ClearFocus() end)
		tip(nameBox, L["Name"], L["Click, type a name of your own and press Enter."])
		line.nameBox = nameBox
		line.inUse = line:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		line.inUse:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
		line.inUse:SetText("|TInterface\\Buttons\\UI-CheckBox-Check:14|t |cff8fdca4" .. L["in use"] .. "|r")
		-- one switch per service, as on the Desk: lit = on in this preset, a click turns it on or off
		line.icons = {}
		function line.icon(n)
			local b = line.icons[n]
			if b then return b end
			b = CreateFrame("Button", nil, line)
			b:SetSize(22, 22)
			b:SetPoint("TOPLEFT", 6 + (n - 1) * 26, -25)
			b.tex = b:CreateTexture(nil, "ARTWORK")
			b.tex:SetAllPoints()
			b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			b.off = b:CreateTexture(nil, "OVERLAY")
			b.off:SetAllPoints()
			b.off:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
			b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
			b:SetScript("OnClick", function(self)
				local st = St.Get(line.station)
				local on = st and st.sell and st.sell[self.service]
				St.SetSell(line.station, self.service, not on)
				UI.Refresh()
			end)
			b:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:AddLine(self.title or "")
				GameTooltip:AddLine(self.on and L["On in this preset. Click to turn it off."] or L["Off in this preset. Click to turn it on."], 1, 1, 1, true)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", function() GameTooltip:Hide() end)
			line.icons[n] = b
			return b
		end
		line.auto = UI.Dropdown(line, 200, nil, autoChoices, function()
			local st = St.Get(line.station)
			return st and tonumber(st.auto) or 2
		end, function(v) St.SetAuto(line.station, v) UI.Refresh() end)
		line.auto:SetPoint("TOPRIGHT", 0, -25)
		tip(line.auto, L["How much BFF may do on its own"], L["What this preset sets when you use it."])
		lines[i] = line
	end
	local empty = label(listRow, L["No preset yet. Set your services the way you like, type a name below and click Save."], 4, "GameFontDisable")
	sec.refreshers[#sec.refreshers + 1] = function()
		local list = St.List()
		for i, line in ipairs(lines) do
			local s = list[i]
			line:SetShown(s ~= nil)
			if s then
				line.station = s.name
				if not line.nameBox:HasFocus() then line.nameBox:SetText(s.name) end
				line.inUse:SetShown(St.Current() == s.name)
				local n = 0
				for _, m in ipairs(ns.ActiveModules()) do
					for _, sv in ipairs(m.services or {}) do
						n = n + 1
						local b = line.icon(n)
						b.service, b.title, b.on = sv.id, ns.Tr(tostring(sv.title or sv.id)), (s.sell and s.sell[sv.id]) and true or false
						b.tex:SetTexture(sv.icon)
						if b.tex.SetDesaturated then b.tex:SetDesaturated(not b.on) end
						b.tex:SetAlpha(b.on and 1 or 0.35)
						b.off:SetShown(not b.on)
						b:Show()
					end
				end
				for k = n + 1, #line.icons do line.icons[k]:Hide() end
				line.auto.Update()
			end
		end
		empty:SetShown(#list == 0)
		if page.stationNow then page.stationNow:SetText(L["Right now: %s"]:format(St.Summary())) end
		local h = math.max(24, #list * LINE_H)
		if h ~= listRow.h then listRow.h = h layout(sec) end
	end
	local r = row(sec, ROW_H + 24, L["Save what is set right now as a new preset"], L["Example: turn on everything for a raid evening, type 'Raid supply', click Save. Twelve presets at most."])
	local box = CreateFrame("EditBox", nil, r, "InputBoxTemplate")
	box:SetSize(180, 20)
	box:SetPoint("TOPLEFT", 8, -22)
	box:SetAutoFocus(false)
	if box.SetMaxLetters then box:SetMaxLetters(30) end
	-- what would be saved: the present setup, in the same words as the presets above
	page.stationNow = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.stationNow:SetPoint("TOPLEFT", 4, -3)
	page.stationNow:SetPoint("RIGHT", r, "RIGHT", -4, 0)
	page.stationNow:SetJustifyH("LEFT")
	page.stationNow:SetWordWrap(false)
	local save = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
	save:SetSize(200, 22)
	save:SetPoint("LEFT", box, "RIGHT", 8, 0)
	save:SetText(L["Save as a new preset"])
	local function commit()
		local s, why = St.Save(box:GetText())
		if s then box:SetText("")
		elseif why == "full" then ns.Print(L["Twelve presets at most: delete one first."]) end
		box:ClearFocus()
		UI.Refresh()
	end
	save:SetScript("OnClick", commit)
	box:SetScript("OnEnterPressed", commit)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	tip(save, L["Save what is set right now as a new preset"], L["Example: turn on everything for a raid evening, type 'Raid supply', click Save. Twelve presets at most."] .. " " .. L["Without a name it is called after what is on, such as 'Portals + Enchants'."])
	page.stationBox, page.stationSave = box, save
	finish(sec, function() St.Seed() end)
end

local function buildLanguage(sec)
	pick(sec, L["Language of the addon's windows"], L["Example: play on a French client and read BFF in English. Applies after /reload."],
		{ { "auto", L["Follow the game"] }, { "enUS", "English" }, { "frFR", "Français" } },
		function() return ns.db.lang or "auto" end, function(v) ns.db.lang = v ~= "auto" and v or nil end)
	local r = action(sec, L["A change of language needs the interface to reload"], L["Reload now"], L["Example: choose Français, click Reload now; the windows come back in French."],
		function() if ReloadUI then ReloadUI() end end)
	r.visible = function()
		local want = ns.db.lang or ns.gameLocale
		return (want == "frFR") ~= (ns.locale == "frFR") -- the windows are not yet in the chosen language
	end
	pick(sec, L["Customers are answered in"], L["Example: 'their language' answers in French when they write French and in English otherwise; 'always French' suits a French realm."],
		{ { "auto", L["their language"] }, { "en", L["always English"] }, { "fr", L["always French"] } },
		function() return ns.db.replyLang or "auto" end, function(v) ns.db.replyLang = v ~= "auto" and v or nil end)
	note(sec, L["Your own message texts for each language are in the Texts window (/bff texts)."])
	finish(sec, function() ns.db.lang, ns.db.replyLang = nil, nil end)
end

local BUILDERS = { general = buildGeneral, sell = buildSell, listen = buildListen, advert = buildAdvert, auto = buildAuto,
	queue = buildQueue, look = buildLook, data = buildData, stations = buildStations, language = buildLanguage }

-- ---------------------------------------------------------------------------------------------
-- Search: the options whose sentence (or tooltip) contains every word typed.
function UI.SettingsFind(query)
	local words, out = {}, {}
	for w in tostring(query or ""):lower():gmatch("%S+") do words[#words + 1] = w end
	if #words == 0 then return out end
	local inTips = {}
	for _, o in ipairs(page.options) do
		local hit, inText, text = true, true, o.text:lower()
		for _, w in ipairs(words) do
			if not o.hay:find(w, 1, true) then hit = false break end
			if not text:find(w, 1, true) then inText = false end
		end
		if hit and inText then out[#out + 1] = o elseif hit then inTips[#inTips + 1] = o end
	end
	for _, o in ipairs(inTips) do out[#out + 1] = o end -- a match in the sentence itself comes before one in its example
	return out
end

local function show(id)
	if not page.sections[id] then return false end
	page.current, page.results = id, nil
	UI.Refresh()
	return true
end
-- Opens the section an option lives in, unfolds "More options" when needed, and lights the option for a moment.
function UI.SettingsJump(option)
	if not option then return end
	local sec = page.sections[option.section]
	if option.more then sec.open = true end
	show(option.section)
	local glow = option.row.glow
	glow:Show()
	page.lit = option
	if C_Timer and C_Timer.After then C_Timer.After(3, function() glow:Hide() end) end
end
function UI.SettingsSection(id)
	if not page.frame then return false end
	for _, s in ipairs(SECTIONS) do -- an id, or the start of a section's name ("/bff settings look")
		if s[1] == id or L[s[2]]:lower():sub(1, #tostring(id)) == tostring(id):lower() then return show(s[1]) end
	end
	return false
end

local function buildResults(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.lines = {}
	for i = 1, 12 do
		local b = CreateFrame("Button", nil, f)
		b:SetHeight(22)
		b:SetPoint("TOPLEFT", 0, -24 - (i - 1) * 22)
		b:SetPoint("RIGHT", f, "RIGHT", 0, 0)
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 0.82, 0, 0.2)
		b.text = label(b, "", 4)
		b.text:SetPoint("RIGHT", b, "RIGHT", -2, 0)
		b:SetScript("OnClick", function(self)
			page.search:SetText("")
			page.search:ClearFocus()
			UI.SettingsJump(self.option)
		end)
		f.lines[i] = b
	end
	f.head = label(f, "", 4, "GameFontNormal")
	f.head:ClearAllPoints()
	f.head:SetPoint("TOPLEFT", 4, -2)
	f.empty = UI.Empty(f, L["No option matches. Try one word, such as 'sound', 'price' or 'language'."], -50)
	return f
end
local function drawResults()
	local f, list = page.resultFrame, page.results
	f.head:SetText(L["%d options found"]:format(#list))
	f.empty:SetShown(#list == 0)
	for i, b in ipairs(f.lines) do
		local o = list[i]
		b:SetShown(o ~= nil)
		if o then
			b.option = o
			b.text:SetText("|cffffd100" .. page.sections[o.section].title .. "|r  >  " .. o.text)
		end
	end
end
function UI.SettingsSearch(text)
	text = tostring(text or "")
	page.results = text:match("%S") and UI.SettingsFind(text) or nil
	UI.Refresh()
	return page.results
end

-- ---------------------------------------------------------------------------------------------
local def
local function build(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	page.frame = f

	local search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	search:SetSize(LIST_W - 10, 20)
	search:SetPoint("TOPLEFT", 8, -2)
	search:SetAutoFocus(false)
	page.search = search
	local hint = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("LEFT", 2, 0)
	hint:SetText(L["Search an option"])
	search:SetScript("OnTextChanged", function(self)
		local text = self:GetText() or ""
		hint:SetShown(text == "")
		UI.SettingsSearch(text)
	end)
	search:SetScript("OnEnterPressed", function(self)
		local first = page.results and page.results[1]
		self:SetText("")
		self:ClearFocus()
		if first then UI.SettingsJump(first) end
	end)
	search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	tip(search, L["Search an option"], L["Example: type 'sound' or 'raid' and press Enter to go to the first option found."])

	local right = CreateFrame("Frame", nil, f)
	right:SetPoint("TOPLEFT", LIST_W + 14, 0)
	right:SetPoint("BOTTOMRIGHT", -4, 0)
	page.title = right:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	page.title:SetPoint("TOPLEFT", 2, -2)
	local rule = right:CreateTexture(nil, "ARTWORK")
	rule:SetHeight(1)
	rule:SetPoint("TOPLEFT", 0, -24)
	rule:SetPoint("TOPRIGHT", 0, -24)
	rule:SetColorTexture(1, 0.82, 0, 0.35)
	if ns.Look then ns.Look.Tint(page.title) ns.Look.Tint(rule, 0.35) end

	local tallest = 0
	for i, s in ipairs(SECTIONS) do
		local id = s[1]
		local sec = { id = id, title = L[s[2]], rows = {}, refreshers = {}, open = false }
		sec.frame = CreateFrame("Frame", nil, right)
		sec.frame:SetPoint("TOPLEFT", 0, -32)
		sec.frame:SetPoint("BOTTOMRIGHT", 0, 0)
		page.sections[id], page.order[i] = sec, id
		local ok, err = pcall(BUILDERS[id], sec)
		if not ok then
			if ns.Log then ns.Log("error", "settings " .. id .. ": " .. tostring(err)) end
			if geterrorhandler then geterrorhandler()(err) end
		end
		sec.open = true
		layout(sec)
		tallest = math.max(tallest, sec.height or 0)
		sec.open = false
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(LIST_W, 22)
		b:SetPoint("TOPLEFT", 0, -28 - (i - 1) * 24)
		b:SetText(sec.title)
		b:SetScript("OnClick", function()
			search:SetText("")
			search:ClearFocus()
			show(id)
		end)
		sec.button = b
	end
	page.resultFrame = buildResults(right)
	page.resultFrame:SetPoint("TOPLEFT", 0, -32)
	page.resultFrame:SetPoint("BOTTOMRIGHT", 0, 0)
	-- the tab is as tall as its tallest section with everything unfolded; below that the window scrolls it
	def.minH = math.max(300, tallest + 44, 28 + #SECTIONS * 24 + 8)
	return f
end

local function refresh()
	if not page.frame then return end
	local searching = page.results ~= nil
	for _, id in ipairs(page.order) do
		local sec = page.sections[id]
		local on = id == page.current and not searching
		sec.frame:SetShown(on)
		sec.button:SetEnabled(not on)
		if on then
			for _, fn in ipairs(sec.refreshers) do fn() end
			layout(sec)
		end
	end
	page.resultFrame:SetShown(searching)
	if searching then
		page.title:SetText(L["Search"])
		drawResults()
	else
		page.title:SetText(page.sections[page.current].title)
	end
end

def = { minH = 420, id = "settings", order = 90, title = L["Settings"], build = build, refresh = refresh,
	status = function() return L["Changes apply at once."] end }
UI.AddPage(def)

-- A small gear for another tab: opens Settings on the section that belongs to it ("settings live with their desk").
--   local gear = BFF.UI.Gear(parent, "queue")   gear:SetPoint("TOPRIGHT", -4, -4)
function UI.Gear(parent, sectionId, tipText)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(18, 18)
	b:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
	b:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton", "ADD")
	b:SetScript("OnClick", function()
		UI.ShowPage("settings")
		UI.SettingsSection(sectionId)
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		local title = L["Settings"]
		for _, s in ipairs(SECTIONS) do
			if s[1] == sectionId then title = title .. ": " .. L[s[2]] end
		end
		GameTooltip:SetText(title)
		GameTooltip:AddLine(tipText or L["Opens the options that belong to this tab."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.section = sectionId
	return b
end

ns.AddStrings("frFR", {
	["Low"] = "Bas", ["High"] = "Haut", ["Normal"] = "Normal", ["Prices by place"] = "Prix selon le lieu",
	["Right now: in a major city"] = "En ce moment : dans une capitale", ["Right now: outside a major city"] = "En ce moment : hors d'une capitale",
	["My prices in a major city"] = "Mes prix dans une capitale", ["My prices outside a major city"] = "Mes prix hors d'une capitale",
	["Example: 'Low (-20%)' in Stormwind, where other sellers stand: 20s becomes 16s. A price already told to a customer does not change."] = "Exemple : « Bas (-20%) » à Hurlevent, où d'autres vendeurs attendent : 20pa devient 16pa. Un prix déjà annoncé à un client ne change pas.",
	["Example: 'High (+25%)' at a dungeon door, where you are the only one: 20s becomes 25s. Tips-only and free services stay as they are."] = "Exemple : « Haut (+25%) » à l'entrée d'un donjon, où vous êtes seul : 20pa devient 25pa. Les services gratuits ou au pourboire restent tels quels.",
	["'Low' changes my prices by"] = "« Bas » change mes prix de", ["'High' changes my prices by"] = "« Haut » change mes prix de",
	["Example: -20% makes 20s into 16s. Amounts above one silver are rounded to whole silver."] = "Exemple : -20% fait passer 20pa à 16pa. Au-dessus d'une pièce d'argent, les montants sont arrondis à l'argent entier.",
	["Example: +25% makes 20s into 25s."] = "Exemple : +25% fait passer 20pa à 25pa.",
	["Remind me to open the shop after 5 minutes in a major city"] = "Me rappeler d'ouvrir la boutique après 5 minutes dans une capitale",
	["Close the shop when I leave a major city"] = "Fermer la boutique quand je quitte une capitale",
	["Example: you hearth to Ironforge with the shop closed: five minutes later one line in chat reminds you, without a sound. The shop never opens by itself."] = "Exemple : vous revenez à Forgefer avec la boutique fermée : cinq minutes plus tard, une ligne dans le chat vous le rappelle, sans son. La boutique ne s'ouvre jamais seule.",
	["Example: you take a portal out to go questing and stop being offered customers. Opening it by hand afterwards is respected."] = "Exemple : vous prenez un portail pour aller faire des quêtes et on ne vous propose plus de clients. Si vous la rouvrez ensuite à la main, c'est respecté.",
	["General"] = "Général", ["What I sell"] = "Ce que je vends", ["Listening"] = "Écoute", ["Advert"] = "Annonce",
	["Automation"] = "Automatisation", ["Queue"] = "File d'attente", ["Look"] = "Apparence", ["Data"] = "Données",
	["Presets"] = "Préréglages", ["Language"] = "Langue", ["Search"] = "Recherche",
	["Gold"] = "Or", ["Frost blue"] = "Bleu givre", ["Green"] = "Vert", ["Arcane purple"] = "Violet des arcanes", ["Red"] = "Rouge", ["White"] = "Blanc",
	["More options"] = "Plus d'options", ["Back to defaults"] = "Valeurs par défaut", ["Click again to confirm"] = "Cliquez encore pour confirmer",
	["Only the options of this section go back to how a new install has them."] = "Seules les options de cette section reviennent à leur état d'origine.",
	["Example: 'From chats' opens a conversation window for each customer on its own; 'From the Desk' opens nothing until you click Chat on a row."] = "Exemple : « Depuis les discussions » ouvre seule une fenêtre de conversation par client ; « Depuis le Comptoir » n'ouvre rien tant que vous ne cliquez pas sur Discussion.",
	["No sound"] = "Aucun son",
	["Example: pick 'Coins' and you hear it at once; that is the sound when someone in Trade asks for a portal from then on. 'No sound' is silence."] = "Exemple : choisissez « Pièces » et vous l'entendez aussitôt ; c'est désormais le son quand quelqu'un demande un portail dans Commerce. « Aucun son » : le silence.",
	["Raid warning"] = "Avertissement de raid",
	["Ready check"] = "Appel de préparation",
	["Whisper"] = "Chuchotement",
	["Map ping"] = "Signal sur la carte",
	["Group invitation"] = "Invitation de groupe",
	["Auction house opens"] = "Ouverture de l'hôtel des ventes",
	["Auction house closes"] = "Fermeture de l'hôtel des ventes",
	["Coins"] = "Pièces",
	["Money changes hands"] = "Échange d'argent",
	["Quest complete"] = "Quête terminée",
	["Level up"] = "Niveau supérieur",
	["Battleground is ready"] = "Champ de bataille prêt",
	["Alarm clock"] = "Réveil",
	["Alarm clock, longer"] = "Réveil, plus long",
	["Friend comes online"] = "Ami qui se connecte",
	["Role check"] = "Appel des rôles",
	["Dungeon reward"] = "Récompense de donjon",
	["Repair"] = "Réparation",
	["Menu opens"] = "Ouverture du menu",
	["Bag opens"] = "Ouverture du sac",
	["Example: a small card 'Anna wants a portal to Stormwind' with Invite and Dismiss, even when the window is closed."] = "Exemple : une petite carte « Anna veut un portail pour Hurlevent » avec Inviter et Écarter, même fenêtre fermée.",
	["Example: left click opens the window, right click opens these settings."] = "Exemple : le clic gauche ouvre la fenêtre, le clic droit ouvre ces réglages.",
	["Hide the window while I am in combat"] = "Cacher la fenêtre pendant que je suis en combat",
	["Example: a guard attacks you, the window goes away; it comes back when the fight is over."] = "Exemple : un garde vous attaque, la fenêtre disparaît ; elle revient à la fin du combat.",
	["See what the addon did (invites, whispers, trades)"] = "Voir ce que l'addon a fait (invitations, chuchotements, échanges)",
	["Open the log"] = "Ouvrir le journal",
	["Example: 'To Anna: portal to Stormwind, 20s' with the time it was sent. Also /bff log."] = "Exemple : « À Anna : portail pour Hurlevent, 20s » avec l'heure d'envoi. Aussi /bff log.",
	["Answer the first-run questions again"] = "Répondre à nouveau aux premières questions",
	["Open the setup"] = "Ouvrir la configuration",
	["Example: what you sell, your prices, how much the addon does alone. Also /bff setup."] = "Exemple : ce que vous vendez, vos prix, ce que l'addon fait seul. Aussi /bff setup.",
	["Read what changed in this version"] = "Lire ce qui a changé dans cette version",
	["What's new"] = "Nouveautés",
	["Example: the short list shown once after an update."] = "Exemple : la courte liste affichée une fois après une mise à jour.",
	["I sell: %s"] = "Je vends : %s",
	["Example: untick Water to stop answering water requests; set Portals to 'Fixed price' and 1g."] = "Exemple : décochez Eau pour ne plus répondre aux demandes d'eau ; mettez Portails sur « Prix fixe » et 1g.",
	["Off: requests for it are still listed, but nobody is answered or invited for it."] = "Décoché : les demandes restent listées, mais personne ne reçoit de réponse ni d'invitation pour ce service.",
	["These belong to this character. Customers, blocked players and earnings are shared by all your characters."] = "Ces réglages appartiennent à ce personnage. Les clients, les joueurs bloqués et les gains sont communs à tous vos personnages.",
	["Enable BFF_Mage or BFF_Enchanting in the AddOns list, or log in with a character that can sell something."] = "Activez BFF_Mage ou BFF_Enchanting dans la liste des addons, ou connectez un personnage qui a quelque chose à vendre.",
	["Copy what another character sells and its prices"] = "Copier ce que vend un autre personnage et ses prix",
	["Example: your second mage starts with the prices of the first. Stock targets and the automation level come too."] = "Exemple : votre second mage démarre avec les prix du premier. Les objectifs de stock et le niveau d'automatisation suivent aussi.",
	["no other character yet"] = "aucun autre personnage pour l'instant", ["Copy"] = "Copier", ["Copy from"] = "Copier depuis",
	["Setup copied from %s."] = "Configuration copiée depuis %s.", ["choose a character"] = "choisir un personnage",
	["I listen to the Trade channel"] = "J'écoute le canal Commerce",
	["Example: 'LF port to SW' said in Trade is read."] = "Exemple : « cherche portail pour Hurlevent » dit dans Commerce est lu.",
	["I listen to the General channel"] = "J'écoute le canal Général",
	["Example: 'any mage for water?' said in General is read."] = "Exemple : « un mage pour de l'eau ? » dit dans Général est lu.",
	["I listen to whispers"] = "J'écoute les chuchotements",
	["Example: someone whispers 'port IF pls': they are answered and invited."] = "Exemple : quelqu'un chuchote « portail Forgefer svp » : il reçoit une réponse et une invitation.",
	["I listen to my group"] = "J'écoute mon groupe",
	["Example: a customer in your party says 'and 2 stacks of water': it is added to their order."] = "Exemple : un client du groupe dit « et 2 piles d'eau » : c'est ajouté à sa commande.",
	["I listen to Say and Yell"] = "J'écoute Dire et Crier",
	["Example: someone next to you says 'mage? portal please'."] = "Exemple : quelqu'un près de vous dit « mage ? un portail svp ».",
	["I listen to the other channels"] = "J'écoute les autres canaux",
	["Example: LookingForGroup or a custom channel you joined."] = "Exemple : RechercheDeGroupe ou un canal personnalisé que vous avez rejoint.",
	["My advert goes to"] = "Mon annonce part dans",
	["Example: Trade in a city; Say when you stand at a meeting stone. It is only ever sent by your own click."] = "Exemple : Commerce en ville ; Dire près d'une pierre de rencontre. Elle n'est envoyée que par votre propre clic.",
	["The words of your adverts are written on the Adverts tab and in the Texts window (/bff texts)."] = "Le texte de vos annonces s'écrit dans les onglets Annonces et Messages.",
	["Served customers stay in my group for"] = "Les clients servis restent dans mon groupe pendant",
	["Example: a sixth customer asks while five are in the group: the party becomes a raid and they are invited."] = "Exemple : un sixième client demande alors que le groupe est complet : le groupe devient un raid et il est invité.",
	["Quick jobs first"] = "Les demandes rapides d'abord",
	["Example: a portal is served before a six-enchant order that arrived earlier."] = "Exemple : un portail est servi avant une commande de six enchantements arrivée plus tôt.",
	["no limit"] = "sans limite", ["Nobody waits longer than"] = "Personne n'attend plus de",
	["Example: with 5 min, a customer who has been ready for five minutes goes next, even behind quicker jobs."] = "Exemple : avec 5 min, un client prêt depuis cinq minutes passe en premier, même derrière des demandes plus rapides.",
	["Customers I tagged 'regular' go first"] = "Les clients marqués « habitué » passent d'abord",
	["Example: Anna has the tag 'regular' on her card: she is served before strangers who asked earlier."] = "Exemple : Anna porte l'étiquette « habitué » : elle est servie avant des inconnus arrivés plus tôt.",
	["You can always drag a customer up or down on the Desk; that order wins."] = "Vous pouvez toujours monter ou descendre un client sur le Comptoir ; cet ordre l'emporte.",
	["This part of the addon is not loaded."] = "Cette partie de l'addon n'est pas chargée.",
	["Accent colour"] = "Couleur d'accent",
	["Example: 'Frost blue' draws the section titles and rules in blue instead of gold."] = "Exemple : « Bleu givre » dessine les titres de section et les filets en bleu au lieu de l'or.",
	["Window size"] = "Taille de la fenêtre",
	["Example: 120% makes every BFF window a fifth larger; 80% suits a small screen."] = "Exemple : 120% agrandit chaque fenêtre BFF d'un cinquième ; 80% convient à un petit écran.",
	["Window opacity"] = "Opacité de la fenêtre",
	["Example: 70% lets you see the world through the window."] = "Exemple : 70% laisse voir le monde à travers la fenêtre.",
	["Lock the window where it is"] = "Verrouiller la fenêtre à sa place",
	["Example: dragging the title no longer moves the window, and the corner grip no longer resizes it."] = "Exemple : tirer le titre ne déplace plus la fenêtre, et la poignée du coin ne la redimensionne plus.",
	["Put the window back in the middle at its usual size"] = "Remettre la fenêtre au milieu, à sa taille habituelle",
	["Reset the place"] = "Replacer",
	["Use BFF on this character"] = "Utiliser BFF sur ce personnage",
	["Example: untick it on an alt that sells nothing: BFF then does nothing there, no chat reading, no buttons. Unticking reloads the interface. To turn it back on, type /bff on that character."] = "Exemple : décochez-le sur un personnage secondaire qui ne vend rien : BFF n'y fait alors plus rien, ni lecture du chat, ni boutons. Décocher recharge l'interface. Pour le réactiver, tapez /bff sur ce personnage.",
	["Example: the window went off screen after you changed resolution. Also /bff reset."] = "Exemple : la fenêtre est sortie de l'écran après un changement de résolution. Aussi /bff reset.",
	["Delete: %s"] = "Supprimer : %s", ["Delete"] = "Supprimer",
	["Keep the last 100 log lines when I log out"] = "Garder les 100 dernières lignes du journal à la déconnexion",
	["Example: after a reload you can still see who was whispered before it. Off: the log starts empty each session."] = "Exemple : après un rechargement, vous voyez encore à qui l'addon a chuchoté. Décoché : le journal repart vide à chaque session.",
	["Share my setup with another player (export, import)"] = "Partager ma configuration avec un autre joueur (export, import)",
	["Example: click Export, copy the text with Ctrl+C and send it to a friend; they paste it here and click Import. Prices, messages and switches come across; customers and earnings never do."] = "Exemple : cliquez Exporter, copiez le texte avec Ctrl+C et envoyez-le à un ami ; il le colle ici et clique Importer. Les prix, messages et interrupteurs passent ; les clients et les gains, jamais.",
	["Paste a setup text in the box first."] = "Collez d'abord un texte de configuration dans la case.",
	["This is not a BFF setup text."] = "Ce n'est pas un texte de configuration BFF.",
	["This setup was made by a newer version of BFF. Update your addon to import it."] = "Cette configuration vient d'une version plus récente de BFF. Mettez votre addon à jour pour l'importer.",
	["This setup was made with BFF %s. Update your addon to %s or higher to import it."] = "Cette configuration a été faite avec BFF %s. Mettez votre addon à jour en %s ou plus pour l'importer.",
	["The text is incomplete or was changed on the way."] = "Le texte est incomplet ou a été modifié en route.",
	["The text is too long to be a setup."] = "Le texte est trop long pour être une configuration.",
	["Export"] = "Exporter", ["Import"] = "Importer", ["Copy it with Ctrl+C."] = "Copiez-le avec Ctrl+C.",
	["Taken: %d prices, %d messages, %d presets, and the switches."] = "Repris : %d prix, %d messages, %d préréglages, et les interrupteurs.",
	["Share my whole setup with a friend"] = "Partager toute ma configuration avec un ami", ["Share my setup"] = "Partager ma configuration",
	["Makes one text holding your whole setup: prices, messages, adverts, every switch and preset, and what each module has set (the mage's own prices, enchanting fees and stars, profession prices). Copy it with Ctrl+C and send it to a friend; they paste it under Settings > Data and click Import. Customers, earnings and conversations are never part of it."] = "Crée un texte contenant toute votre configuration : prix, messages, annonces, tous les interrupteurs et préréglages, et les réglages de chaque module (les prix propres du mage, les frais et étoiles d'enchantement, les prix des métiers). Copiez-le avec Ctrl+C et envoyez-le à un ami ; il le colle dans Réglages > Données et clique sur Importer. Les clients, les recettes et les conversations n'en font jamais partie.",
	["A preset is a saved copy of your setup, so you can switch between ways of selling in one click. Nothing runs by itself. It keeps: which services are on, how much the addon does alone, where your advert goes and whether the bar shows."] = "Un préréglage est une copie enregistrée de votre configuration, pour passer d'une façon de vendre à l'autre en un clic. Rien ne tourne tout seul. Il garde : les services activés, ce que l'addon fait seul, où va votre annonce et si la barre est affichée.",
	["My presets"] = "Mes préréglages",
	["Example: 'Portal stand' turns portals on and water off in one click; 'Raid supply' turns everything on."] = "Exemple : « Stand de portails » active les portails et coupe l'eau en un clic ; « Ravitaillement de raid » active tout.",
	["Removes this preset. Your current setup does not change."] = "Supprime ce préréglage. Votre configuration actuelle ne change pas.",
	["Update"] = "Mettre à jour", ["Replaces what this preset holds with what is set right now."] = "Remplace le contenu de ce préréglage par les réglages du moment.",
	["Use"] = "Utiliser",
	["Switches your services, automation, advert channel and bar to what this preset holds."] = "Passe vos services, l'automatisation, le canal d'annonce et la barre à ce que contient ce préréglage.",
	["No preset yet. Set your services the way you like, type a name below and click Save."] = "Aucun préréglage. Réglez vos services à votre goût, tapez un nom ci-dessous et cliquez sur Enregistrer.",
	["%d services on"] = "%d services actifs",
	["Save what is set right now as a new preset"] = "Enregistrer les réglages du moment comme nouveau préréglage",
	["Example: turn on everything for a raid evening, type 'Raid supply', click Save. Twelve presets at most."] = "Exemple : activez tout pour une soirée de raid, tapez « Ravitaillement de raid », cliquez sur Enregistrer. Douze préréglages au plus.",
	["Save as a new preset"] = "Enregistrer comme nouveau préréglage",
	["Twelve presets at most: delete one first."] = "Douze préréglages au plus : supprimez-en un d'abord.",
	["Type a name for the preset first."] = "Tapez d'abord un nom pour le préréglage.",
	["Language of the addon's windows"] = "Langue des fenêtres de l'addon",
	["Example: play on a French client and read BFF in English. Applies after /reload."] = "Exemple : jouer sur un client français et lire BFF en anglais. S'applique après /reload.",
	["Follow the game"] = "Suivre le jeu",
	["A change of language needs the interface to reload"] = "Un changement de langue demande de recharger l'interface",
	["Reload now"] = "Recharger maintenant",
	["Example: choose Français, click Reload now; the windows come back in French."] = "Exemple : choisissez English, cliquez Recharger maintenant ; les fenêtres reviennent en anglais.",
	["Customers are answered in"] = "Les clients reçoivent les réponses en",
	["Example: 'their language' answers in French when they write French and in English otherwise; 'always French' suits a French realm."] = "Exemple : « leur langue » répond en français à qui écrit en français et en anglais sinon ; « toujours en français » convient à un royaume français.",
	["their language"] = "leur langue", ["always English"] = "toujours en anglais", ["always French"] = "toujours en français",
	["Your own message texts for each language are in the Texts window (/bff texts)."] = "Vos propres textes de messages pour chaque langue sont dans la fenêtre Textes (/bff texts).",
	["No option matches. Try one word, such as 'sound', 'price' or 'language'."] = "Aucune option ne correspond. Essayez un seul mot, comme « son », « prix » ou « langue ».",
	["%d options found"] = "%d options trouvées", ["Search an option"] = "Chercher une option",
	["Example: type 'sound' or 'raid' and press Enter to go to the first option found."] = "Exemple : tapez « son » ou « raid » et appuyez sur Entrée pour aller à la première option trouvée.",
	["Opens the options that belong to this tab."] = "Ouvre les options qui concernent cet onglet.",
})
