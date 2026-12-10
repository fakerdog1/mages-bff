-- Mage extras: the bar, key bindings, next unlocks, trainer reminder, vendor restock, find-me, portal clock and
-- own prices, against a stand-in for the WoW API.  Run:  lua5.1 tests/magebar.lua [frFR]
local locale = arg[1] or "enUS"
local frames, timers, clock = {}, {}, 1000
local sentChat, printed, bought, marks = {}, {}, {}, {}
local party, level, combat, money = {}, 38, false, 100000
local counts = { [17032] = 4, [17031] = 9 }

local function widget()
	local w = { scripts = {}, events = {}, attrs = {} }
	return setmetatable(w, { __index = function(_, k)
		if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
		if k == "RegisterEvent" then return function(self, e) self.events[e] = true end end
		if k == "CreateFontString" or k == "CreateTexture" then return function() return widget() end end
		if k == "IsShown" then return function(self) return self.shown end end
		if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
		if k == "Show" then return function(self) self.shown = true end end
		if k == "Hide" then return function(self) self.shown = false end end
		if k == "SetText" then return function(self, t) self.text = t end end
		if k == "GetText" then return function(self) return self.text or "" end end
		if k == "SetChecked" then return function(self, v) self.checked = v end end
		if k == "GetChecked" then return function(self) return self.checked end end
		if k == "SetAttribute" then return function(self, a, v)
			if combat and self.secure then error("attribute changed in combat: " .. tostring(a), 2) end
			self.attrs[a] = v
		end end
		if k == "GetAttribute" then return function(self, a) return self.attrs[a] end end
		if k == "RegisterForClicks" then return function(self, ...) self.clicks = { ... } end end
		if k == "SetPoint" then return function(self, ...) self.point = { ... } end end
		if k == "SetScale" then return function(self, s) self.scale = s end end
		if k == "SetSize" then return function(self, w2, h) self.w, self.h = w2, h end end
		if k == "GetWidth" then return function() return 800 end end
		if k == "GetHeight" then return function() return 420 end end
		if k == "GetStringWidth" then return function() return 60 end end
		if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
		if k == "GetFrameLevel" then return function() return 1 end end
		if k == "HasFocus" then return function() return false end end
		if k:match("^[A-Z]") then return function() end end
		return nil
	end })
