-- Enchanter's BFF, the buttons that cast: the fast-enchant bar beside the trade window, the "enchant my own gear"
-- button, and the BFF entries in the right-click menu of a player.
-- Secure buttons: made and changed out of combat only, parented to UIParent and placed by screen coordinates (a
-- secure frame anchored to the trade window or sitting in the BFF window would lock those in combat).
-- Casting: the click runs "/cast <enchant name>", which the Forever client takes only while the Enchanting book is
-- open. When that started nothing (book closed), the same click asks the game for the enchant by its ID with
-- C_TradeSkillUI.CraftEnchant, which needs no open book; CraftRecipe is the last resort on a client without it.
-- The user then clicks the item (the bottom slot of the trade window).
local ADDON, E = ...
local BFF = BFF
local L = BFF.L
local call, db, recipeOf = E.call, E.db, E.recipeOf

BFF.AddStrings("frFR", {
	["Enchant for %s"] = "Enchantement pour %s", ["Enchants for this item"] = "Enchantements pour cet objet",
	["They ordered this."] = "C'est ce qu'ils ont commandé.", ["You hold the materials."] = "Vous avez les compos.",
	["You lack materials."] = "Il vous manque des compos.",
	["Click, then click the item in the bottom slot of the trade window."] = "Cliquez, puis cliquez l'objet dans l'emplacement du bas de la fenêtre d'échange.",
	["Enchant my gear"] = "Enchanter mon équipement",
	["Click, then click the item on your character or in your bags."] = "Cliquez, puis cliquez l'objet sur votre personnage ou dans vos sacs.",
	["Not in combat."] = "Pas en combat.",
	["Enchant: %s"] = "Enchanter : %s", ["then click their item"] = "puis cliquez leur objet",
	["then click their item once it is in the bottom slot"] = "puis cliquez leur objet dès qu'il est dans l'emplacement du bas",
	["Enchanted: now accept the trade with %s"] = "Enchanté : acceptez maintenant l'échange avec %s",
	["Their %s fits nothing they ordered (%s): pick an enchant on the bar beside the trade."] = "Leur objet (%s) ne correspond à rien de leur commande (%s) : choisissez un enchantement sur la barre à côté de l'échange.",
	["BFF: start order"] = "BFF : nouvelle commande", ["BFF: invite"] = "BFF : inviter", ["BFF: send my book"] = "BFF : envoyer mon livre",
	["BFF: ignore"] = "BFF : ignorer", ["BFF: open chat"] = "BFF : ouvrir la discussion", ["BFF will not read %s any more."] = "BFF ne lira plus %s.",
})

local function inCombat() return InCombatLockdown and InCombatLockdown() or false end

-- ---------------------------------------------------------------------------------------------
-- What goes on the bar.

local EQUIP = { INVTYPE_WRIST = "bracer", INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest", INVTYPE_CLOAK = "cloak",
	INVTYPE_FEET = "boots", INVTYPE_HAND = "gloves", INVTYPE_SHIELD = "shield", INVTYPE_2HWEAPON = "2h",
	INVTYPE_WEAPON = "weapon", INVTYPE_WEAPONMAINHAND = "weapon", INVTYPE_WEAPONOFFHAND = "weapon",
	INVTYPE_HOLDABLE = "offhand", INVTYPE_NECK = "neck" }
-- The enchant slot of an item link, or nil (nothing there, or nothing we enchant), and the game's equip location
-- (nil while the game has not said what the item is; "" or "INVTYPE_TRINKET" for an item no enchant fits).
function E.SlotOfItem(link)
	if type(link) ~= "string" then return nil end
	-- the first of the game's answers that names a place; "" (not worn) only when none does
	local said
	local function try(loc)
		if type(loc) ~= "string" then return nil end
		said = said or loc
		return loc ~= "" and loc or nil
	end
	local loc = try(select(4, call(C_Item and C_Item.GetItemInfoInstant, link)))
		or try(select(4, call(GetItemInfoInstant, link))) or try(select(9, call(GetItemInfo, link)))
	loc = loc or said
	if not loc then return nil, nil end
	return EQUIP[loc], loc
end
-- The item in the "will not be traded" slot of the other side, and of ours when theirs is empty: its enchant slot,
-- its link, its equip location.
function E.TradeSlot()
	local slot = TRADE_ENCHANT_SLOT or 7
	local link = call(GetTradeTargetItemLink, slot)
	if type(link) ~= "string" then link = call(GetTradePlayerItemLink, slot) end
	local enchantSlot, loc = E.SlotOfItem(link)
	return enchantSlot, type(link) == "string" and link or nil, loc
