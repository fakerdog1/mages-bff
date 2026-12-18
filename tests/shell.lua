-- The shell of the addon: per-character setup, settings sections and search, stations, look, log, share, first-run
-- setup, what's new, tab rows. Loads every file in .toc order against a stand-in for the WoW API.
-- Run:  lua5.1 tests/shell.lua [frFR]
local locale = arg[1] or "enUS"
local frames, timers, clock = {}, {}, 1000
local sent, player, realm, inGroup, tocVersion = {}, "Testmagus", "Market", false, "0.2.0"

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
		if k == "GetID" then return function(self) return self.id end end
		if k == "SetID" then return function(self, id) self.id = id end end
		if k == "SetText" then return function(self, t) self.text = t if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end end
		if k == "GetText" then return function(self) return self.text or "" end end
		if k == "SetChecked" then return function(self, v) self.checked = v end end
		if k == "GetChecked" then return function(self) return self.checked end end
		if k == "SetEnabled" then return function(self, v) self.enabled = v and true or false end end
		if k == "SetScale" then return function(self, v) self.scale = v end end
		if k == "SetAlpha" then return function(self, v) self.alpha = v end end
		if k == "SetWidth" then return function(self, v) self.width = v end end
		if k == "GetWidth" then return function(self) return self.width or 100 end end
		if k == "GetHeight" then return function() return 420 end end
		if k == "GetStringWidth" then return function(self) return #(self.text or "") * 7 end end
		if k == "GetFontString" then return function(self) return self end end
		if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
		if k == "GetFrameLevel" then return function() return 1 end end
		if k == "HasFocus" then return function() return false end end
		if k:match("^[A-Z]") then return function() end end
		return nil
	end })
