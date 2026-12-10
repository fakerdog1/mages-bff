-- The mage's own action bar (the one-key bar of the core is another thing): one button per city (left click =
-- the portal, right click = your own teleport), the best water and food rank, the mana gem, Advertise and Find me.
-- Also the hidden buttons behind the key bindings of Bindings.xml.
-- The buttons are secure: their spells cannot change in combat, so every change of that kind waits for the end of
-- the fight. The bar stays visible in combat (you may want to teleport out).
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["Mage's BFF bar"] = "Barre Mage's BFF",
	["Drag to move. Right-click for the options."] = "Glissez pour déplacer. Clic droit pour les options.",
	["Left click: %s"] = "Clic gauche : %s",
	["Right click: %s (yourself only)"] = "Clic droit : %s (vous seul)",
	["no %s in your bags"] = "pas de %s dans vos sacs",
	["not learned yet: visit your trainer"] = "pas encore appris : allez voir votre maître",
	["unlocks at level %d"] = "disponible au niveau %d",
	["there is no portal there in the game"] = "ce portail n'existe pas dans le jeu",
	["not learned"] = "pas appris",
	["Rune of Portals"] = "Rune des portails",
	["Rune of Teleportation"] = "Rune de téléportation",
	["%s: %d"] = "%s : %d",
	["Stacks in your bags: %d"] = "Piles dans vos sacs : %d",
	["Mana gem"] = "Gemme de mana",
	["Advertise"] = "Annoncer",
	["Sends your advert to the channel chosen in the settings."] = "Envoie votre annonce sur le canal choisi dans les réglages.",
	["Sent %d s ago."] = "Envoyée il y a %d s.",
	["Next to learn"] = "À apprendre ensuite",
	["The bar changes when the fight is over."] = "La barre changera à la fin du combat.",
	["Mage's BFF: show or hide the bar"] = "Mage's BFF : afficher ou masquer la barre",
	["Mage's BFF"] = "Mage's BFF",
})

local Bar = {}
M.Bar = Bar
M.BAR_DEFAULTS = { shown = true, scale = 1, rows = 1, vertical = false, locked = false, showUnknown = false }
local function cfg() return M.Saved("bar", M.BAR_DEFAULTS) end
Bar.Cfg = cfg

local SIZE, GAP, PAD, GRIP = 36, 4, 5, 12
local ADVERT_ICON = "Interface\\Icons\\INV_Misc_Horn_01"
local FIND_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local bar, buttons, order, pending = nil, {}, {}, false
local shownSpecs = {}

-- ---------------------------------------------------------------------------------------------
-- Why a spell cannot be cast, in words. nil when it can.
function M.WhyNot(state, unlock, rune)
	if state == "ready" then return nil end
	if state == "reagent" then return L["no %s in your bags"]:format(rune or L["Rune of Portals"]) end
	if state == "trainable" then return L["not learned yet: visit your trainer"] end
	if state == "level" then return L["unlocks at level %d"]:format(tonumber(unlock) or 0) end
	if state == "impossible" then return L["there is no portal there in the game"] end
	return L["not learned"]
end

-- The best mana gem spell we know, and the first one of the list (for the icon before any is known).
local function bestGem()
	local gems = M.GUIDE and M.GUIDE.gems or {}
	for i = #gems, 1, -1 do
		if M.spellKnown(gems[i].spell) then return gems[i] end
	end
	return nil, gems[1]
end