end
local function fits(recipe, slot)
	return recipe.slot == slot or (slot == "2h" and recipe.slot == "weapon")
end
-- The enchants for the bar, in order: what this customer ordered; then, for the item in the slot (slot = its enchant
-- slot, nil when there is none), what the bags hold the materials for; then the rest for that slot.
--   { { recipe = , why = "ordered" | "can" | "slot" } }, at most `max`
function E.BarList(t, slot, max)
	local out, seen = {}, {}
	local function add(recipe, why)
		if recipe and not seen[recipe.key] and #out < (max or 8) then
			seen[recipe.key] = true
			out[#out + 1] = { recipe = recipe, why = why }
		end
	end
	local ordered = {}
	for _, l in ipairs(t and t.lines or {}) do
		if l.service == E.SERVICE and not l.done and l.item then ordered[#ordered + 1] = recipeOf(l.item) or false end
	end
	-- what they ordered for the very item in the slot comes before their other orders
	for _, r in ipairs(ordered) do if r and slot and fits(r, slot) then add(r, "ordered") end end
	for _, r in ipairs(ordered) do if r then add(r, "ordered") end end
	if slot then
		local rest = {}
		for _, r in ipairs(E.known()) do
			if fits(r, slot) and not db().off[r.key] then
				if (E.canMake(r) or 0) > 0 then add(r, "can") else rest[#rest + 1] = r end
			end
		end
		for _, r in ipairs(rest) do add(r, "slot") end
	end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- A secure button that casts one enchant.
local function castName(recipe)
	return (recipe.id and E.spellName(recipe.id)) or recipe.name
end
-- After the click that ran "/cast <enchant>" (the key or mouse button released): without the materials the customer
-- is told what is missing; when the macro started nothing (the Enchanting book is closed), the enchant is asked for
-- by its ID, which works with the book closed.
function E.AfterCastClick(r)
	if not (r and r.id) then return end
	if E.missing and #E.missing(r) > 0 then
		local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
		if E.SayMissing then E.SayMissing(r, tr and tr.ticket or nil) end
		return
	end
	local free = pcall(function() if call(SpellIsTargeting) or call(UnitCastingInfo, "player") then error("busy") end end)
	if not free then return end -- casting, targeting, or the game hides it: do not start a second craft
	local C = C_TradeSkillUI
	if C and type(C.CraftEnchant) == "function" then
		if pcall(C.CraftEnchant, r.id, 1) then return end
	end
	call(C and C.CraftRecipe, r.id)
end
-- Casting one line of an order from a conversation window or the one-key bar, while the trade is open: the same
-- click as a button of the fast-enchant bar. The user then clicks the item in the bottom slot of the trade window.
-- early: their item is not in the slot yet (the click can come first: the game waits for the item to be clicked).
function E.CastAction(t, line, early)
	local recipe = line and line.item and recipeOf(line.item)
	if not recipe then return nil end
	local what = E.say(line.item, BFF.Lang())
	local after = early and L["then click their item once it is in the bottom slot"] or L["then click their item"]
	return { kind = "cast", macro = "/cast " .. castName(recipe), recipe = recipe, icon = E.spellIcon(recipe.id),
		service = E.SERVICE, item = line.item, ticket = t, line = line,
		text = L["Enchant: %s"]:format(what:sub(1, 1):upper() .. what:sub(2)) .. "  |cff999999" .. after .. "|r",
		afterClick = function() E.AfterCastClick(recipe) end }
end
-- The enchants of this order not done yet, that we know: { line, ... }.
local function openEnchants(t)
	local out = {}
	for _, l in ipairs(t and t.lines or {}) do
		if l.service == E.SERVICE and l.module == E.MODULE and not l.done and l.item and recipeOf(l.item) then out[#out + 1] = l end
	end
	return out
end
-- The next thing inside an open trade with this customer:
--   * their item is in the bottom slot: cast what they ordered for that item (a weapon enchant for a weapon);
--     an item that fits nothing they ordered is said, not guessed (the bar beside the trade lists its enchants);
--   * no item yet, and the materials are in our bags (theirs came in an earlier trade, or ours): the enchant is
--     already the next click, so the second trade does not sit on "trade open";
--   * cast: accept the trade. The bottom slot holds one item, so one enchant per trade (a second click would only
--     spend the materials again); the next enchant of the order comes with the next trade.
-- Nil when there is nothing of ours to do yet (their materials are still to come in this trade).
function E.TradeCast(t)
	local open = openEnchants(t)
	if #open == 0 then return nil end
	if E.CastsThisTrade and next(E.CastsThisTrade()) then
		return { kind = "idle", icon = "Interface\\Icons\\INV_Misc_Coin_02", service = E.SERVICE,
			text = L["Enchanted: now accept the trade with %s"]:format(t.short or "") }
	end
	local slot, link, loc = E.TradeSlot()
	if link then
		if not loc then return E.CastAction(t, open[1]) end -- the game has not said what the item is yet
		if loc == "" then return nil end -- not something worn (a lockbox to open): another module's business
		for _, l in ipairs(open) do
			if fits(recipeOf(l.item), slot) then return E.CastAction(t, l) end
		end
		local lang = BFF.Lang()
		local names = {}
		for _, l in ipairs(open) do names[#names + 1] = E.say(l.item, lang) end
		return { kind = "idle", icon = "Interface\\Icons\\INV_Misc_QuestionMark", service = E.SERVICE,
			text = L["Their %s fits nothing they ordered (%s): pick an enchant on the bar beside the trade."]
				:format(E.SLOT_NAME[lang == "fr" and "fr" or "en"][slot or "other"] or tostring(slot), table.concat(names, ", ")) }
	end
	for _, l in ipairs(open) do
		local r = recipeOf(l.item)
		if #(r.reagents or {}) > 0 and #E.missing(r) == 0 then return E.CastAction(t, l, true) end
	end
	return nil
end
local function secureButton(name, parent, w, h)
	local ok, b = pcall(CreateFrame, "Button", name, parent, "SecureActionButtonTemplate")
	if not ok or not b then return nil end
	b:SetSize(w, h)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(h - 2, h - 2)
	b.icon:SetPoint("LEFT", 1, 0)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	b.text:SetPoint("LEFT", h + 4, 0)
	b.text:SetPoint("RIGHT", -4, 0)
	b.text:SetJustifyH("LEFT")
	b.text:SetWordWrap(false)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.75)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
	hl:SetBlendMode("ADD")
	-- the fall-back: the macro started nothing (no cast, no glowing cursor), so ask for the recipe itself
	b:SetScript("PostClick", function(self, _, down)
		if down then return end
		E.AfterCastClick(self.recipe)
	end)
	b:SetScript("OnEnter", function(self)
		local r = self.recipe
		if not r then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(r.name)
		for _, line in ipairs(E.reagentText(r, true)) do GameTooltip:AddLine(line, 0.8, 0.8, 0.8) end
		if self.why == "ordered" then GameTooltip:AddLine(L["They ordered this."], 1, 0.82, 0) end
		GameTooltip:AddLine(self.hint, 0.5, 0.5, 0.5, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end
-- Out of combat only. Returns false when it could not be done now.
local function setCast(b, recipe, why)
	if inCombat() then return false end
	b.recipe, b.why = recipe, why
	b:SetAttribute("type", "macro")
	b:SetAttribute("macrotext", recipe and ("/cast " .. castName(recipe)) or "")
	if recipe then
		local label = E.say(recipe.key, BFF.Lang())
		local can = (E.canMake(recipe) or 0) > 0
		b.icon:SetTexture(E.spellIcon(recipe.id))
		b.icon:SetDesaturated(not can)
		b.text:SetText((why == "ordered" and "|cffffd100" or (can and "|cffffffff" or "|cff909090")) .. label:sub(1, 1):upper() .. label:sub(2) .. "|r")
	end
	return true
end
E.SetCast = setCast

-- ---------------------------------------------------------------------------------------------
-- The fast-enchant bar: a column of buttons at the right edge of the trade window while a trade is open.
local ROWS, BTN_W, BTN_H = 8, 190, 22
local bar, pending

local function buildBar()
	if bar or inCombat() or not CreateFrame then return bar end
	local f = CreateFrame("Frame", "BFFEnchantBar", UIParent)
	f:SetSize(BTN_W, 18 + ROWS * (BTN_H + 1))
	f:SetFrameStrata("HIGH")
	f:Hide()
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.title:SetPoint("TOPLEFT", 2, -2)
	f.buttons = {}
	for i = 1, ROWS do
		local b = secureButton("BFFEnchantBarButton" .. i, f, BTN_W, BTN_H)
		if not b then return nil end
		b:SetPoint("TOPLEFT", 0, -18 - (i - 1) * (BTN_H + 1))
		b.hint = L["Click, then click the item in the bottom slot of the trade window."]
		b:Hide()
		f.buttons[i] = b
	end
	bar = f
	return bar
end

-- Beside the trade window, by coordinates: nothing is anchored to the trade window itself.
local function place()
	local tf = TradeFrame
	local right, top = tf and call(tf.GetRight, tf), tf and call(tf.GetTop, tf)
	local scale = tf and call(tf.GetEffectiveScale, tf)
	local mine = call(bar.GetEffectiveScale, bar)
	bar:ClearAllPoints()
	if type(right) == "number" and type(top) == "number" and type(scale) == "number" and type(mine) == "number" and mine > 0 then
		bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right * scale / mine + 2, top * scale / mine - 14)
	else
		bar:SetPoint("LEFT", UIParent, "CENTER", 200, 60)
	end
end

function E.BarRefresh()
	local open = TradeFrame and TradeFrame.IsShown and TradeFrame:IsShown()
	if inCombat() then pending = true return false end
	pending = nil
	if not open then
		if bar then bar:Hide() end
		return false
	end
	local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
	local t = tr and tr.ticket or nil
	local list = E.BarList(t, (E.TradeSlot()), ROWS)
	if #list == 0 then
		if bar then bar:Hide() end
		return false
	end
	if not buildBar() then return false end
	bar.title:SetText(t and L["Enchant for %s"]:format(tostring(t.short)) or L["Enchants for this item"])
	for i, b in ipairs(bar.buttons) do
		local it = list[i]
		setCast(b, it and it.recipe or nil, it and it.why)
		b:SetShown(it ~= nil)
	end
	place()
	bar:Show()
	return true
end
local queued
function E.BarSoon()
	if queued then return end
	if not (C_Timer and C_Timer.After) then pcall(E.BarRefresh) return end
	queued = true
	C_Timer.After(0.3, function()
		queued = nil
		pcall(E.BarRefresh)
	end)
end
function E.BarHide()
	if not bar then return end
	if inCombat() then pending = true return end
	bar:Hide()
end
-- Combat is over: do what had to wait.
function E.OnCalm()
	if pending then pcall(E.BarRefresh) end
end
BFF.Listen("DESK_CHANGED", function()
	if bar and TradeFrame and TradeFrame.IsShown and TradeFrame:IsShown() then E.BarSoon() end
end)

-- ---------------------------------------------------------------------------------------------
-- Enchant your own gear: one floating button, armed from the shopping list.
local own
function E.ArmSelfCast(recipe)
	if inCombat() then BFF.Print(L["Not in combat."]) return false end
	if not own then
		if not CreateFrame then return false end
		local f = CreateFrame("Frame", "BFFEnchantSelf", UIParent)
		f:SetSize(230, 46)
		f:SetPoint("CENTER", 0, 190)
		f:SetFrameStrata("HIGH")
		f:SetMovable(true)
		f:EnableMouse(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", function(self) if not inCombat() then self:StartMoving() end end)
		f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
		local bg = f:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0, 0, 0, 0.6)
		f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		f.title:SetPoint("TOPLEFT", 4, -3)
		f.title:SetText(L["Enchant my gear"])
		f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
		f.close:SetSize(20, 20)
		f.close:SetPoint("TOPRIGHT", 2, 2)
		f.close:SetScript("OnClick", function() if not inCombat() then f:Hide() end end)
		f.button = secureButton("BFFEnchantSelfButton", f, 222, 24)
		if not f.button then return false end
		f.button:SetPoint("BOTTOMLEFT", 4, 3)
		f.button.hint = L["Click, then click the item on your character or in your bags."]
		own = f
	end
	setCast(own.button, recipe, "own")
	own:Show()
	return true
end

-- ---------------------------------------------------------------------------------------------
-- The right-click menu of a player name or portrait: five BFF entries. Our functions do nothing protected (an invite, a
-- whisper, our own windows), so a tainted menu entry cannot block anything.
local function playerName(ctx)
	if type(ctx) ~= "table" then return nil end
	local name, server = ctx.name, ctx.server
	if ctx.unit then
		if call(UnitIsPlayer, ctx.unit) == false then return nil end
		if not name then name, server = call(UnitName, ctx.unit) end
	end
	if type(name) ~= "string" or name == "" or BFF.IsMe(name) then return nil end
	-- the menu often hands over the first name only: take the full one from the unit, the chat line or what we know
	local function fuller(n)
		if type(n) == "string" and #n > #name and (n:match("^[^ %-]+") or "") == (name:match("^[^ %-]+") or name) then name = n end
	end
	if ctx.unit and GetUnitName then fuller(call(GetUnitName, ctx.unit, true)) end
	fuller(ctx.chatTarget)
	fuller(ctx.fullName)
	if BFF.FullName then name = BFF.FullName(name) end
	if type(server) == "string" and server ~= "" and server ~= call(GetRealmName) and not name:find("-", 1, true) then
		name = name .. "-" .. server
	end
	return name
end
local MENU = {
	{ "BFF: start order", function(name) BFF.Picker.Open(name) end },
	{ "BFF: invite", function(name)
		BFF.Group.InviteClicked(name) -- not the leader: suggested to them
	end },
	{ "BFF: send my book", function(name) E.SendBook(name) end },
	{ "BFF: ignore", function(name)
		local key = BFF.KeyOf(name)
		if not key then return end
		local t = BFF.Desk.FindAny and BFF.Desk.FindAny(key)
		-- the core's own way first (it also closes their request), and its ignore list in any case
		if t and BFF.Desk.Ignore then pcall(BFF.Desk.Ignore, t)
		elseif BFF.Customers and BFF.Customers.Block then pcall(BFF.Customers.Block, key, BFF.FirstName(name), true) end
		if type(BFF.db.ignore) == "table" then BFF.db.ignore[key] = true end
		BFF.Print(L["BFF will not read %s any more."]:format(BFF.FirstName(name) or name))
		BFF.Signal("DESK_CHANGED")
	end },
	-- their conversation window, to write to them or start their order from it
	{ "BFF: open chat", function(name) if BFF.ChatWindows and BFF.ChatWindows.Open then BFF.ChatWindows.Open(name) end end },
}
E.PlayerMenu = MENU
-- Runs one entry for a name, shielded: an error in here must not break the game's menu.
function E.MenuDo(i, name)
	local ok, err = pcall(MENU[i][2], name)
	if not ok and geterrorhandler then geterrorhandler()(err) end
	return ok
end
local hooked
local function hookMenus()
	if hooked then return end
	local M = rawget(_G, "Menu")
	if type(M) == "table" and type(M.ModifyMenu) == "function" then
		-- the menu system of the modern client: our entries are added each time one of these menus opens
		local function add(_, root, ctx)
			if BFF.off then return end -- switched off on this character
			local name = playerName(ctx)
			if not name or type(root) ~= "table" or not root.CreateButton then return end
			if root.CreateDivider then root:CreateDivider() end
			for i, m in ipairs(MENU) do
				root:CreateButton(L[m[1]], function() E.MenuDo(i, name) end)
			end
		end
		for _, tag in ipairs({ "MENU_UNIT_PLAYER", "MENU_UNIT_FRIEND", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER", "MENU_UNIT_TARGET",
			"MENU_UNIT_CHAT_ROSTER", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER", "MENU_UNIT_GUILD" }) do
			pcall(M.ModifyMenu, tag, function(...) pcall(add, ...) end)
		end
		hooked = true
		return
	end
	-- the old drop-down: entries added after the game has filled its own, never by changing its tables
	local addButton, createInfo = rawget(_G, "UIDropDownMenu_AddButton"), rawget(_G, "UIDropDownMenu_CreateInfo")
	if type(hooksecurefunc) ~= "function" or type(rawget(_G, "UnitPopup_ShowMenu")) ~= "function" or not addButton or not createInfo then return end
	hooked = true
	local WHICH = { PLAYER = true, FRIEND = true, PARTY = true, RAID_PLAYER = true, TARGET = true, CHAT_ROSTER = true, GUILD = true }
	pcall(hooksecurefunc, "UnitPopup_ShowMenu", function(menu, which, unit, name)
		pcall(function()
			if BFF.off or (rawget(_G, "UIDROPDOWNMENU_MENU_LEVEL") or 1) ~= 1 or not WHICH[which or ""] then return end
			local who = playerName({ unit = unit, name = name or (type(menu) == "table" and menu.name) or nil,
				server = type(menu) == "table" and menu.server or nil })
			if not who then return end
			for i, m in ipairs(MENU) do
				local info = createInfo()
				info.text, info.notCheckable = L[m[1]], true
				info.func = function() E.MenuDo(i, who) end
				addButton(info)
			end
		end)
	end)
end
E.HookMenus = hookMenus
-- now when the game's menus are already there, else once the player is in the world
pcall(hookMenus)
BFF.Listen("READY", function() pcall(hookMenus) end)
if CreateFrame then
	local f = CreateFrame("Frame")
	pcall(f.RegisterEvent, f, "PLAYER_LOGIN")
	f:SetScript("OnEvent", function() pcall(hookMenus) end)
end