end
function CreateFrame(kind, name) local f = widget() f.kind = kind frames[#frames + 1] = f if name then _G[name] = f end return f end
function PanelTemplates_TabResize(b) b.width = #(b.text or "") * 8 + 40 end
UIParent, UISpecialFrames, SlashCmdList = widget(), {}, {}
Minimap, GameTooltip, TradeFrame = widget(), widget(), widget()
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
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
		if timers[1] and timers[1].at <= clock then table.remove(timers, 1).fn() again = true end
	end
end
function UnitName(unit) return unit == "player" and player or nil end
function UnitExists(unit) return UnitName(unit) ~= nil end
function UnitIsUnit(a, b) return a == b end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel() return 43 end
function UnitFactionGroup() return "Alliance" end
function UnitIsGroupLeader() return true end
function UnitIsAFK() return false end
function IsInGroup() return inGroup end
function IsInRaid() return false end
function GetNumGroupMembers() return 1 end
function GetRealZoneText() return "Ironforge" end
function GetRealmName() return realm end
function Ambiguate(n) return (n:gsub("%-.*", "")) end
function IsSpellKnown(id) return ({ [10059] = true, [11416] = true, [5504] = true, [587] = true })[id] or false end
function IsUsableSpell() return true, false end
function GetSpellInfo(id) return ({ [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge", [5504] = "Conjure Water", [587] = "Conjure Food" })[id] end
function InCombatLockdown() return false end
function IsShiftKeyDown() return false end
function PlaySound() end
function GetBindingKey() return "F5" end
function GetBindingText(k) return k end
function SendChatMessage(text, kind, _, target) sent[#sent + 1] = { text = text, kind = kind, target = target } end
function InviteUnit() end
function GetMoney() return 0 end
function GetItemCount() return 7 end
function GetItemIcon() return "icon" end
function GetChannelList() return 1, "General", false, 2, "Trade - City", false end
function GetAddOnMetadata() return tocVersion end
NUM_BAG_SLOTS = 4
C_Container = { GetContainerNumSlots = function() return 0 end }

local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end
-- Files of this task that the .toc may not list yet are loaded where they belong.
local EXTRA = { ["Core\\Game.lua"] = { "Core\\Log.lua", "Core\\Stations.lua", "Core\\Look.lua", "Core\\Share.lua" },
	["UI\\Settings.lua"] = { "UI\\Log.lua", "UI\\News.lua" } }
local function loadToc(dir, addon, ns)
	local files, listed = {}, {}
	for line in io.lines(dir .. "/" .. addon .. ".toc") do
		local file = line:match("^([%w_\\]+%.lua)%s*$")
		if file then files[#files + 1] = file listed[file] = true end
	end
	for _, file in ipairs(files) do
		assert(loadfile(dir .. "/" .. file:gsub("\\", "/")))(addon, ns)
		for _, extra in ipairs(addon == "BFF" and EXTRA[file] or {}) do
			if not listed[extra] then assert(loadfile(dir .. "/" .. extra:gsub("\\", "/")))(addon, ns) end
		end
	end
end
local passed = 0
local function check(what, got, want)
	if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
	passed = passed + 1
end
local function step(title) print("== " .. title) end
local function click(w, ...) assert(w and w.scripts.OnClick, "no OnClick")(w, ...) end
local function trade(msg, who) fire("CHAT_MSG_CHANNEL", msg, who .. "-Market", "", "2. Trade - City", "", "", 0, 2, "Trade") advance(2) end

if arg[2] == "fresh" then
	local package = {}
	loadToc("BFFEnchanter", "BFFEnchanter", package)
	fire("ADDON_LOADED", "BFFEnchanter")
	check("wait for opt-in", BFF.off, true)
	BFFEnchanterCharDB.on = true
	fire("PLAYER_LOGIN")
	BFF.Setup.Open()
	check("setup before first scan", #BFF.Setup.Services(), 1)
	check("no offers before scan", BFF.Advert.Text(), nil)
	check("no network sales before scan", BFF.Net.Sells(), "")
	BFF.UI.ShowPage("enchanting")
	check("can open book before first scan", BFF.UI.CurrentPage().id, "enchanting")
	package.enchanting.db().recipes = { [20034] = { name = "Enchant Weapon - Crusader" } }
	BFF.Signal("MODULES_CHANGED")
	check("offers after scan", BFF.Net.Sells(), "enchant")
	print(("standalone first run (%s), %d checks passed"):format(locale, passed))
	return
end

if arg[2] == "standalone" then
	-- A mage using the standalone product still gets only the enchanting tools.
	BFFEnchanterCharDB = { on = true }
	BFFEnchanterDB = { ui = { style = "desk" }, setupDone = true }
	BFFEnchanterBookDB = { recipes = { [20034] = { name = "Enchant Weapon - Crusader" } } }
	loadToc("BFFEnchanter", "BFFEnchanter", {})
	fire("ADDON_LOADED", "BFFEnchanter")
	fire("PLAYER_LOGIN")
	fire("PLAYER_ENTERING_WORLD")
	check("travel requires the mage module", BFF.Net.CanTravel(), false)
	check("one service", #BFF.Setup.Services(), 1)
	for _, id in ipairs({ "desk", "enchanting", "customers", "ledger", "network", "adverts", "settings" }) do
		BFF.UI.ShowPage(id)
		check(id, BFF.UI.CurrentPage().id, id)
	end
	for _, id in ipairs(BFF.UI.SettingsPage.order) do check(id, BFF.UI.SettingsSection(id), true) end
	for _, o in ipairs(BFF.UI.SettingsPage.options) do
		check("no mage settings", o.text:lower():find("portal") or o.text:lower():find("portail"), nil)
	end
	BFF.DemandPanel.Toggle()
	check("Market", BFF.DemandPanel.Shown(), true)
	SlashCmdList.BFF("mats")
	check("standalone material deals", BFFMaterialDeals:IsShown(), true)
	BFF.Sourcing.Target(14344, 10)
	fire("CHAT_MSG_CHANNEL", "WTS 12 |Hitem:14344|h[Large Brilliant Shard]|h 3g each", "Seller-Market", "", "Trade", "", "", 2, 2, "Trade")
	check("standalone match", BFFMaterialDeals.rows[1].entry.qty, 3)
	check("standalone target", BFFEnchanterCharDB.sourcing.targets[14344], 10)
	check("no shared character writes", BFFCharDB, nil)
	SlashCmdList.BFF("mats")
	BFF.Texts.Open()
	BFF.News.Open()
	check("standalone release notes", #BFF.News.CHANGES, 1)
	check("no shared account writes", BFFDB, nil)
	check("no shared book writes", BFFEnchantCharDB, nil)
	print(("standalone UI (%s), %d checks passed"):format(locale, passed))
	return
end

-- An account from before this version: account-wide prices, a work style, no version seen.
BFFDB = { open = true, auto = 3, prices = { portal = { mode = "fixed", amount = 5000 } }, sell = { water = false },
	mage = { water = 4 }, ui = { style = "desk" }, setupDone = true }
loadToc("BFF", "BFF", {})
loadToc("BFF_Mage", "BFF_Mage", {})
BFFEnchantCharDB = { recipes = {} }
loadToc("BFF_Enchanting", "BFF_Enchanting", {})
BFFCharDB = { on = true } -- the addon is switched on for this character
fire("ADDON_LOADED", "BFF")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
local db, ns = BFF.db, BFF
if arg[2] == "manytabs" then -- ten tabs with long titles: cut short first, two rows when that is not enough
	local n = 0
	for _ in pairs(ns.modules) do n = n + 1 end
	for i = 1, 4 do
		BFF.UI.AddPage({ id = "extra" .. i, order = 60 + i, title = "A rather long tab title " .. i, build = function(parent) return CreateFrame("Frame", nil, parent) end })
	end
	SlashCmdList.BFF("")
	local count, widest, row, w = 0, 0, nil, 0
	while _G["BFFMainFrameTab" .. (count + 1)] do count = count + 1 end
	check("at least ten tabs", count >= 10, true)
	check("titles cut short", BFF.UI.tabsShort, true)
	check("a cut title", BFF.UI.ShortTitle("A rather long tab title 1"), "A rather .")
	check("never half an accented letter", BFF.UI.ShortTitle("Enchantemént long"), "Enchantem.")
	check("two rows", BFF.UI.tabRows, 2)
	for i = 1, count do _G["BFFMainFrameTab" .. i].scripts.OnClick(_G["BFFMainFrameTab" .. i]) end
	_G["BFFMainFrameTab" .. count].scripts.OnEnter(_G["BFFMainFrameTab" .. count])
	BFF.UI.ShowPage("settings")
	check("settings still reachable", BFF.UI.SettingsSection("look"), true)
	print(("shell ok (%s, many tabs): %d checks"):format(locale, passed))
	return
end
local missing = {}
if locale == "frFR" then -- every text asked for and not translated is remembered
	setmetatable(ns.strings.frFR, { __index = function(_, k) missing[k] = true return nil end })
end

step("Per-character setup, account-wide memory")
check("character key", ns.charKey, "Market-Testmagus")
check("migrated price", db.prices.portal.amount, 5000)
check("migrated switch", db.sell.water, false)
check("migrated automation", db.auto, 3)
check("migrated stock target", db.mage.water, 4)
check("lives in the character's table", db.chars["Market-Testmagus"].prices, db.prices)
check("not left at account level", rawget(db, "prices"), nil)
check("account-wide ledger stays", rawget(db, "ledger") ~= nil, true)
db.auto = 2
check("plain assignment goes to the character", db.chars["Market-Testmagus"].auto, 2)
check("and reads back", db.auto, 2)
BFF.Desk.SetOpen(false)
check("open is the character's, false is kept", db.chars["Market-Testmagus"].open, false)
check("reads false", db.open, false)
BFF.Desk.SetOpen(true)
db.prices.water = { mode = "fixed", amount = 300 }
check("new price in the character's table", db.chars["Market-Testmagus"].prices.water.amount, 300)
check("seeded services", db.sell.portal, true)
-- a second character logs in on the same account
player = "Frosty"
check("switch", ns.UseCharacter(), true)
check("second key", ns.charKey, "Market-Frosty")
check("starts from the account-wide values of before", db.prices.portal.amount, 5000)
check("not from the first character's later change", db.prices.water, nil)
check("its automation", db.auto, 3)
db.prices.portal.amount = 7000
check("first character untouched", db.chars["Market-Testmagus"].prices.portal.amount, 5000)
check("others listed", ns.Chars.List()[1], "Market-Testmagus")
check("copy from another character", ns.Chars.CopyFrom("Market-Testmagus"), true)
check("copied price", db.prices.water.amount, 300)
check("copied automation", db.auto, 2)
db.prices.water.amount = 400
check("a copy, not the same table", db.chars["Market-Testmagus"].prices.water.amount, 300)
check("cannot copy from nobody", ns.Chars.CopyFrom("Nowhere-Nobody"), false)
player = "Testmagus"
ns.UseCharacter()
check("back on the first", db.prices.water.amount, 300)
check("customers shared", db.customers, rawget(db, "customers"))

step("Log ring")
local Lg = ns.LogBook
Lg.Clear()
for i = 1, 320 do BFF.Log("cast", "spell " .. i) end
check("ring holds 300", Lg.Count(), 300)
check("newest first", Lg.List()[1].text, "spell 320")
BFF.Log("nonsense", "odd kind")
check("unknown kind is an error line", Lg.List()[1].kind, "error")
check("not saved by default", db.log, nil)
Lg.SetKeep(true)
for i = 1, 120 do BFF.Log("party", "line " .. i) end
check("saved copy holds 100", #db.log, 100)
check("filter by kind", #Lg.List("party"), 120)
Lg.SetKeep(false)
check("saved copy dropped", db.log, nil)
Lg.Clear()
BFF.Whisper("Anna", "hello there")
check("whisper logged", Lg.List("whisper")[1].text:find("Anna", 1, true) ~= nil, true)
advance(1)
check("and still sent", sent[#sent].target, "Anna")
BFF.GroupSay("not in a group")
check("nothing logged when not grouped", #Lg.List("party"), 0)
inGroup = true
BFF.GroupSay("one sec")
advance(1)
check("party line logged", Lg.List("party")[1].text, "one sec")
check("party line sent", sent[#sent].kind, "PARTY")
inGroup = false
trade("LF port to SW pls", "Anna")
check("request and invite logged", #Lg.List("invite") >= 2, true)
BFF.Customers.Block("zed", "Zed", true)
check("block logged", #Lg.List("blocked"), 1)
check("block still done", BFF.Customers.Blocked("zed"), true)
BFF.Customers.Payment("anna", "Anna", 2000, 0, "portal")
ns.Signal("LEDGER_CHANGED")
check("payment logged", #Lg.List("trade"), 1)
SlashCmdList.BFF("log")
check("log window open", BFFLogFrame.shown, true)
BFFLogFrame.kind.scripts.OnClick(BFFLogFrame.kind)
ns.LogWindow.Open("whisper")
check("window filter", ns.LogWindow.Filter(), "whisper")
local seen = false
for _, r in ipairs(BFFLogFrame.rows) do if (r.text or ""):find("hello there", 1, true) then seen = true end end
check("the whisper is listed", seen, true)
-- with the game's stopwatch, the time of a line is told to the millisecond
do
	local keepDate, keepStop = date, debugprofilestop
	local ran = 5000
	debugprofilestop = function() return ran end
	date = function(f, t) return f == "%H:%M:%S" and os.date("!%H:%M:%S", t) or keepDate(f, t) end
	BFF.Log("cast", "first")
	ran = ran + 1234.5
	BFF.Log("cast", "second")
	local a, b = Lg.List("cast")[2].clock, Lg.List("cast")[1].clock
	local function ms(c) local h, m, s, x = c:match("^(%d+):(%d+):(%d+)%.(%d%d%d)$") return ((h * 60 + m) * 60 + s) * 1000 + x end
	check("stamp has milliseconds", a:match("^%d%d:%d%d:%d%d%.%d%d%d$") ~= nil, true)
	check("1234 ms later", ms(b) - ms(a), 1234)
	date, debugprofilestop = keepDate, keepStop
end
-- "Copy": the lines of the kind that is listed, as plain text in a box, all of it selected
BFF.Log("invite", "Invited |cffffd000|Henchant:1|h[Fiery]|h|r Anna")
check("as text: codes taken out", Lg.Text("invite"):match("^[^\n]*"):find("invite  Invited [Fiery] Anna", 1, true) ~= nil, true)
check("as text: one line each", select(2, Lg.Text():gsub("\n", "")) + 1, Lg.Count())
ns.LogWindow.Copy()
check("copy box shown", BFFLogFrame.box.shown, true)
check("with the whispers only", BFFLogFrame.box.edit.text, Lg.Text("whisper"))
ns.LogWindow.Copy()
check("a second click puts the list back", BFFLogFrame.box.shown, false)
Lg.Clear()
ns.LogWindow.Open("all")
check("empty state shown", BFFLogFrame.empty.shown, true)
SlashCmdList.BFF("log")
check("log window closed", BFFLogFrame.shown, false)
for _, n in ipairs({ "anna" }) do local t = BFF.Desk.FindAny(n) if t then BFF.Desk.Dismiss(t) end end

step("Stations")
local St = ns.Stations
local names = {}
for _, s in ipairs(St.List()) do names[#names + 1] = s.name end
check("three starting stations", #names, 3)
db.sell.portal, db.sell.water, db.sell.food, db.auto, db.ad.channel, db.ui.bar = true, false, false, 1, "say", false
check("save", St.Save("  My corner  ").name, "My corner")
do -- without a name: called after what is on; then edited in place
	local auto = St.Save("   ")
	check("no name: called after what is on", auto.name, locale == "frFR" and "Portails" or "Portals")
	check("set a service in the preset", St.SetSell(auto.name, "water", true) and St.Get(auto.name).sell.water, true)
	check("it is the one in use: the live setup follows", db.sell.water, true)
	check("set its automation", St.SetAuto(auto.name, 3) and db.auto, 3)
	check("rename", St.Rename(auto.name, "Portals + Water"), true)
	check("renamed: still the one in use", St.Current(), "Portals + Water")
	check("a name already taken is refused", select(2, St.Rename("Portals + Water", "My corner")), "taken")
	St.SetSell("My corner", "food", true)
	check("another preset: the live setup does not move", db.sell.food, false)
	St.SetSell("My corner", "food", false)
	St.Delete("Portals + Water")
	db.sell.water, db.auto = false, 1
end
db.sell.portal, db.sell.water, db.auto, db.ad.channel, db.ui.bar = false, true, 3, "trade", true
check("apply", St.Apply("My corner"), true)
check("services back", tostring(db.sell.portal) .. tostring(db.sell.water), "truefalse")
check("automation back", db.auto, 1)
check("advert channel back", db.ad.channel, "say")
check("bar back", db.ui.bar, false)
db.ad.turn = 2
St.Save("My corner")
db.ad.turn = 1
St.Apply("My corner")
check("the advert in turn comes back", db.ad.turn, 2)
db.ad.turn = nil
check("current station", St.Current(), "My corner")
check("the station is the character's", db.chars["Market-Testmagus"].station, "My corner")
check("portal stand sells portals only", St.Apply(names[1]) and db.sell.portal == true and db.sell.water == false, true)
check("unknown station", St.Apply("nope"), false)
local drop = BFF.UI.Dropdown(UIParent, 170, "Station", St.Choices, St.Current, St.Apply)
drop.Update()
check("desk drop-down shows the current station", drop.text:find(names[1], 1, true) ~= nil, true)
click(drop)
BFF.UI.CloseMenu()
check("delete", St.Delete("My corner"), true)
check("gone", St.Get("My corner"), nil)
for i = 1, 20 do St.Save("s" .. i) end
check("twelve at most", #St.List(), St.MAX)
for i = 1, 20 do St.Delete("s" .. i) end
db.ui.bar, db.auto = nil, 2
for id in pairs(db.sell) do db.sell[id] = true end

step("Share: export, import")
local Sh = ns.Share
db.prices.portal = { mode = "fixed_tip", amount = 2000, first = true }
db.msg.en.invite = "hi {name}, come over: é ü | x"
db.msgOff.thanks, db.msgOn.openingParty, db.listen.say, db.kickDelay, db.rules.quickFirst, db.rules.maxWait = true, true, false, 90, true, 300
local text = Sh.Export()
check("version prefix", text:sub(1, 5), "BFF2:")
check("ends with the version that wrote it", text:match(":([%d%.]+)$"), ns.VERSION)
check("safe characters only", text:match("^[%w%-_:%.]+$") ~= nil, true)
check("base64 round trip", Sh.Decode(Sh.Encode("a\0b\255cd")), "a\0b\255cd")
db.prices.portal = { mode = "tips" }
db.msg.en.invite, db.msgOff.thanks, db.msgOn.openingParty, db.listen.say, db.kickDelay = nil, nil, nil, true, 45
db.rules.quickFirst, db.rules.maxWait = nil, nil
local ok, what = Sh.Import("  " .. text .. "\n")
check("import", ok, true)
check("price mode", db.prices.portal.mode, "fixed_tip")
check("price amount", db.prices.portal.amount, 2000)
check("pay first", db.prices.portal.first, true)
check("message, without the bar character", db.msg.en.invite, "hi {name}, come over: é ü  x")
check("message switch", db.msgOff.thanks, true)
check("opt-in switch", db.msgOn.openingParty, true)
check("listen switch", db.listen.say, false)
check("option", db.kickDelay, 90)
check("queue rule", db.rules.maxWait, 300)
check("queue told", BFF.queue.rules.quickFirst, true)
check("counted", what.prices > 0 and what.messages == 1, true)
do -- the whole setup travels: per-service approach, pauses, presets
	db.approach, db.guess = { enchant = "whisper" }, { enchant = "both" }
	db.declineQuiet, db.whisperQuiet, db.leftQuiet = 300, 600, 1800
	St.Save("Friend's raid")
	local n0 = #St.List()
	-- everything else that is a setting, and what a module holds
	db.ads = { { name = "Evening", text = "WTS |cffff0000ports|r" } }
	db.place = { city = "high" }
	db.ui.style, db.ui.main = "gold", { x = 10 }
	db.mage = db.mage or {}
	db.mage.priceFor = { SW = 1500 }
	local modSaved = { fee = { ["weapon:crusader:"] = 5000 }, star = { ["weapon:crusader:"] = true } }
	local modGot
	ns.modules.sharetest = { id = "sharetest", exportSettings = function() return modSaved end, importSettings = function(t) modGot = t end }
	ns.moduleOrder[#ns.moduleOrder + 1] = "sharetest"
	local all = Sh.Export()
	db.ads, db.place, db.ui.style, db.ui.main.x, db.mage.priceFor, db.guess = nil, nil, nil, 99, nil, nil
	db.approach, db.declineQuiet, db.whisperQuiet, db.leftQuiet = nil, nil, nil, nil
	St.Delete("Friend's raid")
	local ok2, got = Sh.Import(all)
	check("whole setup: imported", ok2, true)
	check("whole setup: approach", db.approach.enchant .. " " .. db.guess.enchant, "whisper both")
	db.guess = nil
	check("whole setup: pauses", db.declineQuiet + db.whisperQuiet + (db.leftQuiet or 0), 2700)
	check("everything: adverts, without colour codes", db.ads[1].name .. "/" .. db.ads[1].text, "Evening/WTS cffff0000portsr")
	check("everything: prices by place", db.place.city, "high")
	check("everything: the look, not the window positions", db.ui.style .. db.ui.main.x, "gold99")
	check("everything: the mage's own prices", db.mage.priceFor.SW, 1500)
	check("everything: a module's settings", modGot and modGot.fee["weapon:crusader:"] == 5000 and modGot.star["weapon:crusader:"], true)
	db.customers.zed = { paid = 5 }
	check("everything: never the customers", Sh.Export():find(Sh.Encode("zed"), 1, true), nil)
	db.customers.zed = nil
	-- a wrong kind of value is not taken
	db.place = { city = "low" }
	local snap = Sh.Snapshot
	Sh.Snapshot = function() local d = snap() d.full.core.place = "oops" return d end
	local bad = Sh.Export()
	Sh.Snapshot = snap
	Sh.Import(bad)
	check("everything: a value of the wrong kind is left out", type(db.place) == "table" and db.place.city, "low")
	ns.modules.sharetest, ns.moduleOrder[#ns.moduleOrder] = nil, nil
	db.ads, db.place, db.ui.style, db.ui.main, db.mage.priceFor = nil, nil, nil, nil, nil
	check("whole setup: presets", (St.Get("Friend's raid") ~= nil) and #St.List() == n0 and got.presets == n0, true)
	db.approach, db.declineQuiet, db.whisperQuiet, db.leftQuiet = nil, nil, nil, nil
	St.Delete("Friend's raid")
end
check("not ours", select(2, Sh.Import("hello")), "prefix")
check("newer version", select(2, Sh.Import("BFF3:abcd:0000")), "version")
check("newer version: says which one", select(3, Sh.Import("BFF3:abcd:0000:0.9.1")), "0.9.1")
check("the version at the end may be missing", Sh.Import((text:gsub(":[%d%.]+$", ""))), true)
check("cut short", select(2, Sh.Import(text:sub(1, #text - 30))), "damaged")
check("one letter changed", select(2, Sh.Import((text:gsub("^(BFF2:....).", "%1" .. (text:sub(10, 10) == "A" and "B" or "A"))))), "damaged")
check("empty", select(2, Sh.Import("")), "empty")
-- a well-formed text with hostile content: only known, well-typed fields are taken
local function forge(raw)
	local a, b = 1, 0
	for i = 1, #raw do a = (a + raw:byte(i)) % 65521 b = (b + a) % 65521 end
	return "BFF1:" .. Sh.Encode(raw) .. ":" .. ("%04x%04x"):format(b, a)
end
local evil = "{s1:vn1;s6:prices{s6:portal{s4:modes5:bogus}s5:water{s4:modes5:fixeds6:amountn-5;}}s4:opts{s9:customers{}s9:kickDelayn99999;}s4:auton9;}"
db.prices.water = { mode = "tips" }
check("forged text reads", Sh.Import(forge(evil)), true)
check("unknown mode refused", db.prices.portal.mode, "fixed_tip")
check("negative amount clamped", db.prices.water.amount, 0)
check("unknown option ignored", type(db.customers), "table")
check("option clamped", db.kickDelay, 600)
check("automation clamped", db.auto, 3)
check("code is only text", Sh.Import(forge("{s1:vn1;s3:msg{s2:en{s2:ads25:os.exit() print('gotcha')}}}")), true)
check("stored as a message", db.msg.en.ad, "os.exit() print('gotcha')")
db.msg.en.ad, db.msg.en.invite, db.msgOff.thanks, db.msgOn.openingParty, db.listen.say, db.kickDelay, db.auto = nil, nil, nil, nil, true, 45, 2
db.rules.quickFirst, db.rules.maxWait = nil, nil

step("Look")
local Lk = ns.Look
SlashCmdList.BFF("")
check("window open", BFFMainFrame.shown, true)
Lk.Set("scale", 1.2)
check("scale on the main window", BFFMainFrame.scale, 1.2)
Lk.Set("alpha", 0.7)
check("opacity", BFFMainFrame.alpha, 0.7)
local other = CreateFrame("Frame")
Lk.Apply(other)
check("another window follows", other.scale, 1.2)
Lk.Set("accent", "blue")
check("accent colour", select(3, Lk.Accent()), 0.92)
Lk.Set("lock", true)
check("locked", Lk.Locked(), true)
BFFMainFrame.moved = nil
BFFMainFrame.StartMoving = function(self) self.moved = true end
BFFMainFrame.scripts.OnDragStart(BFFMainFrame)
check("a locked window does not move", BFFMainFrame.moved, nil)
Lk.Reset()
BFFMainFrame.scripts.OnDragStart(BFFMainFrame)
check("unlocked, it moves", BFFMainFrame.moved, true)
check("scale back", BFFMainFrame.scale, 1)

step("Hidden in combat")
fire("PLAYER_REGEN_DISABLED")
check("off by default: stays", BFFMainFrame.shown, true)
fire("PLAYER_REGEN_ENABLED")
db.ui.hideCombat = true
fire("PLAYER_REGEN_DISABLED")
check("hidden in combat", BFFMainFrame.shown, false)
fire("PLAYER_REGEN_ENABLED")
check("shown again after", BFFMainFrame.shown, true)
SlashCmdList.BFF("")
fire("PLAYER_REGEN_DISABLED")
fire("PLAYER_REGEN_ENABLED")
check("a window I closed stays closed", BFFMainFrame.shown, false)
db.ui.hideCombat = nil

step("Settings: sections, options, search, defaults")
local UI = BFF.UI
UI.ShowPage("settings")
local page = UI.SettingsPage
check("ten sections", #page.order, 10)
check("in the asked order", table.concat(page.order, " "), "general sell listen advert auto queue look data stations language")
local perSection = {}
for _, o in ipairs(page.options) do
	perSection[o.section] = (perSection[o.section] or 0) + 1
	assert(type(o.tip) == "string" and #o.tip > 10, "option without a tooltip: " .. o.text)
end
for _, id in ipairs(page.order) do
	local sec = page.sections[id]
	check(id .. " has options", (perSection[id] or 0) > 0, true)
	check(id .. " has Back to defaults", sec.resetButton ~= nil, true)
	check(id .. " opens", UI.SettingsSection(id), true)
	check(id .. " shown", sec.frame.shown, true)
	if sec.toggle then click(sec.toggle) click(sec.toggle) end
	for _, r in ipairs(sec.rows) do
		for _, w in pairs(r) do
			if type(w) == "table" and rawget(w, "scripts") and w.scripts.OnEnter then w.scripts.OnEnter(w) end
		end
	end
end
check("General has at most ten options", perSection.general <= 10, true)
check("a section name works too", UI.SettingsSection(BFF.L["Look"]:lower():sub(1, 3)), true)
check("unknown section", UI.SettingsSection("zzz"), false)
-- More options fold
UI.SettingsSection("auto")
local auto = page.sections.auto
local folded
for _, r in ipairs(auto.rows) do if r.more then folded = r end end
check("folded at first", folded.shown, false)
click(auto.toggle)
check("unfolded", folded.shown, true)
click(auto.toggle)
-- options act
UI.SettingsSection("queue")
local q = page.sections.queue
local quick
for _, o in ipairs(page.options) do if o.section == "queue" and not quick then quick = o end end
quick.row.check.checked = true
click(quick.row.check)
check("quick jobs first stored", db.rules.quickFirst, true)
check("queue rules applied", BFF.queue.rules.quickFirst, true)
db.rules.maxWait = 300
BFF.queue:setRules(db.rules)
click(q.resetButton) click(q.resetButton)
check("back to defaults: quick", db.rules.quickFirst, nil)
check("back to defaults: wait", db.rules.maxWait, nil)
check("other sections untouched", db.listen.trade, true)
db.listen.trade, db.sound = false, false
click(page.sections.listen.resetButton)
check("one click only arms", db.listen.trade, false)
click(page.sections.listen.resetButton)
check("second click resets", db.listen.trade, true)
check("General not reset by Listening", db.sound, false)
click(page.sections.general.resetButton) click(page.sections.general.resetButton)
check("General reset", db.sound, true)
-- existing options still reachable
local wanted = { "Sound on a new request", "Pop up new requests", "Show the minimap button", "Show the one-key bar",
	"Remove served customers from my group", "Collect the price from everyone before a shared portal",
	"Whisper the customer when inviting them", "Turn my party into a raid when it is full", "How I like to work" }
for _, w in ipairs(wanted) do
	local found = false
	for _, o in ipairs(page.options) do if o.text == BFF.L[w] then found = true end end
	check("option kept: " .. w, found, true)
end
-- search
local word = locale == "frFR" and "raid" or "raid"
local hits = UI.SettingsFind(word)
check("search finds the raid option", hits[1] and hits[1].section, "auto")
check("search needs every word", #UI.SettingsFind("raid zzzz"), 0)
page.search:SetText(word)
check("results shown", page.resultFrame.shown, true)
check("sections hidden while searching", page.sections[page.current].frame.shown, false)
page.search.scripts.OnEnterPressed(page.search)
check("enter jumps to the section", page.current, "auto")
check("unfolds More options for it", page.sections.auto.open, true)
check("lights the option", hits[1].row.glow.shown, true)
advance(4)
check("the light goes out", hits[1].row.glow.shown, false)
page.search:SetText("qqqqqq")
check("no match: helpful text", page.resultFrame.empty.shown, true)
page.search:SetText("")
check("search cleared", page.resultFrame.shown, false)
-- gear
local gear = UI.Gear(UIParent, "queue")
SlashCmdList.BFF("")
click(gear)
check("gear opens the window", BFFMainFrame.shown, true)
check("on its section", page.current, "queue")
gear.scripts.OnEnter(gear)
-- share box in Data
UI.SettingsSection("data")
click(page.exportButton)
check("export fills the copy box", page.shareBox.text:sub(1, 5), "BFF2:")
db.kickDelay = 20
click(page.exportButton)
local exported = page.shareBox.text
db.kickDelay = 45
page.shareBox:SetText(exported)
click(page.importButton) click(page.importButton)
check("import from the box", db.kickDelay, 20)
db.kickDelay = 45
page.shareBox:SetText("rubbish")
click(page.importButton) click(page.importButton)
check("bad text explained", page.shareMsg.text:find("ff4c4c", 1, true) ~= nil, true)
-- stations from the page
UI.SettingsSection("stations")
page.stationBox:SetText("Bench")
click(page.stationSave)
check("station saved from Settings", St.Get("Bench") ~= nil, true)
St.Delete("Bench")
-- language
db.lang = "frFR"
ns.ApplyLanguage()
check("interface language override", BFF.Lang(), "fr")
check("a text follows", BFF.L["Settings"], "Réglages")
db.lang = "enUS"
ns.ApplyLanguage()
check("and back to English", BFF.L["Settings"], "Settings")
check("texts read at load are translated again", ns.Tr(ns.strings.frFR and locale == "frFR" and "Réglages" or "Settings"), "Settings")
db.lang = nil
ns.ApplyLanguage()
check("follows the game", ns.locale, locale)
db.replyLang = "fr"
check("customers answered in French", BFF.Parser.parse("LF port to SW pls", {}).lang, "fr")
db.replyLang = "en"
check("customers answered in English", BFF.Parser.parse("cherche un portail pour hurlevent svp", {}).lang, "en")
db.replyLang = nil
check("their own language", BFF.Parser.parse("cherche un portail pour hurlevent svp", {}).lang, "fr")
for _, f in ipairs(frames) do
	if f.scripts.OnSizeChanged then f.scripts.OnSizeChanged(f) end
end

step("Tabs: up to ten")
check("one row when they fit", UI.tabRows, 1)

step("First-run setup")
local S = ns.Setup
check("an existing user is not asked", S.Shown(), false)
advance(10)
check("still not", BFFWelcome, nil)
SlashCmdList.BFF("setup")
check("/bff setup opens it", S.Shown(), true)
check("screen one", S.step, 1)
check("back hidden on the first screen", BFFWelcome.back.shown, false)
S.Sell("food", false)
click(BFFWelcome.next)
check("screen two", S.step, 2)
local portal
for _, s in ipairs(S.Services()) do if s.id == "portal" then portal = s end end
S.Price(portal, "fixed", 1500)
click(BFFWelcome.next)
check("screen three", S.step, 3)
check("done shown on the last screen", BFFWelcome.done.shown, true)
click(BFFWelcome.back)
check("back", S.step, 2)
click(BFFWelcome.next)
S.Auto(3)
click(BFFWelcome.chat)
db.setupDone = false
click(BFFWelcome.done)
check("closed", S.Shown(), false)
check("result: what I sell", db.sell.food, false)
check("result: price mode", db.prices.portal.mode, "fixed")
check("result: price amount", db.prices.portal.amount, 1500)
check("result: automation", db.auto, 3)
check("result: work style", db.ui.style, "chat")
check("result: setup done", db.setupDone, true)

step("What's new")
local N = ns.News
check("shown once to an install from before", BFFNews ~= nil and BFFNews.shown, true)
click(BFFNews.ok)
BFFNews.scripts.OnHide(BFFNews)
check("version remembered", db.seenVersion, "0.2.0")
check("not due again", N.Due(), false)
tocVersion = "0.9.1"
check("due after an update", N.Due(), true)
N.Open()
BFFNews.never.checked = true
click(BFFNews.never)
click(BFFNews.ok)
tocVersion = "0.9.1"
check("do not show again", N.Due(), false)

step("Money is typed in gold, silver and copper")
do
	local got, calls = "unset", 0
	local m = UI.MoneyBox(UIParent, function(copper) got, calls = copper, calls + 1 end)
	m:SetCopper(12345)
	check("gold field", m.fields[1].text, "1")
	check("silver field", m.fields[2].text, "23")
	check("copper field", m.fields[3].text, "45")
	check("reads back", m:GetCopper(), 12345)
	m:SetCopper(2000)
	check("20 silver: gold stays empty", m.fields[1].text, "")
	check("20 silver: silver", m.fields[2].text, "20")
	check("20 silver: copper stays empty", m.fields[3].text, "")
	m:SetCopper(0)
	check("zero is shown as 0 copper", m.fields[3].text, "0")
	check("zero reads as zero", m:GetCopper(), 0)
	m:SetCopper(nil)
	check("nothing: all empty", m.fields[1].text .. m.fields[2].text .. m.fields[3].text, "")
	check("nothing reads as nothing", m:GetCopper(), nil)
	m.fields[1].text, m.fields[2].text = "2", "50"
	m.fields[2].scripts.OnEnterPressed(m.fields[2])
	check("Enter saves", got, 25000)
	m.fields[3].text = "7"
	m.fields[3].scripts.OnTextChanged(m.fields[3], true)
	m.fields[3].scripts.OnEditFocusLost(m.fields[3])
	check("leaving a changed field saves", got, 25007)
	m.fields[3].scripts.OnEditFocusLost(m.fields[3])
	check("leaving an unchanged field does not save again", calls, 2)
	m.fields[1].text = "9"
	m.fields[1].scripts.OnEscapePressed(m.fields[1])
	check("Escape puts the value back", m:GetCopper(), nil)
	m.fields[1].scripts.OnTabPressed(m.fields[1])

	-- the compact form: the amount with its coins, a click opens the three fields
	local saved, n = "unset", 0
	local b = UI.MoneyButton(UIParent, 60, function(copper) saved, n = copper, n + 1 end)
	b:SetCopper(150)
	check("button shows coins", b.text.text, ns.Coins(150))
	b.scripts.OnClick(b)
	check("popup opens", BFFMoneyPopup.shown, true)
	check("popup holds the amount", BFFMoneyPopup.box:GetCopper(), 150)
	BFFMoneyPopup.box.fields[2].text = "3"
	BFFMoneyPopup.box.fields[2].scripts.OnEnterPressed(BFFMoneyPopup.box.fields[2])
	check("popup saves", saved, 350)
	check("button updated", b:GetCopper(), 350)
	check("popup closed", BFFMoneyPopup.shown, false)
	b.scripts.OnClick(b)
	for i = 1, 3 do BFFMoneyPopup.box.fields[i].text = "" end
	BFFMoneyPopup.box.fields[1].scripts.OnEnterPressed(BFFMoneyPopup.box.fields[1])
	check("emptied: nothing", saved, nil)
	check("button empty", b.text.text, "")
	check("saved twice", n, 2)
end

if locale == "frFR" then
	-- every text of this task's files must have its French
	local mine, bad = "", {}
	for _, file in ipairs({ "Core/Game.lua", "Core/Data.lua", "Core/Log.lua", "Core/Stations.lua", "Core/Look.lua", "Core/Share.lua",
		"UI/Settings.lua", "UI/Main.lua", "UI/Welcome.lua", "UI/Minimap.lua", "UI/Menu.lua", "UI/Log.lua", "UI/News.lua",
		"Core/Net.lua", "Core/Mats.lua", "UI/Network.lua" }) do
		local fh = assert(io.open("BFF/" .. file))
		mine = mine .. fh:read("*a")
		fh:close()
	end
	setmetatable(ns.strings.frFR, nil)
	for key in mine:gmatch('"([^"\n]+)"') do
		if mine:find('L["' .. key .. '"]', 1, true) or missing[key] then
			if ns.strings.frFR[key] == nil and key:match("%a%a") then bad[#bad + 1] = key end
		end
	end
	for _, key in ipairs(bad) do print("  no French: " .. key) end
	check("French for every text", #bad, 0)
end
step("On or off for this character")
do
	local S, reloads = ns.Switch, 0
	ReloadUI = function() reloads = reloads + 1 end
	check("on for this character", S.On(), true)
	check("on: not marked off", ns.off, false)
	-- a character that never answered: off until it says yes
	ns.char.on, ns.newChar = nil, true
	check("never answered: nothing runs", S.Decide(), false)
	check("never answered: marked off", ns.off, true)
	trade("WTB portal to SW", "Olaf")
	check("off: chat is not read", ns.Desk.FindAny("olaf"), nil)
	SlashCmdList["BFF"]("")
	check("off: /bff asks instead of opening", S.Shown(), true)
	click(BFFSwitch.off)
	check("kept off: saved", ns.char.on, false)
	check("kept off: no reload", reloads, 0)
	check("kept off: the question is gone", S.Shown(), false)
	BFF_OnAddonCompartmentClick()
	check("off: the addon menu asks too", S.Shown(), true)
	click(BFFSwitch.on)
	check("turned on: saved", ns.char.on, true)
	check("turned on: the interface reloads", reloads, 1)
	check("after the reload it starts", S.Decide(), true)
	trade("WTB portal to SW", "Olaf")
	check("on: chat is read again", ns.Desk.FindAny("olaf") ~= nil, true)
	S.Set(true)
	check("already on: nothing happens", reloads, 1)
	S.Set(false)
	check("unticked in Settings: saved", ns.char.on, false)
	check("unticked in Settings: reloads", reloads, 2)
	-- a mage set up before the question existed is not asked
	ns.char.on, ns.newChar, ns.db.setupDone = nil, nil, true
	check("an existing mage stays on", S.Decide(), true)
	check("and that is saved", ns.char.on, true)
	ns.char.on, ns.newChar = nil, true
	check("a new character is asked", S.Decide(), false)
	ns.char.on, ns.newChar = true, nil
	S.Decide()
	ReloadUI = nil
end
print(("shell ok (%s): %d checks"):format(locale, passed))