-- What the bar holds right now. Pure reading: no frame is touched.
-- spec = { id, kind, icon, title, left = spellID or nil, right = spellID or nil, grey, count, count2, ... }
function Bar.Specs()
	local p, c, lang, out = M.player(), cfg(), BFF.Lang(), {}
	local runesP, runesT = M.ItemCount(M.RUNE_PORTALS), M.ItemCount(M.RUNE_TELEPORT)
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		local ps, pu = M.portalState(code, p)
		local ts, tu = M.teleportState(code, p)
		local knowP = d.portal and p.known[d.portal] or false
		local knowT = d.teleport and p.known[d.teleport] or false
		local mine = ps ~= "faction" and ts ~= "faction"
		-- Dalaran has no faction in the data: it shows once its teleport is known (or with "show unlearned")
		if mine and (knowP or knowT or c.showUnknown) then
			local main = d.portal and ps or ts
			out[#out + 1] = { id = code, kind = "city", code = code, title = M.destName(code, lang),
				icon = M.SpellIcon(d.portal or d.teleport),
				left = knowP and d.portal or nil, right = knowT and d.teleport or nil,
				portalState = ps, portalUnlock = pu, teleportState = ts, teleportUnlock = tu,
				grey = main ~= "ready", count = d.portal and knowP and runesP or nil, count2 = knowT and runesT or nil }
		end
	end
	for _, s in ipairs({ { "Water", "water", "CONJURE_WATER", "WATER_ITEMS", "WATER_FIRST_LEVEL", "Conjure Water" },
		{ "Food", "food", "CONJURE_FOOD", "FOOD_ITEMS", "FOOD_FIRST_LEVEL", "Conjure Food" } }) do
		local list = M[s[3]]
		local rank = M.conjureRank(list, p)
		if rank or c.showUnknown then
			local st, unlock = M.conjureState(list, M[s[5]], p)
			local stacks = rank and BFF.FindStacks and #BFF.FindStacks(M[s[4]]) or nil
			out[#out + 1] = { id = s[1], kind = s[2], title = L[s[6]] .. (rank and (" (" .. L["rank %d"]:format(rank) .. ")") or ""),
				icon = M.SpellIcon(list[rank or 1]), left = rank and list[rank] or nil, rank = rank,
				state = st, unlock = unlock, grey = not rank, count = stacks }
		end
	end
	local gem, firstGem = bestGem()
	if gem or (c.showUnknown and firstGem) then
		local g = gem or firstGem
		local level = p.level or 1
		out[#out + 1] = { id = "Gem", kind = "gem", title = M.SpellName(g.spell) or L["Conjure %s"]:format(L[g.name]),
			icon = M.SpellIcon(g.spell), left = gem and gem.spell or nil,
			state = gem and "ready" or (level >= g.level and "trainable" or "level"), unlock = g.level, grey = not gem }
	end
	out[#out + 1] = { id = "Advert", kind = "advert", title = L["Advertise"], icon = ADVERT_ICON }
	out[#out + 1] = { id = "Find", kind = "find", title = L["Find me"], icon = FIND_ICON }
	return out
end

-- ---------------------------------------------------------------------------------------------
local function tooltip(self)
	local s = self.spec
	if not s then return end
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(s.title)
	local function action(text, why)
		GameTooltip:AddLine(text, 1, 1, 1, true)
		if why then GameTooltip:AddLine("  " .. why, 1, 0.3, 0.3, true) end
	end
	if s.kind == "city" then
		local d, lang = M.DEST[s.code], BFF.Lang()
		if d.portal then
			action(L["Left click: %s"]:format(L["Portal: %s"]:format(M.destName(s.code, lang))),
				M.WhyNot(s.portalState, s.portalUnlock, L["Rune of Portals"]))
		end
		action(L["Right click: %s (yourself only)"]:format(L["Teleport: %s"]:format(M.destName(s.code, lang))),
			M.WhyNot(s.teleportState, s.teleportUnlock, L["Rune of Teleportation"]))
		GameTooltip:AddLine(L["%s: %d"]:format(L["Rune of Portals"], M.ItemCount(M.RUNE_PORTALS)) .. "   "
			.. L["%s: %d"]:format(L["Rune of Teleportation"], M.ItemCount(M.RUNE_TELEPORT)), 0.6, 0.6, 0.6, true)
	elseif s.kind == "water" or s.kind == "food" or s.kind == "gem" then
		local why = M.WhyNot(s.state, s.unlock)
		if why then GameTooltip:AddLine(why, 1, 0.3, 0.3, true) end
		if s.count then GameTooltip:AddLine(L["Stacks in your bags: %d"]:format(s.count), 0.6, 0.6, 0.6, true) end
	elseif s.kind == "advert" then
		GameTooltip:AddLine(L["Sends your advert to the channel chosen in the settings."], 1, 1, 1, true)
		local since = BFF.Advert and BFF.Advert.SinceLast and BFF.Advert.SinceLast()
		if since then GameTooltip:AddLine(L["Sent %d s ago."]:format(since), 0.6, 0.6, 0.6, true) end
	elseif s.kind == "find" then
		GameTooltip:AddLine(L["Marks you with a raid icon and tells the party where you stand."], 1, 1, 1, true)
	end
	GameTooltip:Show()
end

-- The tooltip of the grip: what the bar is, the runes, and what comes next at the trainer.
local function gripTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L["Mage's BFF bar"])
	GameTooltip:AddLine(L["%s: %d"]:format(L["Rune of Portals"], M.ItemCount(M.RUNE_PORTALS)) .. "   "
		.. L["%s: %d"]:format(L["Rune of Teleportation"], M.ItemCount(M.RUNE_TELEPORT)), 1, 1, 1, true)
	local lines, entries = M.NextUnlocks(nil, 4)
	if #lines > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L["Next to learn"], 1, 0.82, 0)
		for i, line in ipairs(lines) do
			if entries[i].now then GameTooltip:AddLine(line, 0.25, 0.9, 0.35, true) else GameTooltip:AddLine(line, 1, 1, 1, true) end
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L["Drag to move. Right-click for the options."], 0.6, 0.6, 0.6, true)
	if pending then GameTooltip:AddLine(L["The bar changes when the fight is over."], 1, 0.3, 0.3, true) end
	GameTooltip:Show()