end
function CreateFrame(kind, name, parent, template)
	local f = widget()
	f.kind, f.template, f.secure = kind, template, template == "SecureActionButtonTemplate"
	frames[#frames + 1] = f
	if name then _G[name] = f end
	return f
end
UIParent, UISpecialFrames, SlashCmdList = widget(), {}, {}
Minimap, GameTooltip, TradeFrame = widget(), widget(), widget()
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed + 1] = m print("  chat> " .. m) end }
function GetLocale() return locale end
function GetTime() return clock end
function time() return 1796600000 + clock end
function date(f) return f == "%H:%M" and "12:00" or "2026-12-07" end
function geterrorhandler() return function(e) error(e, 0) end end
C_Timer = { After = function(d, fn) timers[#timers + 1] = { at = clock + d, fn = fn } end, NewTicker = function() end }
local function advance(seconds)
	clock = clock + seconds
	local again = true
	while again do
		again = false
		table.sort(timers, function(a, b) return a.at < b.at end)
		if timers[1] and timers[1].at <= clock then
			table.remove(timers, 1).fn()
			again = true
		end
	end
end
function UnitName(unit)
	if unit == "player" then return "Polymorph" end
	local i = tonumber(unit:match("^party(%d)$"))
	return i and party[i] or nil
end
function UnitExists(unit) return UnitName(unit) ~= nil end
function UnitIsUnit(a, b) return a == b end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel(unit) return unit == "player" and level or 30 end
function UnitFactionGroup() return "Alliance" end
function UnitIsGroupLeader() return true end
function IsInGroup() return #party > 0 end
function IsInRaid() return false end
function GetNumGroupMembers() return #party + 1 end
function GetRealZoneText() return "Ironforge" end
function GetSubZoneText() return "The Commons" end
function GetRealmName() return "Market" end
function Ambiguate(n) return (n:gsub("%-.*", "")) end
-- a level 38 Alliance mage: three teleports, water to rank 3, food to rank 4, the first mana gem
local KNOWN = { [3561] = true, [3562] = true, [3565] = true, [5504] = true, [5505] = true, [5506] = true,
	[587] = true, [597] = true, [990] = true, [6129] = true, [759] = true }
function IsSpellKnown(id) return KNOWN[id] or false end
function IsUsableSpell(id)
	if id == 10059 or id == 11416 then return counts[17032] > 0, false end
	return true, false
end
function GetSpellInfo() return nil end
function InCombatLockdown() return combat end
function IsShiftKeyDown() return false end
function PlaySound() end
function GetBindingKey() return nil end
function SendChatMessage(text, kind, _, target) sentChat[#sentChat + 1] = { text = text, kind = kind, target = target } print(("  %s: %s"):format(kind, text)) end
function InviteUnit() end
function GetMoney() return money end
function GetItemCount(id) return counts[id] or 0 end
function GetItemIcon() return "icon" end
function GetChannelList() return 1, "General", false, 2, "Trade - City", false end
function SetRaidTarget(unit, icon) marks[#marks + 1] = unit .. ":" .. icon end
NUM_BAG_SLOTS = 4
C_Container = { GetContainerNumSlots = function() return 0 end }
-- a reagent vendor: something else, Rune of Teleportation 10s, Rune of Portals 20s
local shop = { { id = 4500, price = 3500 }, { id = 17031, price = 1000 }, { id = 17032, price = 2000 } }
function GetMerchantNumItems() return #shop end
function GetMerchantItemID(i) return shop[i].id end
function GetMerchantItemInfo(i) return "item", "icon", shop[i].price, 1, -1 end
function GetMerchantItemMaxStack() return 10 end
function BuyMerchantItem(i, n)
	local id = shop[i].id
	bought[id] = (bought[id] or 0) + (n or 1)
	counts[id] = (counts[id] or 0) + (n or 1)
	money = money - shop[i].price * (n or 1)
end

local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end
local EXTRA = { "Unlocks.lua", "Prices.lua", "Restock.lua", "FindMe.lua", "PortalClock.lua", "Bar.lua", "Options.lua", "Hooks.lua" }
local function loadToc(dir, addon, ns)
	local seen = {}
	for line in io.lines(dir .. "/" .. addon .. ".toc") do
		local file = line:match("^([%w_\\]+%.lua)%s*$")
		if file then
			seen[file] = true
			assert(loadfile(dir .. "/" .. file:gsub("\\", "/")))(addon, ns)
		end
	end
	return seen
end
local function check(what, got, want)
	if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end
local function has(what, text, part)
	if not tostring(text):find(part, 1, true) then error(("%s: '%s' not in '%s'"):format(what, part, tostring(text)), 2) end
end
local function step(title) print("\n== " .. title) end

loadToc("BFF", "BFF", {})
local M = {}
local seen = loadToc("BFF_Mage", "BFF_Mage", M)
for _, file in ipairs(EXTRA) do -- the extra files, unless the .toc lists them already
	if not seen[file] then assert(loadfile("BFF_Mage/" .. file))("BFF_Mage", M) end
end
BFFCharDB = { on = true } -- the addon is switched on for this character
fire("ADDON_LOADED", "BFF")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
local db, fr = BFF.db, locale == "frFR"
local Bar = M.Bar

step("the bar: a button per known city, conjures, gem, advertise, find me")
local ids = {}
for _, s in ipairs(Bar.Shown()) do ids[#ids + 1] = s.id end
check("buttons", table.concat(ids, " "), "SW IF DN Water Food Gem Advert Find")
local sw = BFFMageBar_SW
check("secure", sw.template, "SecureActionButtonTemplate")
check("clicks", table.concat(sw.clicks, ","), "AnyUp,AnyDown")
check("portal not known yet: left click does nothing", sw.attrs.type1, nil)
check("right click type", sw.attrs.type2, "spell")
check("right click teleport", sw.attrs.spell2, 3561)
check("greyed", sw.spec.grey, true)
check("reason", M.WhyNot(sw.spec.portalState, sw.spec.portalUnlock), fr and "disponible au niveau 40" or "unlocks at level 40")
check("water casts the best rank", BFFMageBar_Water.attrs.spell1, 5506)
check("food casts the best rank", BFFMageBar_Food.attrs.spell1, 6129)
check("gem", BFFMageBar_Gem.attrs.spell1, 759)
check("other faction hidden", BFFMageBar_OG.shown, false)
check("bar shown", BFFMageBar.shown, true)
sw.scripts.OnEnter(sw) -- tooltips run
BFFMageBar.grip.scripts.OnEnter(BFFMageBar.grip)

step("unlock lines for a level 38 mage")
local lines = M.NextUnlocks(nil, 6)
for _, l in ipairs(lines) do print("  " .. l) end
if not fr then
	check("line 1", lines[1], "Conjure Water rank 4 trainable now")
	check("line 2", lines[2], "Conjure Mana Jade trainable now")
	check("line 3", lines[3], "Portal: Stormwind in 2 levels")
	check("line 4", lines[4], "Portal: Ironforge in 2 levels")
	check("line 5", lines[5], "Conjure Water rank 5 in 2 levels")
	check("line 6", lines[6], "Conjure Food rank 5 in 4 levels")
	check("pure: a given player", M.NextUnlocks({ level = 47, faction = "Alliance", known = { [10059] = true, [11416] = true, [3561] = true,
		[3562] = true, [3565] = true, [759] = true, [3552] = true, [10138] = true, [10144] = true } }, 1)[1], "Conjure Mana Citrine in 1 level")
	check("darnassus", M.NextUnlocks({ level = 47, faction = "Alliance", known = { [10059] = true, [11416] = true, [3561] = true,
		[3562] = true, [3565] = true, [759] = true, [3552] = true, [10138] = true, [10144] = true } }, 2)[2], "Portal: Darnassus in 3 levels")
else
	check("ligne 1", lines[1], "Invocation d'eau rang 4 : à apprendre maintenant")
	check("ligne 3", lines[3], "Portail : Hurlevent dans 2 niveaux")
end

step("level 40: the trainer reminder, then the portals learned")
local text = M.TrainerReminder(40)
check("reminder", text, fr and "Niveau 40 : votre maître peut vous apprendre Portail : Hurlevent, Portail : Forgefer, Invocation d'eau rang 5."
	or "Level 40: your trainer can teach Portal: Stormwind, Portal: Ironforge, Conjure Water rank 5.")
check("nothing at 41", M.TrainerReminder(41), nil)
level = 40
local before = #printed
fire("PLAYER_LEVEL_UP", 40)
has("printed on level up", printed[before + 1], fr and "Niveau 40" or "Level 40: your trainer can teach")
KNOWN[10059], KNOWN[11416], KNOWN[10138] = true, true, true
fire("SPELLS_CHANGED")
check("left click portal", sw.attrs.type1, "spell")
check("portal spell", sw.attrs.spell1, 10059)
check("teleport kept", sw.attrs.spell2, 3561)
check("no longer grey", sw.spec.grey, false)
check("rune count on the button", sw.count.text, "4")
check("teleport runes", sw.count2.text, "9")
check("water rank 5 now", BFFMageBar_Water.attrs.spell1, 10138)
check("binding button portal", BFFMagePortal_SW.attrs.spell, 10059)
check("binding button type", BFFMagePortal_SW.attrs.type, "spell")
check("binding button teleport", BFFMageTeleport_DAL.attrs.spell, 1297659)
check("binding name", _G["BINDING_NAME_CLICK BFFMagePortal_SW:LeftButton"], fr and "Portail : Hurlevent" or "Portal: Stormwind")
check("binding header", BINDING_HEADER_BFFMAGE, "Mage's BFF")
do -- every binding of Bindings.xml has its button (or function) and its name
	local n = 0
	for name in io.open("BFF_Mage/Bindings.xml"):read("*a"):gmatch('<Binding name="([^"]+)"') do
		n = n + 1
		if not _G["BINDING_NAME_" .. name] then error("no name for binding " .. name) end
		local button = name:match("^CLICK (%S+):LeftButton$")
		if button and not (_G[button] and _G[button].secure) then error("no secure button for " .. name) end
	end
	check("bindings", n, 15)
end

step("no runes: greyed with the reason; in combat nothing secure changes")
counts[17032] = 0
fire("BAG_UPDATE_DELAYED")
check("grey without runes", sw.spec.grey, true)
has("reason", M.WhyNot(sw.spec.portalState, nil, "Rune of Portals"), "Rune of Portals")
check("still casts (the game says why)", sw.attrs.spell1, 10059)
counts[17032] = 4
combat = true
KNOWN[11419] = true -- Portal: Darnassus learned mid-fight (cannot happen, but the bar must wait all the same)
fire("SPELLS_CHANGED")
Bar.Set("rows", 2)
check("waits", Bar.Pending(), true)
check("not set in combat", BFFMageBar_DN.attrs.spell1, nil)
combat = false
fire("PLAYER_REGEN_ENABLED")
check("set after combat", BFFMageBar_DN.attrs.spell1, 11419)
check("done", Bar.Pending(), false)
check("saved", db.mage.bar.rows, 2)
Bar.Set("vertical", true)
Bar.Set("scale", 1.25)
check("scale", BFFMageBar.scale, 1.25)
Bar.Toggle()
check("hidden", BFFMageBar.shown, false)
Bar.Toggle()

step("restock at the vendor: off by default, then up to the targets, within the gold limit")
fire("MERCHANT_SHOW")
check("off by default", bought[17032], nil)
db.mage.restock.on, db.mage.restock.portals, db.mage.restock.teleports = true, 20, 10
advance(5)
fire("MERCHANT_SHOW")
check("portal runes bought", bought[17032], 16)
check("teleport runes bought", bought[17031], 1)
check("other goods untouched", bought[4500], nil)
has("said", printed[#printed], fr and "Réassort" or "Restock: bought 16 Rune of Portals, 1 Rune of Teleportation")
counts[17032], counts[17031], bought = 0, 0, {}
db.mage.restock.cap = 25000 -- 2g 50s: 12 portal runes at 20s, and the 10s left buys one teleport rune
advance(5)
local purse = money
fire("MERCHANT_SHOW")
check("capped", bought[17032], 12)
check("the rest of the cap", bought[17031], 1)
check("never over the cap", purse - money, 25000)
has("says what the limit left out", printed[#printed], fr and "limite" or "limit of")
local plan, total = M.RestockPlan({ { id = 1, index = 1, have = 3, target = 10, price = 500, stack = 5, avail = -1 } }, 100000)
check("bundles never pass the target", plan[1].qty, 5)
check("cost", total, 500)

step("find me: a marker and one party line, on a click only")
check("alone: nothing said", M.FindMe(), nil)
check("alone: no icon wanted", M.MarkWanted(), nil)
check("addon code never sets the icon itself", marks[1], nil)
party[1] = "Anna"
fire("GROUP_ROSTER_UPDATE")
local carried
GetRaidTargetIndex = function() return carried end
check("in a group without an icon: the secure click sets it", M.MarkWanted(), 1)
-- the secure button: the /tm line goes to the release of the click (the game's default), never to both
local find = BFFMageBar_Find
find.attrs = {}
find.SetAttribute = function(self, k, v) self.attrs[k] = v end
find.scripts.PreClick(find, "LeftButton", true)
check("press: no marker command", find.attrs.macrotext, nil)
find.scripts.PostClick(find, "LeftButton", true)
find.scripts.PreClick(find, "LeftButton", false)
check("release: the marker command", find.attrs.macrotext, "/tm [@player] 1")
carried = 1
find.scripts.PostClick(find, "LeftButton", false)
advance(2)
local line = sentChat[#sentChat].text
check("line", line, fr and "je suis ici : Ironforge, The Commons, cherchez {rt1} au-dessus de ma tête"
	or "i'm in Ironforge, The Commons, look for {rt1} over my head")
check("carrying it: not asked again (that would take it off)", M.MarkWanted(), nil)
advance(10)
find.scripts.PreClick(find, "LeftButton", false)
check("second use: no marker command", find.attrs.macrotext, nil)
find.scripts.PostClick(find, "LeftButton", false)
advance(2)
has("the icon is still named", sentChat[#sentChat].text, "{rt1}")
-- a plain button with no icon over our head says the place only
carried = nil
advance(10)
local plain = M.FindMe()
advance(2)
check("no icon, no mention of one", plain:find("{rt", 1, true), nil)
check("the key binding has its own secure button", BFFMageFind ~= nil, true)
advance(10)
check("sent to the party", sentChat[#sentChat].kind, "PARTY")
check("where token off", M.WhereToken("en"), "")
db.mage.findme.invite = true
check("where token", BFF.modules.mage.tokens("en").where, "(i'm in Ironforge, The Commons)")
check("module tokens kept", type(BFF.modules.mage.tokens("en").dests), "string")
C_Map = { GetBestMapForUnit = function() return 1455 end, GetPlayerMapPosition = function() return { x = 0.4512, y = 0.6204 } end,
	CanSetUserWaypointOnMap = function() return true end }
has("coordinates without map pins", M.WhereLine("en"), "(45, 62)")
MAP_PIN_HYPERLINK = "|A:Waypoint-MapPin-ChatIcon:13:13:0:0|a Map Pin Location"
has("map pin", M.WhereLine("en"), "|Hworldmap:1455:4512:6204|h[")
C_Map, MAP_PIN_HYPERLINK = nil, nil

step("own prices")
check("none", M.PriceOverride({ service = "portal", item = "SW" }), nil)
M.SetPriceOverride("portal", "SW", 5000)
local cfg = BFF.modules.mage.priceOf({ service = "portal", item = "SW", module = "mage" })
check("city price", cfg.amount, 5000)
check("mode", cfg.mode, "fixed_tip")
check("other city", BFF.modules.mage.priceOf({ service = "portal", item = "IF" }), nil)
check("through the desk", BFF.Desk.PriceOf({ service = "portal", item = "SW", module = "mage" }).amount, 5000)
db.prices.water = { mode = "fixed", amount = 100 }
M.SetPriceOverride("water", 5, 300)
check("rank price", M.PriceOverride({ service = "water" }).amount, 300)
check("keeps the fixed mode", M.PriceOverride({ service = "water" }).mode, "fixed")
check("a low-level customer gets rank 2: no override", M.PriceOverride({ service = "water" }, { level = 10 }), nil)
M.SetPriceOverride("food", 4, 0)
check("free", M.PriceOverride({ service = "food" }).mode, "free")
M.SetPriceOverride("portal", "SW", nil)
check("removed", M.PriceOverride({ service = "portal", item = "SW" }), nil)

step("portal clock")
BFF.queue.tickets[#BFF.queue.tickets + 1] = { key = "anna", name = "Anna", short = "Anna", lines = { { service = "portal", item = "SW" } } }
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 10059)
check("60 seconds", M.Clock.Left(), 60)
check("shown", BFFMagePortalClock.shown, true)
check("who is still here", table.concat(M.Clock.Waiting(), ","), "Anna")
clock = clock + 20
check("nudge", M.Clock.Nudge(), fr and "Anna : le portail pour Hurlevent ferme dans 40s" or "Anna: portal to Stormwind closes in 40s")
check("no second nudge right away", M.Clock.Nudge(), nil)
function UnitIsVisible() return false end -- she took it
check("gone", #M.Clock.Waiting(), 0)
clock = clock + 41
BFFMagePortalClock.scripts.OnUpdate(BFFMagePortalClock, 1)
check("closed", BFFMagePortalClock.shown, false)
table.remove(BFF.queue.tickets)

step("options panel and the Mage tab block build and refresh")
M.OpenOptions()
check("panel", BFFMageOptions.shown, true)
SlashCmdList["BFFMAGE"]("")
check("closed again", BFFMageOptions.shown, false)
local holder = widget()
BFF.modules.mage.buildPage(holder)
BFF.modules.mage.refreshPage()
check("tab block built", M.tabExtras, true)

-- Chat inside a dungeon arrives as "secret" values that cannot be compared: such a line is dropped unread.
do
	local SECRET = setmetatable({}, { __eq = function() error("attempt to compare a secret string value") end,
		__index = function() error("attempt to index a secret string value") end })
	issecretvalue = function(v) return rawequal(v, SECRET) end
	local heard, errors = 0, 0
	local was = geterrorhandler
	geterrorhandler = function() return function() errors = errors + 1 end end
	BFF.On("CHAT_MSG_PARTY", function() heard = heard + 1 end)
	fire("CHAT_MSG_PARTY", SECRET, SECRET)
	fire("CHAT_MSG_PARTY", "sw", SECRET)
	check("secret chat line is not handed to anyone", heard, 0)
	check("secret chat line raises no error", errors, 0)
	check("a secret name is no name", BFF.ShortName(SECRET), nil)
	fire("CHAT_MSG_PARTY", "hello", "Anna")
	check("an ordinary line still arrives", heard, 1)
	issecretvalue, geterrorhandler = nil, was
end

print("\nALL MAGE BAR CHECKS PASSED (" .. locale .. ")")