end

local function startMove()
	if not bar or cfg().locked or M.InCombat() then return end
	bar.moving = true
	bar:StartMoving()
end
local function stopMove()
	if not bar or not bar.moving then return end
	bar.moving = false
	bar:StopMovingOrSizing()
	local x, top = bar:GetLeft(), bar:GetTop()
	if x and top then
		local c = cfg()
		c.x, c.top = x, top
		if not M.InCombat() then
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
		end
	end
end

local function makeButton(id, secure)
	local b = CreateFrame("Button", "BFFMageBar_" .. id, bar, secure and "SecureActionButtonTemplate" or nil)
	b:SetSize(SIZE, SIZE)
	if secure then b:RegisterForClicks("AnyUp", "AnyDown") else b:RegisterForClicks("LeftButtonUp") end
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetAllPoints()
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.count:SetPoint("BOTTOMRIGHT", -1, 2)
	b.count2 = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b.count2:SetPoint("TOPRIGHT", -1, -2)
	b.count2:SetTextColor(0.45, 0.8, 1)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", startMove)
	b:SetScript("OnDragStop", stopMove)
	b:SetScript("OnEnter", tooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	buttons[id] = b
	order[#order + 1] = id
	return b
end

local function setAttr(b, key, value)
	if b:GetAttribute(key) ~= value then b:SetAttribute(key, value) end
end

-- The hidden buttons the key bindings click: BFFMagePortal_SW, BFFMageTeleport_SW, ... (see Bindings.xml).
-- A spell that is not known simply does nothing.
local function buildBindingButtons()
	M.SecureFind(CreateFrame("Button", "BFFMageFind", UIParent, "SecureActionButtonTemplate")) -- the Find me key
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		for _, kind in ipairs({ "Portal", "Teleport" }) do
			local spell = kind == "Portal" and d.portal or d.teleport
			if spell then
				local b = CreateFrame("Button", "BFFMage" .. kind .. "_" .. code, UIParent, "SecureActionButtonTemplate")
				b:RegisterForClicks("AnyUp", "AnyDown")
				b:SetAttribute("type", "spell")
				b:SetAttribute("spell", spell)
			end
		end
	end
end

local function build()
	bar = CreateFrame("Frame", "BFFMageBar", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	if bar.SetBackdrop then
		bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		bar:SetBackdropColor(0.06, 0.05, 0.04, 0.85)
		bar:SetBackdropBorderColor(0.25, 0.78, 0.92, 0.9)
	end
	local c = cfg()
	if c.x and c.top then bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", c.x, c.top)
	else bar:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 190) end
	bar:SetClampedToScreen(true)
	bar:SetMovable(true)
	bar:EnableMouse(true)
	bar:SetScript("OnHide", stopMove)

	-- the grip: where you hold the bar, and its tooltip
	local grip = CreateFrame("Button", nil, bar)
	bar.grip = grip
	grip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local tex = grip:CreateTexture(nil, "ARTWORK")
	tex:SetPoint("TOPLEFT", 2, -2)
	tex:SetPoint("BOTTOMRIGHT", -2, 2)
	tex:SetColorTexture(0.25, 0.78, 0.92, 0.45)
	grip:RegisterForDrag("LeftButton")
	grip:SetScript("OnDragStart", startMove)
	grip:SetScript("OnDragStop", stopMove)
	grip:SetScript("OnClick", function(_, btn)
		if btn == "RightButton" and M.OpenOptions then M.OpenOptions() end
	end)
	grip:SetScript("OnEnter", gripTooltip)
	grip:SetScript("OnLeave", function() GameTooltip:Hide() end)

	for _, code in ipairs(M.DEST_ORDER) do makeButton(code, true) end
	makeButton("Water", true)
	makeButton("Food", true)
	makeButton("Gem", true)
	makeButton("Advert", false):SetScript("OnClick", function()
		if BFF.Advert and BFF.Advert.Send then BFF.Advert.Send() end
	end)
	M.SecureFind(makeButton("Find", true))
	buildBindingButtons()
end

-- Places the visible buttons. rows = how many lines; vertical turns the lines into columns. Out of combat only.
local function layout(specs)
	local c = cfg()
	local n = #specs
	local rows = math.max(1, math.min(tonumber(c.rows) or 1, n))
	local per = math.ceil(n / rows)
	local step = SIZE + GAP
	local seen = {}
	for i, s in ipairs(specs) do
		local b = buttons[s.id]
		local major, minor = (i - 1) % per, math.floor((i - 1) / per)
		b:ClearAllPoints()
		if c.vertical then b:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD + minor * step, -(GRIP + PAD + major * step))
		else b:SetPoint("TOPLEFT", bar, "TOPLEFT", GRIP + PAD + major * step, -(PAD + minor * step)) end
		b:Show()
		seen[s.id] = true
	end
	for _, id in ipairs(order) do
		if not seen[id] then buttons[id]:Hide() end
	end
	local long, wide = per * step - GAP + PAD * 2 + GRIP, rows * step - GAP + PAD * 2
	bar.grip:ClearAllPoints()
	if c.vertical then
		bar:SetSize(wide, long)
		bar.grip:SetPoint("TOPLEFT", 2, -2)
		bar.grip:SetPoint("TOPRIGHT", -2, -2)
		bar.grip:SetHeight(GRIP)
	else
		bar:SetSize(long, wide)
		bar.grip:SetPoint("TOPLEFT", 2, -2)
		bar.grip:SetPoint("BOTTOMLEFT", 2, 2)
		bar.grip:SetWidth(GRIP)
	end
	bar:SetScale(math.max(0.5, math.min(tonumber(c.scale) or 1, 2)))
	bar:SetShown(c.shown ~= false and not (c.hideClosed and BFF.db and not BFF.db.open))
end

-- Looks (allowed at any time): icons, grey, counts. Then, out of combat, the spells and the layout; in combat
-- that part is remembered and done when the fight ends.
function Bar.Refresh()
	if not bar then return end
	local specs = Bar.Specs()
	for _, s in ipairs(specs) do
		local b = buttons[s.id]
		b.spec = s
		b.icon:SetTexture(s.icon)
		if b.icon.SetDesaturated then b.icon:SetDesaturated(s.grey and true or false) end
		b.icon:SetAlpha(s.grey and 0.55 or 1)
		b.count:SetText(s.count and tostring(s.count) or "")
		if s.count then
			if s.kind == "city" and s.count == 0 then b.count:SetTextColor(1, 0.3, 0.3) else b.count:SetTextColor(1, 1, 1) end
		end
		b.count2:SetText(s.count2 and tostring(s.count2) or "")
	end
	if M.InCombat() then
		pending = true
		return
	end
	pending = false
	for _, s in ipairs(specs) do
		local b = buttons[s.id]
		if s.kind == "city" then
			setAttr(b, "type1", s.left and "spell" or nil)
			setAttr(b, "spell1", s.left)
			setAttr(b, "type2", s.right and "spell" or nil)
			setAttr(b, "spell2", s.right)
		elseif s.kind == "water" or s.kind == "food" or s.kind == "gem" then
			setAttr(b, "type1", s.left and "spell" or nil)
			setAttr(b, "spell1", s.left)
		end
	end
	shownSpecs = specs
	layout(specs)
end

function Bar.Pending() return pending end
function Bar.Button(id) return buttons[id] end
function Bar.Shown() return shownSpecs end

-- A setting changed (from the options or a command).
function Bar.Set(key, value)
	cfg()[key] = value
	Bar.Refresh()
	if pending then BFF.Print(L["The bar changes when the fight is over."]) end
end
function Bar.Toggle() Bar.Set("shown", cfg().shown == false) end
function BFF_Mage_ToggleBar() if not BFF.off then Bar.Toggle() end end

-- Names of the key bindings (Options > Keybindings > Mage's BFF).
BINDING_HEADER_BFFMAGE = L["Mage's BFF"]
_G["BINDING_NAME_CLICK BFFMageFind:LeftButton"] = L["Mage's BFF: say where I am to the party"]
BINDING_NAME_BFFMAGE_BAR = L["Mage's BFF: show or hide the bar"]
for _, code in ipairs(M.DEST_ORDER) do
	local d, name = M.DEST[code], M.destName(code, BFF.Lang())
	if d.portal then _G["BINDING_NAME_CLICK BFFMagePortal_" .. code .. ":LeftButton"] = L["Portal: %s"]:format(name) end
	if d.teleport then _G["BINDING_NAME_CLICK BFFMageTeleport_" .. code .. ":LeftButton"] = L["Teleport: %s"]:format(name) end
end

local function start()
	if bar or not M.isMage() then return end
	if M.InCombat() then return end -- built when the fight ends (PLAYER_REGEN_ENABLED below)
	build()
	Bar.Refresh()
end

BFF.Listen("READY", function()
	start()
	BFF.Listen("DESK_CHANGED", Bar.Refresh)
end)
for _, event in ipairs({ "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD" }) do
	BFF.On(event, function()
		if not BFF.db then return end
		if not bar then start() else Bar.Refresh() end
	end)
end
