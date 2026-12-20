-- Loads every file in .toc order against a stand-in for the WoW API and plays a whole selling session.
-- It catches our own mistakes (nil calls, wrong flow), not differences in the real client.
-- Run:  lua5.1 tests/smoke.lua [frFR]
local locale = arg[1] or "enUS"
local frames, timers, clock = {}, {}, 1000
local sentChat, invites, trades, removed, picked = {}, {}, {}, {}, 0
local party, tradePartner, money, targetMoney, tradeItems, bags = {}, nil, 100000, 0, {}, {}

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
		if k == "SetText" then return function(self, t) self.text = t end end
		if k == "GetText" then return function(self) return self.text or "" end end
		if k == "SetChecked" then return function(self, v) self.checked = v end end
		if k == "GetChecked" then return function(self) return self.checked end end
		if k == "SetAttribute" then return function(self, a, v) self.attrs[a] = v end end
		if k == "GetAttribute" then return function(self, a) return self.attrs[a] end end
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
	frames[#frames + 1] = f
	if name then _G[name] = f end
	if template and template:find("SecureFrameTemplate", 1, true) then f.secureParent = parent end
	if name and (name == "BFFChat" or name:match("^BFFChatWin%d+$")) then
		for _, method in ipairs({ "Hide", "Show", "ClearAllPoints", "SetPoint" }) do
			local original = f[method]
			f[method] = function(...)
				assert(not InCombatLockdown(), "ordinary " .. method .. " on a protected chat in combat")
				return original(...)
			end
		end
	end
	return f
end
-- Only the restricted click snippet can hide the parent during combat. Run the actual snippet
-- with a stand-in frame handle, then run the ordinary click handler under lockdown as usual.
function SecureHandlerWrapScript(button, script, header, body)
	assert(not InCombatLockdown() and button.secureParent and header == button)
	local run = setfenv(assert(loadstring(body)), {
		self = { GetParent = function() return { Hide = function() button.secureParent.shown = false end } end },
	})
	local click = button.scripts[script]
	button.scripts[script] = function(...)
		run()
		click(...)
	end
end
UIParent, UISpecialFrames, SlashCmdList = widget(), {}, {}
UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 900 end
Minimap = widget()
afk = false
function UnitIsAFK() return afk end
GameTooltip, TradeFrame = widget(), widget()
TradeFrame.shown = false
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) print("  chat> " .. m) end }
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
			local t = table.remove(timers, 1)
			t.fn()
			again = true
		end
	end
end
function UnitName(unit)
	if unit == "player" then return "Testmagus" end
	if unit == "NPC" then return tradePartner end
	local i = tonumber(unit:match("^party(%d)$"))
	return i and party[i] or nil
end
function UnitExists(unit) return UnitName(unit) ~= nil end
function UnitIsUnit(a, b) return a == b end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel(unit) return unit == "player" and 43 or 30 end
function UnitFactionGroup() return "Alliance" end
function UnitIsGroupLeader() return true end
function IsInGroup() return #party > 0 end
function IsInRaid() return false end
function GetNumGroupMembers() return #party + 1 end
-- kept by the game for its own windows: calling it puts up "BFF has been blocked from an action ..."
ALLIES_ASKED = 0
C_RecentAllies = { TryRequestRecentAlliesData = function() ALLIES_ASKED = ALLIES_ASKED + 1 end, GetRecentAllyByFullName = function() return nil end }
TEST_ZONE = "Dustwallow Marsh" -- not a town of theirs: portals to every city are a sale here
function GetRealZoneText() return TEST_ZONE end
function GetRealmName() return "Market" end
function Ambiguate(n) return (n:gsub("%-.*", "")) end
local KNOWN = { [10059] = true, [11416] = true, [3561] = true, [3562] = true, [5504] = true, [5505] = true, [587] = true }
local NAMES = { [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge", [5504] = "Conjure Water", [587] = "Conjure Food" }
function IsSpellKnown(id) return KNOWN[id] or false end
function IsUsableSpell() return true, false end
function GetSpellInfo(id) return NAMES[id] end
function InCombatLockdown() return false end
function IsShiftKeyDown() return false end
function PlaySound() end
function GetBindingKey() return "F5" end
function GetBindingText(k) return k end
function SendChatMessage(text, kind, _, target) sentChat[#sentChat + 1] = { text = text, kind = kind, target = target } print(("  %s%s: %s"):format(kind, target and (" " .. tostring(target)) or "", text)) end
function InviteUnit(name) invites[#invites + 1] = name end
function UninviteUnit(name) removed[#removed + 1] = name end
function InitiateTrade(unit) trades[#trades + 1] = UnitName(unit) end
function GetMoney() return money end
runes = 10
function GetItemCount(id) return id == 17032 and runes or 7 end
function GetItemIcon() return "icon" end
function GetTargetTradeMoney() return targetMoney end
function GetTradePlayerItemInfo(i) local it = tradeItems[i] if it then return "item", nil, it.count end end
function GetTradePlayerItemLink(i) local it = tradeItems[i] return it and ("|Hitem:" .. it.id .. "::|h[x]|h") or nil end
function ClickTradeButton(slot) if picked then tradeItems[slot] = picked picked = nil end end
function ClearCursor() end
function GetChannelList() return 1, "General", false, 2, "Trade - City", false end
NUM_BAG_SLOTS = 4
C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
	GetContainerItemID = function(bag, slot) return bags[slot] and bags[slot].id end,
	GetContainerItemInfo = function(bag, slot) local b = bags[slot] return b and { stackCount = b.count, isLocked = b.locked } end,
	PickupContainerItem = function(bag, slot) local b = bags[slot] b.locked = true picked = { id = b.id, count = b.count } end,
}

local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end
local function loadToc(dir, addon, ns)
	for line in io.lines(dir .. "/" .. addon .. ".toc") do
		local file = line:match("^([%w_\\]+%.lua)%s*$")
		if file then assert(loadfile(dir .. "/" .. file:gsub("\\", "/")))(addon, ns) end
	end
end
local function check(what, got, want)
	if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end
local function step(title) print("\n== " .. title) end
local function nextText() local a = BFF.Desk.NextAction() return a.kind .. " | " .. tostring(a.spell or "") .. " | " .. tostring(a.text) end
local function press() BFF.Bar.Refresh() advance(1) BFFActionButton.scripts.PostClick(BFFActionButton) end
local function join(name) party[#party + 1] = name fire("GROUP_ROSTER_UPDATE") end
local function leave(name) for i, n in ipairs(party) do if n == name then table.remove(party, i) end end fire("GROUP_ROSTER_UPDATE") end
local function completeTrade(name, pays)
	targetMoney = pays
	fire("TRADE_MONEY_CHANGED")
	fire("TRADE_PLAYER_ITEM_CHANGED")
	fire("UI_INFO_MESSAGE", 1, "Trade complete.")
	money = money + pays
	for slot, b in pairs(bags) do if b.locked then bags[slot] = nil end end
	TradeFrame.shown, tradePartner, tradeItems, targetMoney = false, nil, {}, 0
	fire("TRADE_CLOSED")
	advance(2)
end
local function openTrade(name) tradePartner, TradeFrame.shown, tradeItems = name, true, {} fire("TRADE_SHOW") advance(1) end
local function trade(msg, who) fire("CHAT_MSG_CHANNEL", msg, who .. "-Market", "", "2. Trade - City", "", "", 0, 2, "Trade") advance(2) end
local function whisper(msg, who) fire("CHAT_MSG_WHISPER", msg, who .. "-Market") advance(2) end
local function ticket(name) return BFF.Desk.FindAny(name:lower()) end

loadToc("BFF", "BFF", {})
MageNS = {}
loadToc("BFF_Mage", "BFF_Mage", MageNS)
BFFEnchantCharDB = { recipes = {
	[20034] = { name = "Enchant Weapon - Crusader", reagents = { { id = 14344, count = 4, name = "Large Brilliant Shard" } } },
	[13939] = { name = "Enchant Bracer - Greater Strength", desc = "Permanently enchant bracers to increase Strength by 7.", reagents = {} },
	[13890] = { name = "Enchant Boots - Minor Speed", desc = "Permanently enchant boots to give a slight movement speed increase.", reagents = {} },
	[990001] = { name = "Enchant Boots - Swiftness", desc = "Permanently enchant boots to increase movement speed by 4%.", reagents = {} },
	-- spell power on one piece only, a necklace: never the answer to "+65 sp" (a real whisper, 2026-12-10)
	[1249057] = { name = "Enchant Necklace - Spell Power", desc = "Permanently enchant a necklace to increase spell damage and healing by up to 6.", reagents = {} },
} }
loadToc("BFF_Enchanting", "BFF_Enchanting", {})
loadToc("BFF_Professions", "BFF_Professions", {})
BFFCharDB = { on = true } -- the addon is switched on for this character
fire("ADDON_LOADED", "BFF")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
local db = BFF.db
db.sign = false -- the addon's name behind a few lines has its own step ("The addon names itself")
check("default portal price", db.prices.portal.mode, "tips")
db.prices.portal = { mode = "fixed_tip", amount = 2000 } -- 20s + optional tip, as the user sells
db.setupDone = false

step("Anna: portal + 2 stacks of water, public chat")
trade("LF port to SW and 2 stacks water pls", "Anna")
check("invited", invites[1], "Anna-Market")
check("stage", ticket("Anna").stage, "coming")
join("Anna")
check("stage after joining", ticket("Anna").stage, "ready")
print("  next: " .. nextText())
check("conjure first", BFF.Desk.NextAction().spell, "Conjure Water")
BFF.Bar.Refresh()
check("button casts", BFFActionButton.attrs.spell, "Conjure Water")
bags[1], bags[2], bags[3] = { id = 2288, count = 20 }, { id = 2288, count = 20 }, { id = 2288, count = 20 }
fire("BAG_UPDATE_DELAYED")
check("then trade", BFF.Desk.NextAction().kind, "trade")
press()
check("trade opened with", trades[1], "Anna")
openTrade("Anna")
check("fill step", BFF.Desk.NextAction().kind, "fill")
press()
advance(2)
check("two stacks placed", (tradeItems[1] and 1 or 0) + (tradeItems[2] and 1 or 0), 2)
completeTrade("Anna", 5000)
check("paid", ticket("Anna").paid, 5000)
print("  next: " .. nextText())
check("portal next", BFF.Desk.NextAction().spell, "Portal: Stormwind")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
advance(2)
check("done", ticket("Anna").stage, "done")
check("card visits", db.customers.anna.visits, 1)
check("card paid", db.customers.anna.paid, 5000)
check("card tips", db.customers.anna.tips, 3000)
advance(60)
check("removal offered", BFF.Desk.NextAction().kind, "kick")
press()
check("removed", removed[1], "Anna-Market")
leave("Anna")
print("  next: " .. nextText())

step("Whispers: talk, a locked portal, a price question")
whisper("bro is undercutting the portal market", "Bruno")
check("talk ignored", ticket("Bruno"), nil)
whisper("port to darnassus pls", "Carl")
check("no invite for a locked portal", #invites, 1)
whisper("how much?", "Dora")
whisper("c'est combien ?", "Emil")

step("Fay (French): pay first")
db.prices.portal.first = true
trade("cherche mage portail Hurlevent svp", "Fay")
join("Fay")
check("waits for payment", ticket("Fay").waitingFor, "payment")
check("nothing to do yet", BFF.Desk.NextAction().kind == "spell" and BFF.Desk.NextAction().spell == "Portal: Stormwind", false)
openTrade("Fay")
completeTrade("Fay", 2000)
check("ready after paying", ticket("Fay").stage, "ready")
check("portal", BFF.Desk.NextAction().spell, "Portal: Stormwind")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
advance(2)
check("done", ticket("Fay").stage, "done")
leave("Fay")
db.prices.portal.first = nil

step("Gus: served, leaves without paying the fixed part")
trade("WTB portal stormwind", "Gus")
join("Gus")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
advance(2)
check("payment stage", ticket("Gus").stage, "payment")
check("trade offered", BFF.Desk.NextAction().kind, "trade")
leave("Gus")
check("owes on the card", db.customers.gus.owes, 2000)

check("collecting before a shared portal is off unless ticked", BFFDB.collectFirst, false)
BFFDB.collectFirst = true -- ticked for the next two scenes
step("Hana, Ivo, Olga: one portal for three, gold collected first")
advance(70) -- the portal opened for Gus has closed
trade("LF portal to SW", "Hana")
trade("need port to stormwind pls", "Ivo")
trade("WTB portal SW", "Olga")
join("Hana") join("Ivo") join("Olga")
local a1 = BFF.Desk.NextAction()
print("  next: " .. a1.text)
check("collect before casting", a1.kind .. "/" .. a1.ticket.short, "trade/Hana")
press()
openTrade("Hana") completeTrade("Hana", 2000)
check("then the second", BFF.Desk.NextAction().ticket.short, "Ivo")
press() -- Ivo does not accept the trade
check("moves on to the third", BFF.Desk.NextAction().ticket.short, "Olga")
press()
openTrade("Olga") completeTrade("Olga", 3000)
print("  next: " .. BFF.Desk.NextAction().text)
check("waits for the one who has not paid", BFF.Desk.NextAction().kind, "idle")
advance(15)
check("asks him again", BFF.Desk.NextAction().kind .. "/" .. BFF.Desk.NextAction().ticket.short, "trade/Ivo")
BFF.Desk.OpenAnyway("SW")
check("open anyway", BFF.Desk.NextAction().spell, "Portal: Stormwind")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
advance(2)
check("paid ones are done, the other owes", ticket("Hana").stage .. "/" .. ticket("Ivo").stage .. "/" .. ticket("Olga").stage, "done/payment/done")
leave("Hana") leave("Ivo") leave("Olga")
advance(130)

step("Five in the group, two cities: the paid Ironforge customer goes before the unpaid Stormwind three")
trade("LF portal to SW", "Pia") trade("LF portal to SW", "Quin") trade("LF portal to SW", "Rob")
trade("LF portal to IF", "Sam")
join("Pia") join("Quin") join("Rob") join("Sam")
local plan = BFF.Desk.NextActions(4)
for i, a in ipairs(plan) do print("  " .. i .. ". " .. a.kind .. "  " .. a.text) end
check("ironforge first", plan[1].spell, "Portal: Ironforge")
check("then collecting", plan[2].kind .. "/" .. plan[2].ticket.short, "trade/Pia")
BFF.Bar.Refresh()
check("second row trades", BFFActionButton2.attrs.type, nil)
check("first row casts", BFFActionButton.attrs.spell, "Portal: Ironforge")
db.msgOn.openingParty = true
fire("UNIT_SPELLCAST_START", "player", "x", 11416)
advance(1)
check("opening line said", sentChat[#sentChat].text, locale == "frFR" and "j'ouvre le portail pour Forgefer" or "opening portal to Ironforge")
db.msgOn.openingParty = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 11416)
advance(2)
check("sam served, owes (pay after)", ticket("Sam").stage, "payment")
BFF.Desk.OpenAnyway("SW")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
advance(2)
leave("Pia") leave("Quin") leave("Rob") leave("Sam")
advance(130)

step("Tess invited me and asks in party chat: no whisper, no invite")
local i0, c0 = #invites, #sentChat
join("Tess")
fire("CHAT_MSG_PARTY", "sw pls", "Tess-Market") advance(2)
check("order taken", ticket("Tess").lines[1].item, "SW")
check("not invited", #invites, i0)
for i = c0 + 1, #sentChat do check("nothing whispered", sentChat[i].kind ~= "WHISPER", true) end
leave("Tess")
advance(130)

step("Not the group leader: the leader is asked to invite, by itself or by a click")
do
	local lead, i1 = UnitIsGroupLeader, #invites
	UnitIsGroupLeader = function() return false end
	join("Xan") -- someone else's group
	BFF.db.suggest = false
	trade("LF portal to SW", "Yul")
	check("switched off: nothing on its own when not the leader", #invites, i1)
	BFF.db.suggest = nil
	local c1 = #sentChat
	trade("LF portal to SW", "Yves") advance(3)
	check("the leader is asked", invites[#invites] .. " " .. (#invites - i1), "Yves-Market 1")
	check("nothing is whispered to them yet", #sentChat - c1, 0)
	trade("LF portal to SW pls", "Yves") advance(3)
	check("asked once", #invites - i1, 1)
	join("Yves") advance(3)
	check("in the group: the price is said there", sentChat[#sentChat].kind, "PARTY")
	leave("Yves") BFF.Desk.Dismiss(ticket("Yves"))
	-- their group is full: nobody is asked, nobody is told to wait
	for _, w in ipairs({ "Fa", "Fb", "Fc" }) do join(w) end
	i1, c1 = #invites, #sentChat
	trade("LF portal to SW", "Yara") advance(3)
	check("their group is full: nothing", (#invites - i1) .. " " .. (#sentChat - c1), "0 0")
	BFF.Desk.Dismiss(ticket("Yara"))
	for _, w in ipairs({ "Fa", "Fb", "Fc" }) do leave(w) end
	local said, add = {}, DEFAULT_CHAT_FRAME.AddMessage
	DEFAULT_CHAT_FRAME.AddMessage = function(_, m) said[#said + 1] = m end
	BFF.Desk.Accept(ticket("Yul"), true)
	check("a click sends it (the game makes it a suggestion)", invites[#invites], "Yul-Market")
	check("and says it asked the leader", (said[#said] or ""):find(locale == "frFR" and "chef de groupe" or "group leader", 1, true) ~= nil, true)
	BFF.Group.InviteClicked("Zia-Market")
	check("the chat window's own Invite too", invites[#invites], "Zia-Market")
	DEFAULT_CHAT_FRAME.AddMessage = add
	UnitIsGroupLeader = lead
	BFF.Desk.Dismiss(ticket("Yul"))
	leave("Xan")
	advance(130)
end

step("Uma: whisper on invite switched off")
db.msgOff.invite = true
c0 = #sentChat
trade("LF portal to SW", "Uma")
check("invited", invites[#invites], "Uma-Market")
check("without a whisper", #sentChat, c0)
join("Uma")
check("price said in party once they join", sentChat[#sentChat].kind, "PARTY")
db.msgOff.invite = nil
leave("Uma")
advance(130)

step("Configurable removal delay, and leaving when someone else leads")
db.kickDelay = 20
trade("LF portal to SW", "Wim") join("Wim")
openTrade("Wim") completeTrade("Wim", 2000)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059) advance(2)
check("served", ticket("Wim").stage, "done")
advance(10)
check("not yet", #BFF.Desk.KickDue(), 0)
advance(12)
check("due after 20s", #BFF.Desk.KickDue(), 1)
local lead = UnitIsGroupLeader
UnitIsGroupLeader = function() return false end
check("cannot remove when not leader", #BFF.Desk.KickDue(), 0)
local last = BFF.Desk.NextActions(9)
check("offers to leave", last[#last].kind == "leave" or last[1].kind == "leave", true)
UnitIsGroupLeader = lead
db.kickDelay = 45
leave("Wim")
advance(130)

step("Runes run low; a low-level customer gets a rank they can use")
runes = 2
BFF.Bar.Refresh()
check("gauge on the bar", (BFFBar.gauge.text or ""):find("2", 1, true) ~= nil, true)
runes = 10
local oldLevel = UnitLevel
UnitLevel = function(unit) return unit == "player" and 43 or 3 end
trade("LF mage for 1 stack water pls", "Zed") join("Zed")
local za = BFF.Desk.NextAction()
print("  next: " .. tostring(za.spell) .. " | " .. za.text)
check("rank 1 by spell id for a level 3", za.spell, 5504)
UnitLevel = oldLevel
leave("Zed")
advance(700)

step("Kim: Stormwind, then changes to Ironforge")
local n0 = #sentChat
trade("LF portal to SW", "Kim")
trade("actually port to IF pls", "Kim")
check("one order, not two", #ticket("Kim").lines, 1)
check("now Ironforge", ticket("Kim").lines[1].item, "IF")
check("one whisper only", #sentChat - n0, 1)
join("Kim")
whisper("sorry, sw after all", "Kim")
check("back to Stormwind", ticket("Kim").lines[1].item, "SW")
check("still one whisper", #sentChat - n0, 1)
leave("Kim")

step("Conversation window")
whisper("hi are you still selling?", "Kim")
check("unread", BFF.Chats.Unread("kim") > 0, true)
BFFDB.ui.chatWindows = "tabs"
BFF.ChatWindows.Open("Kim-Market")
check("read on open", BFF.Chats.Unread("kim"), 0)
fire("CHAT_MSG_WHISPER_INFORM", "yes, come over", "Kim-Market")
check("both directions logged", BFF.Chats.Lines("kim")[#BFF.Chats.Lines("kim")].mine, true)
local shown = ""
for _, b in ipairs(BFFChat.bubbles or {}) do if b.shown ~= false then shown = shown .. (b.body.text or "") .. "\n" end end
check("their line shown", shown:find("still selling", 1, true) ~= nil, true)
check("my line shown", shown:find("yes, come over", 1, true) ~= nil, true)
whisper("ok coming", "Kim")
BFF.ChatWindows.Open("Anna-Market")
BFF.ChatWindows.Open("Kim-Market")

step("Customer tags")
BFF.Customers.SetTag("lena", "Lena", "free", true)
trade("LF portal to SW", "Lena")
join("Lena")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
advance(2)
check("free customer owes nothing", ticket("Lena").stage, "done")
leave("Lena")
advance(70) -- that portal has closed
BFF.Customers.SetTag("mo", "Mo", "payFirst", true)
trade("LF portal to SW", "Mo")
join("Mo")
check("tagged pays first", ticket("Mo").waitingFor, "payment")
leave("Mo")
BFF.Customers.Block("nox", "Nox", true)
trade("LF portal to SW", "Nox")
check("blocked is never listed", ticket("Nox"), nil)
BFF.Customers.Block("nox", "Nox", false)

step("Two-word names: one conversation however the name is written")
fire("CHAT_MSG_WHISPER", "port to sw pls", "Vera Stone") advance(2)
check("ticket under the full name", ticket("Vera Stone") ~= nil, true)
fire("CHAT_MSG_WHISPER_INFORM", "on my way", "Vera") advance(1)
fire("CHAT_MSG_PARTY", "thanks!", "Vera Stone-Market") advance(1)
check("three lines in one conversation", #BFF.Chats.Lines("Vera Stone"), 3)
BFF.ChatWindows.Open("vera")
check("opened by first name finds it", BFFChat.key, "vera stone")
check("the order is a row, a single thing too", BFFChat.rows[1].shown and (BFFChat.rows[1].label.text or ""):find(locale == "frFR" and "Hurlevent" or "Stormwind", 1, true) ~= nil, true)
advance(700)

step("Sort drop-down")
SlashCmdList.BFF("")
BFF.UI.ShowPage("customers")
for _, f in ipairs(frames) do
	if rawget(f, "Update") and f.scripts.OnClick then f.scripts.OnClick(f) end -- open the list
end
check("list open", BFFMenu.shown, true)
BFF.UI.CloseMenu()
db.ui.custSort = "paid"
BFF.UI.Refresh()
SlashCmdList.BFF("")

step("My own party lines are kept in the customer's conversation")
trade("LF portal to SW", "Yan") join("Yan")
fire("CHAT_MSG_PARTY_LEADER", "one sec, grabbing runes", "Testmagus-Market") advance(1)
local yl = BFF.Chats.Lines("Yan-Market")
check("logged as mine, in group", yl[#yl].mine and yl[#yl].where == "p" and yl[#yl].text, "one sec, grabbing runes")
-- two in the group: a line that names one goes to that one; an answer to the only one who spoke goes to them;
-- anything else to both, as said to the group; never to someone who is not in the group
trade("LF portal to SW", "Zed") join("Zed")
advance(5)
local function last(name) local l = BFF.Chats.Lines(name) return l[#l] or {} end
fire("CHAT_MSG_PARTY_LEADER", "zed trade me pls", "Testmagus-Market") advance(1)
check("named: theirs", last("Zed-Market").text == "zed trade me pls" and last("Zed-Market").where, "p")
check("named: not the other's", last("Yan-Market").text ~= "zed trade me pls", true)
fire("CHAT_MSG_PARTY", "where are you?", "Yan-Market") advance(1)
fire("CHAT_MSG_PARTY_LEADER", "next to the bank", "Testmagus-Market") advance(1)
check("an answer to the one who spoke", last("Yan-Market").text == "next to the bank" and last("Yan-Market").where, "p")
check("not to the other", last("Zed-Market").text ~= "next to the bank", true)
advance(90)
fire("CHAT_MSG_PARTY_LEADER", "portal up in a sec", "Testmagus-Market") advance(1)
check("nobody named, nobody spoke: both, to the group", (last("Yan-Market").where or "") .. (last("Zed-Market").where or ""), "gg")
local said0 = #sentChat
BFF.Desk.OnTrade("Yan-Market", 2000, {})
BFF.Desk.OnTrade("Zed-Market", 2000, {})
for _ = 1, 10 do advance(1) end -- the thank yous wait a moment and the lines go out one at a time
local thanks = {}
for i = said0 + 1, #sentChat do if sentChat[i].kind == "PARTY" then thanks[#thanks + 1] = sentChat[i].text end end
local ty = "thank you!" -- both wrote in English
check("two pay within seconds: both thanked, each by name", table.concat(thanks, " / "), "Yan: " .. ty .. " / Zed: " .. ty)
-- the game echoes our own party lines back to us: that is when they are filed
for _, text in ipairs(thanks) do fire("CHAT_MSG_PARTY_LEADER", text, "Testmagus-Market") end
advance(1)
check("each thank you in its own conversation", (last("Yan-Market").text or "") .. " | " .. (last("Zed-Market").text or ""), "Yan: " .. ty .. " | Zed: " .. ty)
advance(90)
BFF.Chats.Quick("Zed-Market", "omw")
for _ = 1, 3 do advance(1) end
check("a quick reply from Zed's window goes out in party", sentChat[#sentChat].kind .. " " .. sentChat[#sentChat].text, "PARTY omw")
fire("CHAT_MSG_PARTY_LEADER", "omw", "Testmagus-Market") advance(1)
check("and is filed under Zed only, no name needed", tostring(last("Zed-Market").text == "omw" and last("Zed-Market").where) .. " " .. tostring(last("Yan-Market").text == "omw"), "p false")
leave("Zed")
fire("CHAT_MSG_PARTY_LEADER", "bye all", "Testmagus-Market") advance(1)
check("not in the group: not in their conversation", last("Zed-Market").text ~= "bye all", true)
leave("Yan")
advance(130)

step("Mage guide: ranks, collectibles and the link box")
SlashCmdList.BFF("")
BFF.UI.ShowPage("mageguide")
local guide = 0
for _, f in ipairs(frames) do
	if rawget(f, "entry") and f.scripts.OnMouseUp then
		guide = guide + 1
		if f.entry.name == "Polymorph: Turtle" then f.scripts.OnMouseUp(f) end
	end
end
check("rows built", guide >= 30, true)
check("link shown", BFFLinkBox.edit.text, "https://www.wowhead.com/forever/item=22739")
SlashCmdList.BFF("")

step("A customer has a card before paying, and can be managed from the chat window")
trade("LF portal to SW", "Abel")
check("card on first contact", db.customers.abel ~= nil and db.customers.abel.visits, 0)
BFF.ChatWindows.Open("Abel-Market")
check("chat offers serve next", BFFChat.acts[1].text, locale == "frFR" and "Servir ensuite" or "Serve next")
BFFChat.acts[3].scripts.OnClick(BFFChat.acts[3]) -- Dismiss
check("dismissed from the chat window", ticket("Abel") == nil or ticket("Abel").stage == "done", true)

step("Data: limits and deletion")
local c1 = BFF.Data.Counts()
print(("  stored: %d customers (%d never bought), %d payments"):format(c1.cards, c1.strangers, c1.payments))
db.customers.ghost = { name = "Ghost", visits = 0, paid = 0, tips = 0, seenAt = time() - 20 * 86400 }
db.customers.keeper = { name = "Keeper", visits = 0, paid = 0, tips = 0, note = "friend", seenAt = time() - 200 * 86400 }
db.days["2020-01-01"] = { gold = 5 }
BFF.Data.Trim()
check("old stranger trimmed", db.customers.ghost, nil)
check("noted contact kept", db.customers.keeper ~= nil, true)
check("old day trimmed", db.days["2020-01-01"], nil)
BFF.Data.DeleteCustomer("anna")
check("one customer deleted", db.customers.anna, nil)
for _, e in ipairs(db.ledger) do check("their payments too", e.key ~= "anna", true) end
check("strangers deleted", BFF.Data.DeleteStrangers() >= 0 and BFF.Data.Counts().strangers, 0)
for i = 1, 60 do fire("CHAT_MSG_WHISPER", "hello", "Stranger" .. i) end
local convs = 0 for _ in pairs(BFF.Chats.log) do convs = convs + 1 end
check("conversations capped", convs <= 40, true)
advance(5)

step("Away from keyboard: listed, nothing sent")
afk = true
local s0, i0 = #sentChat, #invites
trade("LF portal to SW", "Bea")
check("listed", ticket("Bea").stage, "lead")
check("no whisper, no invite while away", (#sentChat - s0) + (#invites - i0), 0)
afk = false
BFF.Desk.Dismiss(ticket("Bea"))
check("minimap button built", BFFMinimapButton ~= nil, true)

step("Enchanting: asked by effect, picked from the list, traded")
check("module on", BFF.Enchanting ~= nil and BFF.Enchanting.usable(), true)
do
	local n, replies = #invites, #sentChat
	local book = "|cffffd000|Htrade:Player-6940-0ABCDEF0:7411:333|h[Enchanting]|h|r"
	local recipe = "|cffffd000|Henchant:20034|h[Enchant Weapon - Crusader]|h|r"
	for _, link in ipairs({ book, recipe }) do
		trade("Free " .. link .. " tips what you want", "Rival")
		check("the enchanter advertising in Trade stays off the Desk", ticket("Rival"), nil)
	end
	check("no invitation to the advertiser", #invites, n)
	check("no whisper to the advertiser", #sentChat, replies)
end
trade("LF enchanter 4% speed boots", "Edda")
local ed = ticket("Edda")
check("read by effect", ed and ed.lines[1] and ed.lines[1].item, "boots:speed:+4")
print("  line: " .. tostring(ed and ed.lines[1] and ed.lines[1].item) .. "  state " .. tostring(ed and ed.lines[1] and ed.lines[1].state))
trade("LF enchanter pls", "Finn")
local fi = ticket("Finn")
check("no enchant named", fi and fi.lines[1] and fi.lines[1].item, nil)
BFF.ChatWindows.Open("Finn-Market")
local plus
for _, b in ipairs(BFFChat.acts) do if b.text == (locale == "frFR" and "+ Enchant." or "+ Enchant") and b.shown ~= false then plus = b end end
check("chat window offers the picker", plus ~= nil, true)
plus.scripts.OnClick(plus)
BFFPicker.search:SetText("crus")
BFFPicker.search.scripts.OnTextChanged(BFFPicker.search)
check("search finds crusader", BFFPicker.list[1] and BFFPicker.list[1].key, "weapon:crusader:")
BFF.Picker.Pick(BFFPicker.list[1])
check("the pick answers the open line", #fi.lines == 1 and fi.lines[1].item, "weapon:crusader:")
BFF.Picker.Pick(BFF.Enchanting.Search("7 str bracer", 1)[1])
check("a second enchant is a second line", #fi.lines, 2)
-- each enchant of the list in the conversation window has a button that sends its recipe link to the customer
GetSpellLink = function(id) return "|cffffd000|Henchant:" .. id .. "|h[Enchant " .. id .. "]|h|r" end
BFF.ChatWindows.Open("Finn-Market")
check("the list shows a send-recipe button per enchant", tostring(BFFChatRow1.link.shown) .. " " .. tostring(BFFChatRow2.link.shown), "true true")
local before = #sentChat
BFFChatRow2.link.scripts.OnClick(BFFChatRow2.link)
check("a click sends that recipe's link to the customer", #sentChat == before + 1 and sentChat[#sentChat].text, BFFChatRow2.link.link)
check("it is the recipe link", (BFFChatRow2.link.link or ""):find("|Henchant:", 1, true) ~= nil, true)
BFF.Desk.RemoveLine(fi, fi.lines[2])
check("removed again", #fi.lines, 1)
BFF.ChatWindows.Open("Finn-Market")
check("one enchant: the button is on its row", BFFChatRow1.link.shown, true)
GetSpellLink = nil
BFF.ChatWindows.Open("Finn-Market")
check("no link to give: no button", BFFChatRow1.link.shown, false)
trade("LF enchanter crusader + 7 str bracer, boots 4% speed", "Gil")
check("three enchants from one message", ticket("Gil") and #ticket("Gil").lines, 3)
BFF.Desk.Dismiss(ticket("Gil"))
SlashCmdList.BFF("")
BFF.UI.ShowPage("enchanting")
local erows = 0
for _, f in ipairs(frames) do if rawget(f, "recipe") and rawget(f, "star") and f.shown ~= false then erows = erows + 1 end end
check("enchanting tab lists the book", erows, 5)
SlashCmdList.BFF("")
-- the Enchanting tab as a desk: own fee per enchant, not-offered, counters
BFFEnchantCharDB.fee["weapon:crusader:"] = 50000
trade("LF enchanter crusader", "Hal")
local hal = ticket("Hal")
check("own fee is what is due", BFF.Desk.Required(hal), 50000)
check("request counted", (BFFEnchantCharDB.asked["weapon:crusader:"] or 0) >= 1, true)
check("order listed on the tab", #BFF.Enchanting.OpenOrders() >= 1, true)
BFFEnchantCharDB.fee["weapon:crusader:"] = nil
BFFEnchantCharDB.off["bracer:strength:greater"] = true
trade("LF enchanter 7 str bracer", "Ida")
check("not offered is not served", ticket("Ida") and #BFF.Desk.Open(ticket("Ida")), 0)
BFFEnchantCharDB.off["bracer:strength:greater"] = nil
trade("LF enchanter 12 crit gloves", "Jo")
local missedAny = false
for _ in pairs(BFFEnchantCharDB.missed) do missedAny = true end
check("request for an unknown enchant remembered", missedAny, true)
SlashCmdList.BFF("") BFF.UI.ShowPage("enchanting") SlashCmdList.BFF("")
for _, n in ipairs({ "Hal", "Ida", "Jo" }) do if ticket(n) then BFF.Desk.Dismiss(ticket(n)) end end
BFF.Desk.Dismiss(fi) BFF.Desk.Dismiss(ed)
advance(3)

step("Pop-up for a new request, queue order by hand, a payment taken back")
trade("LF portal to SW", "Hugo")
check("no pop-up when the addon invites by itself", BFFAlert == nil or BFFAlert.ticket ~= ticket("Hugo"), true)
local autoWas = db.auto
db.auto = 1
trade("LF portal to SW", "Hedy")
check("pop-up shown when it is my call", BFFAlert ~= nil and BFFAlert.ticket == ticket("Hedy"), true)
BFF.Desk.Dismiss(ticket("Hedy"))
db.auto = autoWas
trade("LF portal to IF", "Ines")
local qd = BFF.Desk.Queue()
local last = qd[#qd]
BFF.Desk.Move(last, -1)
check("moved up one", BFF.Desk.Queue()[#qd - 1], last)
BFF.Desk.Dismiss(ticket("Hugo")) BFF.Desk.Dismiss(ticket("Ines"))
if #db.ledger > 0 then
	local n, key, copper = #db.ledger, db.ledger[1].key, db.ledger[1].copper
	local before = db.customers[key] and db.customers[key].paid or 0
	BFF.Customers.RemovePayment(1)
	check("payment removed", #db.ledger, n - 1)
	if db.customers[key] then check("card total lowered", db.customers[key].paid, math.max(0, before - copper)) end
end
advance(3)

step("Work style: from chats or from the Desk")
check("asked once at first run", BFFWelcome ~= nil, true)
BFFWelcome.chat.scripts.OnClick(BFFWelcome.chat)
check("choice saved", db.ui.style, "chat")
BFFChat:Hide()
trade("LF portal to SW", "Kai")
check("conversation opened on invite", BFFChat.shown ~= false and BFFChat.key ~= nil, true)
local kaiKey = BFFChat.key
trade("LF portal to IF", "Lea")
check("second customer is a tab, the first stays in front", BFFChat.key, kaiKey)
db.ui.style = "desk"
BFFChat:Hide()
trade("LF portal to SW", "Moe")
check("desk style opens nothing", BFFChat.shown, false)
for _, n in ipairs({ "Kai", "Lea", "Moe" }) do if ticket(n) then BFF.Desk.Dismiss(ticket(n)) end end
advance(3)

step("Bar sizes, hidden with the shop closed; chat tab closes when they leave")
check("pill when idle, full otherwise", BFF.Bar.Mode(), BFF.Desk.NextActions(1)[1].kind == "idle" and "mini" or "full")
db.ui.barIdleMini = false
BFF.Bar.Apply()
check("full size when asked", BFF.Bar.Mode(), "full")
db.ui.barSize = "small"
BFF.Bar.Apply()
check("small size", BFF.Bar.Mode(), "small")
db.ui.barSize, db.ui.barIdleMini = nil, nil
BFF.Desk.SetOpen(false)
check("bar gone with the shop closed", BFFBar.shown, false)
db.ui.barWhenClosed = true
BFF.Bar.Apply()
check("unless it should stay", BFFBar.shown ~= false, true)
db.ui.barWhenClosed = nil
BFF.Desk.SetOpen(true)
check("back when the shop opens", BFFBar.shown ~= false, true)

step("A portal still open covers a late joiner; whoever misses it gets it again, unpaid twice")
advance(120)
local near = {}
function UnitIsVisible(unit) return near[UnitName(unit)] and true or false end
trade("LF portal to SW", "Nora")
join("Nora") near.Nora = true near["Nora-Market"] = true
advance(2)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
advance(2)
trade("LF portal to SW", "Otto")
join("Otto") near.Otto = true near["Otto-Market"] = true
advance(2)
local otto = ticket("Otto")
check("late joiner is covered by the open portal", otto.lines[1].done, true)
check("no second cast asked", BFF.Desk.NextAction().spell ~= "Portal: Stormwind", true)
near.Nora, near["Nora-Market"] = nil, nil -- Nora went through; Otto is still standing there
advance(70) BFF.Desk.Sweep()
check("Otto missed it: his portal is open again", otto.lines[1].done ~= true and otto.lines[1].missed, true)
check("the cast is asked again", BFF.Desk.NextAction().spell, "Portal: Stormwind")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 10059)
near.Otto, near["Otto-Market"] = nil, nil
advance(70) BFF.Desk.Sweep()
check("served by the second portal", otto.lines[1].done, true)
check("charged once", BFF.Desk.Required(otto), 2000)
leave("Nora") leave("Otto")
UnitIsVisible = nil
advance(400)

step("Separate chat windows with the place in the queue and the next action; adverts per topic")
advance(400)
db.ui.chatWindows, db.ui.style = "separate", "chat"
db.ui.chatOpen, db.ui.chatOrder, db.ui.chatLarge = "all", "turn", true -- (the other ways: a step of their own at the end)
BFF.ChatWindows.Reset()
trade("LF portal to SW", "Pia")
trade("LF portal to IF", "Quin")
join("Pia") join("Quin")
advance(2)
local open = BFF.ChatWindows.Windows()
check("a window each", #open, 2)
check("two different windows", open[1] ~= open[2], true)
local pw = open[1].short == "Pia" and open[1] or open[2]
check("place in the queue shown", (pw.title.text or ""):find("1.", 1, true) ~= nil, true)
whisper("omw to you", "Pia Stone")
BFF.ChatWindows.Add("Pia Stone") BFF.ChatWindows.Add("Pia-Market") BFF.ChatWindows.Open("Pia")
check("a new message or another spelling reuses their window", #BFF.ChatWindows.Windows(), 2)
whisper("and 2 water pls", "Pia")
advance(1)
check("the whole order is listed as rows", pw.rows[1].shown ~= false and (pw.rows[1].label.text or "") ~= "" and pw.rows[2].shown ~= false, true)
do
	local found
	for _, row in ipairs(pw.rows) do
		if row.shown ~= false and (row.label.text or ""):find(locale == "frFR" and "Hurlevent" or "Stormwind", 1, true) then found = row end
	end
	check("the portal has its own row", found ~= nil, true)
	check("and clicking it casts that portal, not the first thing in line", found and found.action and found.action.kind, "spell")
end
local pa = BFF.Desk.ActionFor(ticket("Pia"))
check("their next action is on the window", pw.action ~= nil and pw.action == pa or (pw.action and pa and pw.action.text == pa.text), true)
check("button text", pw.next.text.text, pa.text)
local qa = BFF.Desk.ActionFor(ticket("Quin"))
check("the other customer has their own action", qa ~= nil and qa.ticket.short, "Quin")
BFF.Desk.Dismiss(ticket("Pia")) BFF.Desk.Dismiss(ticket("Quin"))
leave("Pia") leave("Quin")
db.ui.style, db.ui.chatWindows = "desk", "tabs"
BFF.ChatWindows.Reset()
local A = BFF.Advert
db.ads = {}
A.Add("WTS {offer}", "trade").module = "mage"
A.Add("enchants: {offer}", "trade").module = "enchanting"
local mageOnly = A.Text(nil, "x {offer}", "mage")
local both = A.Text(nil, "x {offer}")
check("an advert about one thing is shorter than about all", mageOnly ~= nil and #mageOnly < #both, true)
A.SetOn(1, false)
local _, nextAd = A.Next()
check("a switched-off advert is passed over", nextAd and nextAd.module, "enchanting")
A.SetOn(2, false)
check("nothing sent when all are off", A.Text(), nil)
db.ads = {}
advance(400)

step("A route names two cities: the last one is wanted; conversations are saved")
advance(400)
local M = MageNS
local function can(code) return code == "SW" or code == "IF" end
check("SW - DARN wants Darnassus", M.pickDest(BFF.Text.normalize("LF port SW - DARN"), false, nil, can), "DN")
check("SW to Darn", M.pickDest(BFF.Text.normalize("port sw to darn pls"), false, nil, can), "DN")
check("a choice still takes what we open", M.pickDest(BFF.Text.normalize("port to darn or sw"), false, nil, can), "SW")
check("the written order wins even in the city named last", M.pickDest(BFF.Text.normalize("lf port darn - sw"), false, "SW", can), "SW")
check("full name from what we know", (function() whisper("hi", "Zed Marlow") return BFF.FullName("Zed") end)(), "Zed Marlow")
BFF.ChatWindows.Reset()
BFF.UI.ShowPage("messages")
check("texts open in their own window", BFFTexts ~= nil and BFFTexts.shown ~= false, true)
BFFTexts:Hide()
db.missCharge = true
for _ = 1, 3 do BFF.Chats.Send("Zed Marlow", "brt, 1 min") end
check("a line typed three times is offered as a quick reply", (BFF.Chats.Suggestions(locale == "frFR" and "fr" or "en", 3)[1] or {}).text, "brt, 1 min")
BFF.Texts.Open() BFFTexts:Hide()
check("from stays an origin", M.pickDest(BFF.Text.normalize("port from sw to if"), false, nil, can), "IF")
local invitesBefore = #invites
trade("LF port SW - DARN", "Rolf")
check("no invite for a city I cannot open", #invites, invitesBefore)
if ticket("Rolf") then BFF.Desk.Dismiss(ticket("Rolf")) end
check("conversations live in the saved file", BFFDB.chatLog ~= nil and BFFDB.chatLog.log == BFF.Chats.log, true)
BFF.Chats.Keep(false)
check("switched off: nothing in the saved file", BFFDB.chatLog, nil)
BFF.Chats.Keep(true)

step("Simple adverts, the shop button")
advance(400)
local A = BFF.Advert
db.ads, db.ad.mode = {}, nil
check("simple by default", A.Mode(), "simple")
local everything = A.Text()
A.Simple().include.enchanting = false
check("unticked things leave the advert", A.Text() ~= nil and #A.Text() < #everything, true)
A.Simple().include.enchanting = nil
A.Simple().split = true
check("one advert per thing", #A.Ready() >= 2, true)
A.Simple().split = nil
db.ad.seeded = nil
BFF.ToggleWindow() BFF.UI.ShowPage("adverts") BFF.UI.Refresh()
check("the list starts with the standard advert, ready to edit", #A.List(), 1)
local AB = BFF.AdBuilder
check("the builder writes the words from the choices", AB.Compose({ open = "WTS", close = "/w me", book = true }), "WTS {offer} - {book} - /w me")
check("an advert of links only", AB.Compose({ open = "Selling", noOffer = true, items = { "[Sword]" }, close = "PST" }), "Selling [Sword] - PST")
local second = AB.New({ open = "Selling", close = "PST", items = {} })
check("a second advert", second ~= nil and second.text, "Selling {offer} - PST")
check("several adverts take turns", #A.Ready(), 2)
AB.page.sel = 2
check("an item is added to the advert being built", AB.AddItem("[Thorium Sword]") and second.text, "Selling {offer} - [Thorium Sword] - PST")
A.SetOn(2, false)
check("a resting advert is not sent", #A.Ready(), 1)
A.SetOn(2, true)
local firstTurn = A.Text()
db.ad.turn = 2
check("the second one reads differently", A.Text() ~= firstTurn, true)
db.ad.turn = 1
BFF.UI.Refresh()
BFF.ToggleWindow()
db.ads = {}
check("shop button is there", BFFShopButton ~= nil and BFFShopButton.shown ~= false, true)
local was = db.open
BFFShopButton.scripts.OnClick(BFFShopButton, "LeftButton")
check("one click flips the shop", db.open, not was)
BFFShopButton.scripts.OnClick(BFFShopButton, "LeftButton")
check("and back", db.open, was)

step("Closed shop and level 1 only show")
BFF.Desk.SetOpen(false)
local before = #sentChat
trade("LF port to SW", "Jon")
check("listed", ticket("Jon").stage, "lead")
check("nothing sent", #sentChat, before)
BFF.Desk.Accept(ticket("Jon"), true) -- the Invite button
check("button still invites", invites[#invites], "Jon-Market")
BFF.Desk.SetOpen(true)

step("Advert, window, tabs")
SlashCmdList.BFF("ad")
SlashCmdList.BFF("test need port to darn")
SlashCmdList.BFF("")
assert(BFFMainFrame.shown, "window should be open")
local titles = {}
for i = 1, 6 do local t = _G["BFFMainFrameTab" .. i] if t then titles[#titles + 1] = t.text t.scripts.OnClick(t) end end
print("  tabs: " .. table.concat(titles, ", "))
for _, f in ipairs(frames) do
	if f.scripts.OnSizeChanged then f.scripts.OnSizeChanged(f) end
	if f.scripts.OnEnter then f.scripts.OnEnter(f) end
end
check("setup shown first", db.setupDone, false)
SlashCmdList.BFF("reset")
SlashCmdList.BFF("")
BFF.Data.DeleteLedger()
check("ledger emptied", #db.ledger, 0)
BFF.Data.DeleteCustomers()
check("customers emptied", next(db.customers), nil)
-- Prices and the shop by place: a level in a major city and one outside it, and the shop that follows the city.
do
	local Pr, Place = BFF.Pricing, BFF.Place
	local map = 1453 -- Stormwind
	C_Map = C_Map or {}
	local wasMap, wasOpen, wasPlace = C_Map.GetBestMapForUnit, BFF.db.open, BFF.db.place
	C_Map.GetBestMapForUnit = function() return map end
	BFF.db.place = { inCity = "low", outside = "high" }
	check("in a city the low level applies", Pr.required({ mode = "fixed", amount = 2000 }), 1600)
	check("the wording follows", Pr.phrase({ mode = "fixed", amount = 2000 }, "en"), "16s")
	map = 1429 -- Elwynn Forest
	check("outside the high level applies", Pr.required({ mode = "fixed", amount = 2000 }), 2500)
	check("tips stay tips", Pr.required({ mode = "tips" }), 0)
	check("a price already told is not moved again", Pr.required({ mode = "fixed", amount = 2000, placed = true }), 2000)
	BFF.db.place.high = 50
	check("the percentage is the seller's", Pr.required({ mode = "fixed_tip", amount = 2000 }, 2), 6000)
	BFF.db.place = { openIn = true, closeOut = true }
	check("no level set: the price as typed", Pr.required({ mode = "fixed", amount = 2000 }), 2000)
	Place.was = nil
	map = 1453 Place.Check()
	BFF.Desk.SetOpen(false)
	Place.Check()
	check("closing by hand in a city is respected", BFF.db.open, false)
	map = 1429 Place.Check()
	map = 1455 Place.Check()
	check("walking into a city never opens the shop", BFF.db.open, false)
	local before = Place.reminded or 0
	advance(299)
	check("no reminder before five minutes", Place.reminded or 0, before)
	advance(2)
	check("closed in a city for five minutes: one quiet reminder", Place.reminded, before + 1)
	advance(900)
	check("only once per stay", Place.reminded, before + 1)
	BFF.Desk.SetOpen(true)
	map = 1429 Place.Check()
	map = 1455 Place.Check()
	advance(10)
	check("a teleport from city to city leaves the shop open", BFF.db.open, true)
	map = 1429 Place.Check()
	check("leaving: not closed during the first seconds", BFF.db.open, true)
	advance(7)
	check("leaving the city closes it", BFF.db.open, false)
	map = 1453 Place.Check()
	BFF.Desk.SetOpen(true)
	advance(400)
	check("opened in time: no reminder", Place.reminded, before + 1)
	map = 1429 Place.Check()
	advance(7)
	BFF.db.place = {}
	map = 1453 Place.Check()
	check("unticked: the shop is left alone", BFF.db.open, false)
	C_Map.GetBestMapForUnit, BFF.db.place, Place.was = wasMap, wasPlace, nil
	BFF.Desk.SetOpen(wasOpen)
end


step("One choice per service for requests heard in public chat")
do
	local D = BFF.Desk
	local function j(...) local o = {} for i = 1, select("#", ...) do o[i] = tostring((select(i, ...))) end return table.concat(o, ",") end
	local function fresh(who) local t = ticket(who) if t then D.Dismiss(t) end end
	local function heard(msg, who) local i0 = #invites trade(msg, who) return #invites - i0, ticket(who) end
	-- a portal with no city: unclear
	D.SetApproach("portal", "whisper")
	local n, t = heard("LF mage for a portal pls", "Vera")
	check("whisper only: not invited", n, 0)
	check("whisper only: asked, and only listed", j(t.whispered, t.stage), j(true, "lead"))
	n = heard("LF mage for a portal pls", "Vera")
	check("whisper only: asking again changes nothing", j(n, ticket("Vera").stage), j(0, "lead"))
	n, t = heard("portal to SW pls", "Vera")
	check("whisper only: naming the city gets them invited", j(n, t.stage), j(1, "coming"))
	n, t = heard("WTB portal to stormwind", "Wim")
	check("whisper only: a clear request is invited and whispered", j(n, t.whispered, t.stage), j(1, true, "coming"))
	D.SetApproach("portal", "invite")
	n, t = heard("LF mage for a portal pls", "Xena")
	check("invite only: invited, no whisper", j(n, t.whispered), j(1, nil))
	D.SetApproach("portal", "nothing")
	n, t = heard("LF mage for a portal pls", "Yuri")
	check("do nothing: listed only", j(n, t.whispered, t.stage), j(0, nil, "lead"))
	local i0 = #invites
	whisper("can i get a portal?", "Ylva")
	check("do nothing: a whisper to us is still answered", #invites - i0, 1)
	D.SetApproach("portal", "both")
	-- water is always clear: the choice is for every public request
	D.SetApproach("water", "nothing")
	n, t = heard("LF mage 2 stacks water", "Zora")
	check("water, do nothing: listed only", j(n, t.stage), j(0, "lead"))
	D.SetApproach("water", "both")
	for _, who in ipairs({ "Vera", "Wim", "Xena", "Yuri", "Ylva", "Zora" }) do fresh(who) end

	step("A declined invitation: nothing on our own for two minutes")
	ERR_DECLINE_GROUP_S = "%s declines your group invitation."
	n, t = heard("WTB portal to stormwind", "Dina")
	check("invited", j(n, t.stage), j(1, "coming"))
	fire("CHAT_MSG_SYSTEM", "Dina-Market declines your group invitation.")
	check("declined: back to a listed request", ticket("Dina").stage, "lead")
	advance(30)
	n = heard("WTB portal to stormwind", "Dina")
	check("declined: not invited again half a minute later", n, 0)
	advance(130)
	n = heard("WTB portal to stormwind", "Dina")
	check("declined: invited again after two minutes", n, 1)
	fresh("Dina")
	BFF.db.declineQuiet = 600
	n = heard("WTB portal to stormwind", "Finn")
	fire("CHAT_MSG_SYSTEM", "Finn-Market declines your group invitation.")
	advance(300)
	check("declined, pause set to ten minutes: still quiet after five", heard("WTB portal to stormwind", "Finn"), 0)
	BFF.db.declineQuiet = 0
	check("declined, no pause: invited at once", heard("WTB portal to stormwind", "Finn"), 1)
	BFF.db.declineQuiet = nil
	fresh("Finn")

	step("In another group: the order stays, and Invite comes back")
	ERR_ALREADY_IN_GROUP_S = "%s is already in a group."
	n, t = heard("WTB portal to stormwind", "Hana")
	fire("CHAT_MSG_SYSTEM", "Hana-Market is already in a group.")
	t = ticket("Hana")
	check("still taken, marked", j(t.stage, t.otherGroup ~= nil, D.NotInGroup(t)), j("coming", true, true))
	check("the Desk and the chat window say so", (BFF.UI.StageText(t)), BFF.L["In another group"])
	local i0, s0 = #invites, #sentChat
	check("Invite again", D.Reinvite(t), true)
	check("invited, nothing whispered", j(#invites - i0, invites[#invites], #sentChat - s0, t.otherGroup), j(1, "Hana-Market", 0, nil))
	check("an invitation waiting: no Invite button", D.NotInGroup(t), false)
	advance(125)
	check("the invitation ran out: Invite again", D.NotInGroup(t), true)
	fresh("Hana")

	step("Whispered, never came, asks again: not whispered twice")
	n = heard("WTB portal to stormwind", "Gwen")
	check("first time: invited", n, 1)
	fresh("Gwen") -- their request is gone (dismissed, or it ran out)
	advance(30)
	n, t = heard("WTB portal to stormwind", "Gwen")
	check("half a minute later: listed only", j(n, t.whispered, t.stage), j(0, nil, "lead"))
	advance(130)
	n, t = heard("WTB portal to stormwind", "Gwen")
	check("after the pause: invited and whispered", j(n, t.whispered), j(1, true))
	fresh("Gwen")

	step("A city written wrongly")
	n, t = heard("WTB stomwind portal", "Elsa")
	check("stomwind is Stormwind", j(n, t.lines[1].service, t.lines[1].item), j(1, "portal", "SW"))
	n, t = heard("WTB port to ogrimmar", "Egon")
	check("ogrimmar is Orgrimmar", t and t.lines[1].item, "OG")
	fresh("Elsa") fresh("Egon")
end

do
	step("Sellers helping sellers: referral out, referral in, shared demand")
	TEST_ZONE = "Ironforge"
	local N, D = BFF.Net, BFF.Desk
	local function j(...) local o = {} for i = 1, select("#", ...) do o[i] = tostring((select(i, ...))) end return table.concat(o, ",") end
	local function fresh(who) local t = ticket(who) if t then D.Dismiss(t) end end
	local sentNet = {}
	function GetChannelName(name) return name == "BFFnet" and 5 or 0 end
	C_ChatInfo = { SendAddonMessage = function(prefix, text, kind, target) sentNet[#sentNet + 1] = prefix .. "|" .. text .. "|" .. kind .. "|" .. tostring(target) end }
	local function net(text, who) fire("CHAT_MSG_ADDON", "BFF", text, "CHANNEL", who .. "-Market") end
	local function last() return sentNet[#sentNet] or "" end
	-- the last message of one kind we sent on the channel ("H": our hello)
	local function lastOf(kind)
		for i = #sentNet, 1, -1 do
			if sentNet[i]:find("|1^" .. kind .. "^", 1, true) or sentNet[i]:find("^BFF|1%^" .. kind .. "%^") then return sentNet[i] end
		end
		return ""
	end
	BFF.db.open = true
	advance(10)
	-- out: a whisper for a city we cannot open, another seller answers
	local before = #sentChat
	fire("CHAT_MSG_WHISPER", "port to darnassus pls", "Nora-Market")
	check("the plain sorry at once, and the other sellers are asked", j(last():match("^BFF|1%^Q%^%d+%^portal%^DN%^Ironforge|CHANNEL|5$") ~= nil, #sentChat - before), j(true, 1))
	local id = last():match("%^Q%^(%d+)%^")
	net("1^A^" .. id, "Mara")
	advance(5)
	check("the customer hears nothing more, and no seller is named", j(#sentChat - before, sentChat[#sentChat].text:find("Mara", 1, true) == nil), j(1, true))
	check("the seller's addon is told", last():match("^BFF|1%^R%^Mara%-Market%^Nora%-Market%^portal%^DN|") ~= nil, true)
	check("noted as sent", j(N.Referrals()[1].dir, N.Referrals()[1].seller, N.Referrals()[1].customer), j("out", "Mara-Market", "Nora-Market"))
	fresh("Nora")
	-- out: nobody answers
	before = #sentChat
	fire("CHAT_MSG_WHISPER", "port to darnassus pls", "Nils-Market")
	advance(5)
	check("no answer: the plain sorry, once, nothing passed on", j(#sentChat - before, last():find("^R^", 1, true) == nil), j(1, true))
	fresh("Nils")
	-- out: first "LF enchanter", asked which one, and the answer is one we do not have
	do
		local wasApproach = BFF.db.approach
		BFF.db.approach = { enchant = "whisper" }
		local function asks() local n = 0 for _, m in ipairs(sentNet) do if m:find("|1^Q^", 1, true) then n = n + 1 end end return n end
		local function sentOut(who) for _, m in ipairs(sentNet) do if m:find("|1^R^", 1, true) and m:find(who .. "-Market", 1, true) then return true end end return false end
		local function inMissed(who) for _, m in ipairs(N.Missed()) do if m.customer == who .. "-Market" then return m end end end
		local q0, i0 = asks(), #invites
		trade("LF enchanter", "Nell") advance(3)
		check("asked which one, nobody else asked yet", asks() - q0, 0)
		fire("CHAT_MSG_WHISPER", "demonslaying", "Nell-Market")
		check("the answer is one we lack: listed for passing on by hand", inMissed("Nell") ~= nil, true)
		advance(5)
		check("but not given away by itself, nor invited", j(asks() - q0, sentOut("Nell"), #invites - i0), j(0, false, 0))
		fresh("Nell")
		-- public chat only: the other sellers see that themselves
		q0 = asks()
		trade("LF enchanter demonslaying", "Nico") advance(5)
		check("public chat is not passed on", asks() - q0, 0)
		fresh("Nico")
		-- switched off
		BFF.db.net = false
		fire("CHAT_MSG_WHISPER", "LF enchanter demonslaying", "Nora-Market") advance(5)
		check("switched off: nobody is asked", asks() - q0, 0)
		BFF.db.net, BFF.db.approach = nil, wasApproach
		fresh("Nora")
	end
	-- in: asked for something we can do, here
	local n = #sentNet
	net("1^Q^777^portal^SW^Ironforge", "Mara")
	advance(3)
	check("we can: answered", last(), "BFF|1^A^777|CHANNEL|5")
	n = #sentNet
	net("1^Q^778^portal^SW^Stormwind", "Mara")
	net("1^Q^779^portal^DN^Ironforge", "Mara")
	advance(3)
	check("another zone, or a city we cannot open: silent", #sentNet, n)
	net("1^R^Testmagus^Quirin-Market^portal^IF", "Mara")
	check("a referral for something we were not asked: ignored", ticket("Quirin"), nil)
	net("1^Q^780^portal^SW^Ironforge", "Mara")
	advance(3)
	net("1^R^Someone^Quirin-Market^portal^SW", "Mara")
	check("a referral for another seller: not ours", ticket("Quirin"), nil)
	net("1^R^Testmagus^Quirin-Market^portal^SW", "Mara")
	advance(2)
	local t = ticket("Quirin")
	check("the customer is on the Desk", j(t ~= nil, t and t.lines[1].service, t and t.lines[1].item), j(true, "portal", "SW"))
	check("noted as received", j(N.Referrals()[1].dir, N.Referrals()[1].seller), j("in", "Mara-Market"))
	check("the buyer is told who sent us", sentChat[#sentChat].text, locale == "frFR" and "salut Quirin, Mara m'a dit que tu cherches un portail pour Hurlevent - je t'invite, 20pa + pourboire si vous voulez"
		or "hey Quirin, Mara told me you need a portal to Stormwind - inviting you, 20s + tip if you like")
	fresh("Quirin")
	-- two-word names, as on Forever: the seller, the customer and "me" all carry both words
	net("1^Q^790^portal^SW^Ironforge", "Mara Stone")
	advance(3)
	fire("CHAT_MSG_ADDON", "BFF", "1^R^Testmagus Grey^Tessa Vale^portal^SW", "CHANNEL", "Mara Stone")
	advance(2)
	t = ticket("Tessa Vale")
	check("two-word customer from a two-word seller", j(t ~= nil, t and t.name, N.Referrals()[1].seller), j(true, "Tessa Vale", "Mara Stone"))
	fresh("Tessa Vale")
	before = #sentChat
	fire("CHAT_MSG_WHISPER", "port to darnassus pls", "Una Reed")
	fire("CHAT_MSG_ADDON", "BFF", "1^A^" .. last():match("%^Q%^(%d+)%^"), "CHANNEL", "Mara Stone")
	advance(5)
	check("both whole names are passed on", last():match("%^R%^Mara Stone%^Una Reed%^") ~= nil, true)
	fresh("Una Reed")
	net("1^R^Testmagus^Quentin-Market^portal^SW", "Mara")
	check("one question, one referral", ticket("Quentin"), nil)
	-- switched off: deaf and mute
	BFF.db.net = false
	n = #sentNet
	net("1^Q^781^portal^SW^Ironforge", "Mara")
	advance(3)
	check("off: no answer", #sentNet, n)
	BFF.db.net = nil
	-- shared demand: zones add up, sellers in one zone do not
	net("1^D^Stormwind^portal:IF=4,enchant:x=2", "Mara")
	net("1^D^Stormwind^portal:IF=3", "Milo")
	net("1^D^Darnassus^portal:IF=1", "Mona")
	net("1^D^Ironforge^portal:SW=9", "Mina")
	local list, online = N.Pooled(6)
	check("asked elsewhere", j(list[1].key, list[1].count, list[2].key, #list, online), j("portal:IF", 5, "enchant:x", 2, 5))
	N.recent = {}
	trade("WTB portal to stormwind", "Olaf")
	N.Tell()
	advance(3)
	check("our own count goes out without a name", last(), "BFF|1^D^Ironforge^portal:SW=1|CHANNEL|5")
	fresh("Olaf")

	-- the Network tab: who the other sellers are, our circle, favourites, a customer passed by hand, thanks
	local function whisperNet(text, who) fire("CHAT_MSG_ADDON", "BFF", text, "WHISPER", who) end
	local function lastWhisper()
		for i = #sentNet, 1, -1 do if sentNet[i]:find("|WHISPER|", 1, true) then return sentNet[i] end end
		return ""
	end
	net("1^H^Ironforge^portal,water^1^", "Mara")
	local s = N.Seller("Mara-Market")
	check("a hello: where, what they sell, shop open", j(s.zone, s.sells, s.open, s.tags), j("Ironforge", "portal,water", true, nil))
	check("an older addon's hello keeps what we knew", (function() net("1^H^Ironforge", "Mara") return j(s.sells, s.open) end)(), j("portal,water", true))
	check("customers passed each way are counted", j(s.sent, s.got), j(1, 1))
	N.JoinCircle("  IF Crafters ")
	advance(3)
	local tag = N.Tag()
	check("our hello carries a fingerprint of the circle, never its name",
		j(lastOf("H"):find("IF Crafters", 1, true) == nil, lastOf("H"):match("%^H%^Ironforge%^[^%^]*%^[01]%^(%x+)%^") == tag), j(true, true))
	advance(2) advance(2) -- one message a second or so on the channel: the second one waits its turn
	check("listed (the default): its name follows the hello, for the list of communities", lastOf("C"), "BFF|1^C^IF Crafters|CHANNEL|5")
	N.SetListed("IF Crafters", false)
	advance(2) advance(2)
	check("kept off the list: the name goes nowhere", j(lastOf("C"), N.Circles()[1].listed), j("BFF|1^C^|CHANNEL|5", false))
	N.SetListed("if crafters", true)
	advance(2) advance(2)
	check("listed again", lastOf("C"), "BFF|1^C^IF Crafters|CHANNEL|5")
	check("the same name typed another way is the same community", j(N.TagOf("if  crafters") == tag, N.JoinCircle("if  crafters")), j(true, false, "already"))
	net("1^H^Ironforge^enchant^1^" .. tag, "Zed")
	net("1^H^Ironforge^portal^1^0badc0de", "Kim")
	check("same fingerprint: in our circle", j(N.InCircle(N.Seller("Zed-Market")), N.InCircle(N.Seller("Kim-Market"))), j(true, false))
	check("who gets the customer: our circle first", N.Pick({ "Mara-Market", "Zed-Market" }), "Zed-Market")
	N.SetFavourite("Mara-Market", true)
	check("then a favourite, before a stranger who answered first", N.Pick({ "Kim-Market", "Mara-Market" }), "Mara-Market")
	N.SetBlocked("Zed-Market", true)
	check("never a blocked seller", N.Pick({ "Zed-Market" }), nil)
	N.SetBlocked("Zed-Market", false)
	BFF.db.netMine = true
	check("only my circle and favourites: a stranger gets nobody", N.Pick({ "Kim-Market" }), nil)
	BFF.db.netMine = nil
	check("anyone else: the first to answer", N.Pick({ "Kim-Market" }), "Kim-Market")
	-- passed to us by hand: believed from our circle only (and our favourites), and their addon is told
	whisperNet("1^R^Testmagus^Vera-Market^portal^SW", "Zed-Market")
	advance(2)
	t = ticket("Vera")
	check("by hand from our circle: on the Desk", j(t ~= nil, t and t.lines[1].item), j(true, "SW"))
	check("and their addon hears it was taken", lastWhisper(), "BFF|1^K^Vera-Market|WHISPER|Zed-Market")
	fresh("Vera")
	whisperNet("1^R^Testmagus^Walt-Market^portal^SW", "Kim-Market")
	advance(2)
	check("by hand from a stranger: refused", ticket("Walt"), nil)
	local vin
	for _, e in ipairs(N.Referrals()) do if e.dir == "in" and e.customer == "Vera-Market" then vin = e break end end
	check("a thank-you: one addon whisper to that seller", j(N.Thank(vin), lastWhisper()), j(true, "BFF|1^T^Vera-Market|WHISPER|Zed-Market"))
	check("thanked once", N.Thank(vin), false)
	-- a whisper we cannot serve: noted, and passed on by hand
	fire("CHAT_MSG_WHISPER", "port to darnassus pls", "Xan-Market")
	advance(5)
	local m = N.Missed()[1]
	check("noted as not served", j(m and m.customer, m and m.service, m and m.item, m and m.to), j("Xan-Market", "portal", "DN", "nil"))
	local cands = N.Candidates("portal")
	check("who could take it: online, sells it, favourites first", j(#cands, cands[1].name, cands[1].fav, cands[2].name), j(2, "Mara-Market", true, "Kim-Market"))
	N.ReferTo("Mara-Market", m)
	check("passed by hand: one addon whisper to that seller", lastWhisper(), "BFF|1^R^Mara-Market^Xan-Market^portal^DN|WHISPER|Mara-Market")
	check("noted", j(m.to, N.Referrals()[1].dir, N.Referrals()[1].direct), j("Mara-Market", "out", true))
	whisperNet("1^K^Xan-Market", "Mara-Market")
	advance(10)
	check("their addon took it", j(N.Referrals()[1].taken, N.Referrals()[1].lost), j(true, nil))
	whisperNet("1^T^Xan-Market", "Mara-Market")
	whisperNet("1^T^Xan-Market", "Mara-Market")
	check("their thanks, counted once", j(N.Referrals()[1].thankedBack, N.Seller("Mara-Market").thanksIn), j(true, 1))
	whisperNet("1^T^Nobody-Market", "Kim-Market")
	check("thanks for nothing we sent: ignored", N.Seller("Kim-Market").thanksIn, nil)
	N.ReferTo("Kim-Market", N.NoteMissed("Yul-Market", "portal", "DN"))
	advance(10)
	check("no word back: not taken", N.Referrals()[1].lost, true)
	-- the shop opens and closes: the others' lists say so
	advance(31)
	BFF.Desk.SetOpen(false)
	advance(2)
	check("closed: a hello says so", lastOf("H"):match("%^H%^Ironforge%^[^%^]*%^([01])%^") , "0")
	BFF.Desk.SetOpen(true)
	-- a community: members say their class, the customers they passed on this week and the thanks they got
	net("1^H^Ironforge^portal^1^" .. tag .. "^MAGE^4^2", "Zed")
	local zed = N.Seller("Zed-Market")
	check("a member's hello: class, helped this week, thanks", j(zed.class, N.HelpedBy(zed), zed.kudos), j("MAGE", 4, 2))
	check("an older addon's hello: nothing helped", N.HelpedBy(N.Seller("Kim-Market")), 0)
	local mem = N.Members()
	check("members: ourselves and who said our fingerprint", j(#mem, mem[1].me, mem[2] and mem[2].s.name), j(2, true, "Zed-Market"))
	check("our own hello says it too", lastOf("H"):match("%^H%^Ironforge%^[^%^]*%^[01]%^%x+%^(%u*)%^%d+%^%d+%^[01]|") ~= nil, true)
	net("1^H^Ironforge^portal^1^" .. tag .. "^PRIEST^0^0", "Kim")
	check("a seller we knew comes in: news", j(N.Feed()[1].kind, N.Feed()[1].who), j("joined", "Kim-Market"))
	net("1^H^Ironforge^portal^1^^PRIEST^0^0", "Kim")
	check("and goes out again: news", j(N.Feed()[1].kind, #N.Members()), j("left", 2))
	-- invitations: the name goes to that one seller, in a whisper
	check("invite: one addon whisper with the name", j(N.Invite("Kim-Market"), lastWhisper()), j(true, "BFF|1^I^IF Crafters|WHISPER|Kim-Market"))
	check("not twice in a minute", N.Invite("Kim-Market"), false)
	check("noted", j(N.Feed()[1].kind, N.Feed()[1].who), j("invited", "Kim-Market"))
	whisperNet("1^I^Gold Hands", "Mara-Market")
	whisperNet("1^I^IF crafters", "Kim-Market")
	N.SetBlocked("Yul-Market", true)
	whisperNet("1^I^Bad Bunch", "Yul-Market")
	local invs = N.Invites()
	check("invited: kept, asked; ours and a blocked seller's are not", j(#invs, invs[1] and invs[1].name, N.Feed()[1].kind), j(1, "Gold Hands", "invite"))
	N.SetBlocked("Yul-Market", false)
	check("joined from the invitation, and still in the first", j(N.AcceptInvite(invs[1]), N.Circle(), N.Circles()[2].name, #N.Invites()),
		j(true, "IF Crafters", "Gold Hands", 0))
	check("news: joined", j(N.Feed()[1].kind, N.Feed()[1].community, N.Feed()[1].me), j("joined", "Gold Hands", true))
	check("each community its members", j(#N.Members("IF Crafters"), #N.Members("Gold Hands")), j(2, 1))
	advance(2) advance(2)
	check("our hello says both", lastOf("H"):match("%^H%^Ironforge%^[^%^]*%^[01]%^([%x,]+)%^"), tag .. "," .. N.TagOf("Gold Hands"))
	-- several communities: the first gets our customers first
	advance(31)
	net("1^H^Ironforge^portal^1^" .. N.TagOf("gold hands") .. ",0badc0de^MAGE^1^0", "Kim")
	check("Kim in Gold Hands only", j(N.IsMember(N.Seller("Kim-Market"), "Gold Hands"), N.IsMember(N.Seller("Kim-Market"), "IF Crafters"), (N.CircleRank(N.Seller("Kim-Market")))),
		j(true, false, 2))
	check("the first community before the second", N.Pick({ "Kim-Market", "Zed-Market" }), "Zed-Market")
	check("the second before a favourite", N.Pick({ "Mara-Market", "Kim-Market" }), "Kim-Market")
	N.FirstChoice("Gold Hands")
	check("first choice changed", j(N.Circle(), N.Pick({ "Zed-Market", "Kim-Market" })), j("Gold Hands", "Kim-Market"))
	N.FirstChoice("IF Crafters")
	-- three at most: then an invitation asks which one to leave
	check("a third", N.JoinCircle("Night Market"), true)
	check("no fourth", select(2, N.JoinCircle("Fourth")), "full")
	whisperNet("1^I^Dawn Guild", "Kim-Market")
	local dawn = N.Invites()[1]
	check("invited while full: not joined yet", j(N.AcceptInvite(dawn)), j(false, "full"))
	check("leaving one for it", j(N.AcceptInvite(dawn, "Night Market"), N.HasCircle("Night Market"), N.Circles()[3].name), j(true, false, "Dawn Guild"))
	N.LeaveCircle("Dawn Guild")
	check("left: news, and that community's members are none of ours", j(N.Feed()[1].kind, N.Feed()[1].community, #N.Circles()), j("left", "Dawn Guild", 2))
	-- a customer sent to us pays: the seller who sent them is thanked by itself, once
	advance(40)
	whisperNet("1^R^Testmagus^Uma-Market^portal^SW", "Zed-Market")
	advance(2)
	BFF.Desk.OnTrade("Uma-Market", 2000, {})
	local uin
	for _, e in ipairs(N.Referrals()) do if e.dir == "in" and e.customer == "Uma-Market" then uin = e break end end
	check("paid: served, and thanked by itself", j(uin.served, uin.thanked, lastWhisper()), j(true, true, "BFF|1^T^Uma-Market^1|WHISPER|Zed-Market"))
	local sentBefore = #sentNet
	N.Paid(BFF.KeyOf("Uma-Market"))
	check("paid again: not thanked twice", #sentNet, sentBefore)
	fresh("Uma")
	-- one we sent was served
	local wes = N.NoteMissed("Wes-Market", "portal", "DN")
	N.ReferTo("Mara-Market", wes)
	whisperNet("1^K^Wes-Market", "Mara-Market")
	advance(2)
	whisperNet("1^T^Wes-Market^1", "Mara-Market")
	check("they served ours: said so", j(N.Referrals()[1].served, N.Feed()[1].kind, N.Feed()[1].served), j(true, "thanks", true))
	local _, by = N.Catalogue()
	check("every service the modules can sell, for what we cover", j(by.portal ~= nil, by.enchant ~= nil), j(true, true))
	check("everything that happened, newest first", N.Activity(3)[1].kind, "thanks")
	-- the tab draws its three views
	BFF.UI.ShowPage("network")
	local NP = BFF.NetworkPage
	NP.SetView("members")
	check("the banner: the first community", NP.banner.name.text, "IF Crafters")
	check("members: both of us, both online in the figures", j(#NP.shown.members, (NP.tiles[1].value.text:gsub("%D+", "/"))), j(2, "2/2"))
	check("who helped most this week", NP.shown.helpers[1] ~= nil, true)
	NP.SetView("activity")
	check("activity: the whispers we could not serve, then what happened", j(#NP.shown.missed > 0, NP.shown.activity[1].kind), j(true, "thanks"))
	NP.SetView("sellers")
	local others = {}
	for _, e in ipairs(NP.shown.sellers) do others[#others + 1] = e.s.name end
	check("other sellers: everyone but the members, favourites first", others[1], "Mara-Market")
	check("not a member among them", table.concat(others, ","):find("Zed", 1, true), nil)
	check("the same emblem for the same name", BFF.NetworkPage.Emblem(N.TagOf("if  CRAFTERS")), (BFF.NetworkPage.Emblem(tag)))
	NP.sel = "gold hands"
	NP.SetView("members")
	check("another community picked: its banner and members", j(NP.banner.name.text, #NP.shown.members), j("Gold Hands", 2))
	-- the list of communities: each member's addon says which it lists, by name, after its hello
	local sun = N.TagOf("Sun Traders")
	net("1^H^Ironforge^portal,enchant^1^" .. sun .. "^MAGE^0^0", "Ola")
	net("1^C^Sun Traders,Not Theirs", "Ola")
	check("listed: only a name whose fingerprint is in their hello", N.Seller("Ola-Market").lists, "Sun Traders")
	net("1^H^Ironforge^water^1^" .. sun .. "^PRIEST^0^0", "Pia") -- in it, lists nothing
	net("1^H^Ironforge^portal^1^" .. N.TagOf("Spam Inc") .. "^MAGE^0^0", "Quin")
	net("1^C^Spam Inc", "Quin")
	N.SetBlocked("Quin-Market", true)
	local function inList(name)
		for _, d in ipairs(N.Directory()) do if d.name == name then return d end end
	end
	local d = inList("Sun Traders")
	check("in the list: its members, listing it or not, who is online, what they sell", j(d and d.members, d and d.online, d and d.services.water, d and d.rank),
		j(2, 2, true, nil))
	check("a blocked seller's community is not listed", inList("Spam Inc"), nil)
	check("ours are in it too, after the others", j(N.Directory()[1].name, inList("IF Crafters").rank, inList("IF Crafters").members), j("Sun Traders", 1, 2))
	N.Seller("Ola-Market").seen = time() - 8 * 86400
	check("listed by nobody heard this week: gone", inList("Sun Traders"), nil)
	N.Seller("Ola-Market").seen = time()
	NP.SetView("communities")
	check("the view: the ones to join, then ours", j(NP.shown.communities[1].name, NP.shown.communities[#NP.shown.communities].rank ~= nil), j("Sun Traders", true))
	NP.JoinListed(nil, NP.shown.communities[1])
	check("joined from the list: its banner and members", j(N.HasCircle("Sun Traders"), NP.view, NP.banner.name.text, #NP.shown.members), j(true, "members", "Sun Traders", 3))
	-- every place taken: Join asks which one to leave
	net("1^H^Ironforge^food^1^" .. N.TagOf("Moon Guild") .. "^MAGE^0^0", "Rae")
	net("1^C^Moon Guild", "Rae")
	local menu
	local open = BFF.UI.OpenMenu
	BFF.UI.OpenMenu = function(_, options) menu = options end
	NP.JoinListed({}, inList("Moon Guild"))
	BFF.UI.OpenMenu = open
	check("full: a menu to leave one", j(N.HasCircle("Moon Guild"), menu and #menu, menu and menu[3].text), j(false, 3, BFF.L["Leave %s and join"]:format("Sun Traders")))
	menu[3].pick()
	check("left it, joined", j(N.HasCircle("Sun Traders"), N.HasCircle("Moon Guild")), j(false, true))
	-- teleporting to customers in other cities: each seller's own word (a mage's, for now), shown to the others
	check("a mage may say it; off at first", j(N.CanTravel(), N.Travels()), j(true, false))
	N.SetTravels(true)
	for _ = 1, 8 do advance(2) end -- the queue: one message a second or so
	check("our hello says it", lastOf("H"):match("%^(%d)|CHANNEL"), "1")
	check("and so do we in our own list", N.Me().travel, true)
	net("1^H^Ironforge^portal^1^" .. sun .. "^MAGE^0^0^1", "Ola")
	check("theirs, heard", N.Seller("Ola-Market").travel, true)
	check("counted in the list of communities", inList("Sun Traders").travel, 1)
	net("1^H^Ironforge^portal^1^" .. sun .. "^MAGE^0^0", "Ola")
	check("an older addon's hello leaves it as it was", N.Seller("Ola-Market").travel, true)
	net("1^H^Ironforge^portal^1^" .. sun .. "^MAGE^0^0^0", "Ola")
	check("and they can take it back", N.Seller("Ola-Market").travel, nil)
	N.SetTravels(false)
	for _, cc in ipairs(N.Circles()) do N.LeaveCircle(cc.name) end
	check("left them all", j(N.Circle(), N.Tag()), j(nil, ""))
	GetChannelName, C_ChatInfo = nil, nil
	TEST_ZONE = "Dustwallow Marsh"
end

step("Can't do: one answer, the closest enchant offered, no window until they write back")
do
	advance(400)
	db.ui.chatWindows, db.ui.style = "separate", "chat"
	BFF.ChatWindows.Reset()
	local sounds, oldSound = 0, PlaySound
	PlaySound = function() sounds = sounds + 1 end
	local function lastTo(who)
		for i = #sentChat, 1, -1 do
			if sentChat[i].kind == "WHISPER" and tostring(sentChat[i].target):find(who, 1, true) then return sentChat[i].text end
		end
	end
	-- an enchant we do not have, a near one we do: "want +9 str on bracers", we know +7
	whisper("want +9 str on bracers", "Zara")
	check("no sound for an automatic alternative", sounds, 0)
	local z = ticket("Zara")
	check("read without the word enchant", z and z.lines[1] and z.lines[1].item, "bracer:strength:superior")
	-- the answer is in the customer's language (they wrote English), whatever the client's
	check("the closest one is offered, with its stat", lastTo("Zara"),
		"sorry Zara, I don't have bracer +9 strength - the closest I have is Enchant Bracer - Greater Strength (+7 str), want that one?")
	check("no window for a can't-do answer", #BFF.ChatWindows.Windows(), 0)
	local n = #invites
	whisper("ok", "Zara")
	check("their yes makes it the order", z.lines[1].item, "bracer:strength:greater")
	check("and they are invited", #invites, n + 1)
	check("their answer opens the window", #BFF.ChatWindows.Windows(), 1)
	BFF.Desk.Dismiss(z)
	BFF.ChatWindows.Reset()
	-- nothing near: the plain answer, and a no is not a yes
	whisper("need +4 stats on chest", "Yann")
	check("no sound for a plain refusal", sounds, 0)
	local y = ticket("Yann")
	check("nothing near: the plain answer", lastTo("Yann"), "sorry Yann, can't do chest +4 all stats: I don't have it")
	-- a French customer gets it in French
	whisper("je veux +9 force sur brassards", "Vic")
	check("in French for a French customer", lastTo("Vic"),
		"désolé Vic, je n'ai pas brassards +9 force - le plus proche que j'ai : Enchant Bracer - Greater Strength (+7 force), ça te va ?")
	whisper("oui vas-y", "Vic")
	check("a French yes", ticket("Vic").lines[1].item, "bracer:strength:greater")
	BFF.Desk.Dismiss(ticket("Vic"))
	BFF.ChatWindows.Reset()
	check("no suggestion kept", y and y.suggest, nil)
	-- a portal we cannot open: the same, no window; their reply opens it
	whisper("port to darnassus pls", "Xena")
	check("no sound for an unavailable portal", sounds, 0)
	check("a portal we cannot do: no window", #BFF.ChatWindows.Windows(), 0)
	whisper("ah ok thx anyway", "Xena")
	check("their reply opens it", #BFF.ChatWindows.Windows(), 1)
	-- an offer they turn down stays an offer turned down
	whisper("want +9 str on bracers", "Wade")
	whisper("no, only +9", "Wade")
	check("no is not yes", ticket("Wade").lines[1].item, "bracer:strength:superior")
	BFF.Desk.Dismiss(ticket("Yann")) BFF.Desk.Dismiss(ticket("Xena")) BFF.Desk.Dismiss(ticket("Wade"))
	local auto = db.auto
	db.auto = 1
	whisper("need +4 stats on chest", "Nell")
	check("a whisper left for the seller still chimes", sounds, 1)
	BFF.Desk.Dismiss(ticket("Nell"))
	db.auto = auto
	whisper("want +7 str on bracers", "Tess")
	check("a request we can serve still chimes", sounds, 2)
	BFF.Desk.Dismiss(ticket("Tess"))
	local wasOff = db.msgOff.cannot
	db.msgOff.cannot = true
	whisper("need +4 stats on chest", "Lena")
	check("muting the refusal message keeps the alert", sounds, 3)
	BFF.Desk.Dismiss(ticket("Lena"))
	db.msgOff.cannot = wasOff
	whisper("want +7 str on bracers and +4 stats on chest", "Rosa")
	check("part of the order is available", #BFF.Desk.Open(ticket("Rosa")), 1)
	check("a partial order still chimes", sounds, 4)
	BFF.Desk.Dismiss(ticket("Rosa"))
	PlaySound = oldSound
	db.ui.style, db.ui.chatWindows = "desk", "tabs"
	BFF.ChatWindows.Reset()
end

step("Linked enchants we do not have, and a city that is only where they stand")
do
	advance(400)
	db.ui.chatWindows, db.ui.style = "separate", "chat"
	BFF.ChatWindows.Reset()
	local function link(id, name) return "|cffffd000|Henchant:" .. id .. "|h[Enchanting: " .. name .. "]|h|r" end
	local function lastTo(who)
		for i = #sentChat, 1, -1 do
			if sentChat[i].kind == "WHISPER" and tostring(sentChat[i].target):find(who, 1, true) then return sentChat[i].text end
		end
	end
	-- two enchants clicked into a whisper, none in our book: the links make it long, it is still exact
	local before = #sentChat
	whisper(link(20010, "Enchant Bracer - Superior Strength") .. " " .. link(13937, "Enchant 2H Weapon - Greater Impact"), "Quinn")
	local q = ticket("Quinn")
	check("both links read", q and #q.lines, 2)
	check("not a weak read", q and q.weak, nil)
	local whispers = 0
	for i = before + 1, #sentChat do if sentChat[i].kind == "WHISPER" then whispers = whispers + 1 end end
	check("one answer", whispers, 1)
	check("it names both, offers the near one", lastTo("Quinn"),
		"sorry Quinn, I don't have bracer +9 strength and 2H weapon +7 damage - the closest I have is Enchant Bracer - Greater Strength (+7 str), want that one?")
	check("no window", #BFF.ChatWindows.Windows(), 0)
	local n = #invites
	whisper("yes", "Quinn")
	check("yes: the near one is the order", q.lines[1].item, "bracer:strength:greater")
	check("yes: invited", #invites, n + 1)
	BFF.Desk.Dismiss(q)
	BFF.ChatWindows.Reset()
	-- "I'd like [Greater Impact] please, Im in SW": SW is where they are, not a portal they want
	TEST_ZONE = "Stormwind City"
	whisper("Hey, I'd like " .. link(13937, "Enchant 2H Weapon - Greater Impact") .. " please, Im in SW", "Hal")
	TEST_ZONE = "Dustwallow Marsh"
	local h = ticket("Hal")
	local services = {}
	for _, l in ipairs(h and h.lines or {}) do services[#services + 1] = l.service .. ":" .. tostring(l.item) end
	check("only the enchant, no portal to where they stand", table.concat(services, ", "), "enchant:2h:damage:greater")
	BFF.Desk.Dismiss(h)
	-- "do you have +65 sp" (a real whisper, 2026-12-10): +65 spell power is Spellblasting, on a two-hander
	whisper("do you have +65 sp", "Sol")
	local so = ticket("Sol")
	check("a stat and its number, no piece: the one enchant with it", so and so.lines[1] and so.lines[1].item, "2h:spellblasting:")
	check("answered", lastTo("Sol"), "sorry Sol, can't do 2H weapon +65 Spellblasting: I don't have it")
	check("no window", #BFF.ChatWindows.Windows(), 0)
	BFF.Desk.Dismiss(so)
	-- a near number, no piece: the near one is offered
	whisper("u got +8 str?", "Tam")
	check("a near number is offered", lastTo("Tam"),
		"sorry Tam, I don't have +8 strength - the closest I have is Enchant Bracer - Greater Strength (+7 str), want that one?")
	BFF.Desk.Dismiss(ticket("Tam"))
	-- "do you have spell power enchant", then "+65 sp on 2h" (a real whisper, 2026-12-10): our necklace +6 was taken as
	-- sure, and invited for. Spell power is on six pieces: the necklace is a guess, and a guess is never invited for.
	local inv = #invites
	whisper("do you have spell power enchant", "Uma")
	local u = ticket("Uma")
	check("no piece, no number: asked which piece", lastTo("Uma"), "hey Uma, spell power for which piece? I have it for necklace - your mats, tips welcome")
	check("nobody invited yet", #invites, inv)
	whisper("+65 sp on 2h", "Uma")
	check("the piece named: the same line, said better", u and #u.lines, 1)
	check("it is Spellblasting, +65 on a two-hander", u.lines[1].item, "2h:spellblasting:")
	check("still nobody invited", #invites, inv)
	check("and the one answer", lastTo("Uma"), "sorry Uma, can't do 2H weapon +65 Spellblasting: I don't have it")
	BFF.Desk.Dismiss(u)
	-- a guess left in the ticket is not invited for when a later line reads sure
	whisper("any spell power enchants?", "Vera")
	whisper("and crusader", "Vera")
	local v = ticket("Vera")
	local items = {}
	for _, l in ipairs(v and v.lines or {}) do items[#items + 1] = l.item or (l.half and l.half.effect .. "?") or "?" end
	check("both lines kept", table.concat(items, ", "), "spellpower?, weapon:crusader:")
	check("invited for the one we have", #invites, inv + 1)
	inv = #invites
	BFF.Desk.Dismiss(v)
	-- asked for exactly what we have: invited
	whisper("do you have +6 sp", "Wren")
	check("+6 sp is our necklace: invited", #invites, inv + 1)
	BFF.Desk.Dismiss(ticket("Wren"))
	-- "hello, can i get fiery? got hte mat and i am at sw" (a real whisper, 2026-12-11): SW is where they are
	whisper("hello, can i get fiery? got hte mat and i am at sw", "Fen")
	local fe = ticket("Fen")
	local fs = {}
	for _, l in ipairs(fe and fe.lines or {}) do fs[#fs + 1] = l.service .. ":" .. tostring(l.item) end
	check("i am at sw: the enchant, no portal", table.concat(fs, ", "), "enchant:weapon:fiery:")
	BFF.Desk.Dismiss(fe)
	-- a portal word and the city they are in: a portal, where to is asked
	whisper("port pls, im in sw", "Ivo")
	local i = ticket("Ivo")
	check("port from where they are: no destination taken", i and i.lines[1] and (i.lines[1].service .. ":" .. tostring(i.lines[1].item)), "portal:nil")
	BFF.Desk.Dismiss(i)
	db.ui.style, db.ui.chatWindows = "desk", "tabs"
	BFF.ChatWindows.Reset()
end

step("The invitation tells how to get the mats, and \"link mats\" gets them")
do
	advance(400)
	local function j(...) local o = {} for i = 1, select("#", ...) do o[i] = tostring((select(i, ...))) end return table.concat(o, ",") end
	local HINT = ' - whisper "link mats" for a list of mats'
	local HINT_FR = ' - chuchote "liste compos" pour la liste des compos'
	local LIST = "mats to bring: 4x Large Brilliant Shard"
	local function toWhom(who, from)
		local out = {}
		for i = from + 1, #sentChat do
			if sentChat[i].kind == "WHISPER" and tostring(sentChat[i].target):find(who, 1, true) then out[#out + 1] = sentChat[i].text end
		end
		return out
	end
	local function has(text, tail) return text ~= nil and text:sub(-#tail) == tail end
	-- an enchant on their materials: the one whisper says how to get the list, "link mats" gets it
	local from = #sentChat
	whisper("crusader pls", "Ada")
	advance(2)
	local said = toWhom("Ada", from)
	check("one whisper, with the line at its end", j(#said, has(said[1], HINT)), j(1, true))
	whisper('"link mats"', "Ada")
	advance(2)
	said = toWhom("Ada", from)
	check("link mats: the list", j(#said, said[2]), j(2, LIST))
	check("still one order", #ticket("Ada").lines, 1)
	whisper("mats?", "Ada")
	advance(2)
	check("asked again at once: not sent twice", #toWhom("Ada", from), 2)
	advance(20)
	whisper("mats?", "Ada")
	advance(2)
	check("asked again later: sent", toWhom("Ada", from)[3], LIST)
	BFF.Desk.Dismiss(ticket("Ada"))
	-- they ask for the list at once: the invitation and the list, without telling them how to ask
	from = #sentChat
	whisper("what mats for crusader?", "Bea")
	advance(3)
	said = toWhom("Bea", from)
	check("what mats for crusader: invited and the list", j(#said, has(said[1], HINT), said[2]), j(2, false, LIST))
	BFF.Desk.Dismiss(ticket("Bea"))
	-- they have the materials, or it takes none: the line is left out
	from = #sentChat
	whisper("crusader pls, i have the mats", "Cyd")
	whisper("port to sw pls", "Dee")
	advance(4)
	check("they have the mats: no line", j(#toWhom("Cyd", from), has(toWhom("Cyd", from)[1], HINT)), j(1, false))
	check("a portal: no line", j(#toWhom("Dee", from), has(toWhom("Dee", from)[1], HINT)), j(1, false))
	from = #sentChat
	whisper("link mats", "Dee")
	whisper("link mats", "Stranger")
	advance(3)
	check("nothing to list: nothing sent", #sentChat - from, 0)
	BFF.Desk.Dismiss(ticket("Cyd"))
	BFF.Desk.Dismiss(ticket("Dee"))
	-- French customer
	from = #sentChat
	whisper("cherche enchantement croisé arme svp", "Eve")
	advance(2)
	local e = ticket("Eve")
	if e and e.lines[1] and e.lines[1].item then
		check("in French", has(toWhom("Eve", from)[1], HINT_FR), true)
		whisper("liste compos", "Eve")
		advance(2)
		check("liste compos: the list", toWhom("Eve", from)[2], "compos à apporter : 4x Large Brilliant Shard")
	else error("the French order was not read") end
	BFF.Desk.Dismiss(e)
	-- already in the group: the line is said there, and "link mats" typed there is answered there
	join("Ike")
	from = #sentChat
	whisper("crusader pls", "Ike")
	advance(2)
	fire("CHAT_MSG_PARTY", "link mats", "Ike-Market") advance(2)
	check("in the group: nothing whispered", #toWhom("Ike", from), 0)
	check("the list, in party chat", sentChat[#sentChat].kind .. " " .. sentChat[#sentChat].text, "PARTY " .. LIST)
	check("the line before it", j(#sentChat - from, has(sentChat[from + 1].text, HINT)), j(2, true))
	leave("Ike")
	BFF.Desk.Dismiss(ticket("Ike"))
	-- unticked in the Texts window: no line, no answer
	db.msgOff.matsHint = true
	from = #sentChat
	whisper("crusader pls", "Flo")
	whisper("link mats", "Flo")
	advance(3)
	check("unticked: neither", j(#toWhom("Flo", from), has(toWhom("Flo", from)[1], HINT)), j(1, false))
	db.msgOff.matsHint = nil
	BFF.Desk.Dismiss(ticket("Flo"))
	-- closed shop: nothing is answered by itself
	whisper("crusader pls", "Gil")
	advance(2)
	db.open = false
	from = #sentChat
	whisper("link mats", "Gil")
	advance(2)
	check("shop closed: not answered", #sentChat - from, 0)
	db.open = true
	BFF.Desk.Dismiss(ticket("Gil"))
	-- our own invitation, read by a customer who runs the addon too, is no question
	check("our invitation is not read as asking", BFF.Parser.asksMats("hey Bob, inviting you for weapon Crusader - your mats, tips welcome" .. HINT), false)
	for _, no in ipairs({ "i have the mats", "got mats", "my mats", "mats ready", "j'ai les compos" }) do
		check("not asking: " .. no, BFF.Parser.asksMats(no), false)
	end
end

step("The conversation window: what is picked or guessed, what a second trade is for, the materials")
do
	advance(400)
	local D, fr = BFF.Desk, locale == "frFR"
	local SHARD, RADIANT, FIRE, DUST, EYE = 14344, 11178, 7078, 16204, 13926
	local names = { [SHARD] = "Large Brilliant Shard", [RADIANT] = "Large Radiant Shard", [FIRE] = "Essence of Fire", [DUST] = "Illusion Dust",
		[EYE] = "Golden Pearl", [4306] = "Silk Cloth" }
	local recipes = {}
	for id, r in pairs(BFFEnchantCharDB.recipes) do recipes[id] = r end
	recipes[13898] = { name = "Enchant Weapon - Fiery Weapon", desc = "Permanently enchant a melee weapon to often strike for 40 additional fire damage.",
		reagents = { { id = RADIANT, count = 4, name = names[RADIANT] }, { id = FIRE, count = 1, name = names[FIRE] } } }
	-- two that take exactly the same
	recipes[20014] = { name = "Enchant Cloak - Greater Resistance", desc = "Permanently enchant a cloak to give 5 to all resistances.",
		reagents = { { id = DUST, count = 2, name = names[DUST] }, { id = EYE, count = 1, name = names[EYE] } } }
	recipes[20015] = { name = "Enchant Cloak - Superior Defense", desc = "Permanently enchant a cloak to give 70 additional armor.",
		reagents = { { id = DUST, count = 2, name = names[DUST] }, { id = EYE, count = 1, name = names[EYE] } } }
	BFFEnchantCharDB.recipes = recipes
	check("the book has them", #BFF.Enchanting.Search("fiery", 5), 1)
	local theirs = {}
	function GetTradeTargetItemLink(i) local it = theirs[i] return it and ("|cffffffff|Hitem:" .. it[1] .. "::|h[" .. names[it[1]] .. "]|h|r") or nil end
	function GetTradeTargetItemInfo(i) local it = theirs[i] if it then return names[it[1]], nil, it[2] end end
	local oldInfo = GetItemInfo
	GetItemInfo = function(id) if names[id] then return names[id], nil, 2 end if oldInfo then return oldInfo(id) end end
	GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, 7 end
	-- a whole trade: they put these in, we put nothing (or given), it goes through
	local function hand(who, items, given, pays)
		tradePartner, TradeFrame.shown, tradeItems, theirs, targetMoney = who, true, given or {}, {}, 0
		fire("TRADE_SHOW") advance(0.5)
		theirs = items
		fire("TRADE_TARGET_ITEM_CHANGED", 1) advance(0.2)
		if given then tradeItems = given fire("TRADE_PLAYER_ITEM_CHANGED") end
		if pays then targetMoney = pays fire("TRADE_MONEY_CHANGED") end
		fire("TRADE_ACCEPT_UPDATE", 1, 1)
		fire("UI_INFO_MESSAGE", 1, "Trade complete.")
		money = money + (pays or 0)
		theirs, TradeFrame.shown, tradePartner = {}, false, nil
		fire("TRADE_CLOSED") advance(3)
		tradeItems, targetMoney = {}, 0
	end
	local function said(from) local out = {} for i = from + 1, #sentChat do out[#out + 1] = sentChat[i].kind .. ": " .. sentChat[i].text end return table.concat(out, " / ") end
	local function pick(words) BFF.Picker.Pick(BFF.Enchanting.Search(words, 1)[1]) end
	db.ui.style, db.ui.chatWindows = "chat", "separate"
	BFF.ChatWindows.Reset()

	-- + Enchant, for someone in the group who has no order yet
	join("Kit") advance(1)
	BFF.ChatWindows.Open("Kit-Market")
	local w = BFF.ChatWindows.Windows()[1]
	check("no order: no rows", w.rows[1].shown or false, false)
	BFF.Picker.Open("Kit-Market", w)
	local from = #sentChat
	pick("fiery")
	local kit = ticket("Kit")
	check("picked: on their order", kit and kit.lines[1].item, "weapon:fiery:")
	check("and the next thing to do", kit.stage .. " " .. tostring(w.action and w.action.kind) .. " " .. tostring(w.action and w.action.ticket == kit), "ready trade true")
	check("the one-key button has it too", D.NextAction().ticket, kit)
	check("a row of its own, no tick (nothing was guessed), a cross", tostring(w.rows[1].shown) .. tostring(w.rows[1].yes.shown) .. tostring(w.rows[1].no.shown), "truefalsetrue")
	check("nothing said in chat", said(from), "")
	pick("crus")
	check("a second one: a second row", w.rows[2].shown, true)
	w.rows[2].no.scripts.OnClick()
	check("the cross takes it off again", #kit.lines .. tostring(w.rows[2].shown), "1false")

	-- a guess is accepted or dismissed on its row
	kit.lines[1].guess = true
	BFF.Signal("DESK_CHANGED")
	check("a guess: marked, with a tick", tostring(w.rows[1].yes.shown) .. tostring((w.rows[1].label.text or ""):find("?", 1, true) ~= nil), "truetrue")
	w.rows[1].yes.scripts.OnClick()
	check("accepted: an order like any other", tostring(kit.lines[1].guess) .. tostring(w.rows[1].yes.shown) .. kit.stage, "nilfalseready")
	kit.lines[1].guess = true
	w.rows[1].no.scripts.OnClick()
	check("dismissed: gone", #kit.lines, 0)
	D.Dismiss(kit)
	-- someone only asking: the big button invites; dismissing the only guess ends the request
	trade("LF enchanter fiery weapon", "Lea")
	local lea = ticket("Lea")
	if lea.stage ~= "lead" then D.Dismiss(lea) lea = BFF.queue:add({ key = "lea", name = "Lea-Market", short = "Lea", lang = "en", lines = { BFF.Enchanting.Line("weapon:fiery:") }, seen = clock, paid = 0 }, clock) end
	lea.lines[1].guess = true
	BFF.ChatWindows.Open("Lea-Market")
	local wl
	for _, x in ipairs(BFF.ChatWindows.Windows()) do if x.short == "Lea" then wl = x end end
	check("the big button invites", wl.action and wl.action.text, fr and "Inviter Lea" or "Invite Lea")
	wl.rows[1].no.scripts.OnClick()
	check("nothing left of the request", ticket("Lea"), nil)

	-- a trade with materials for something not on the order: the recipe that takes exactly that
	from = #sentChat
	hand("Kit", { { RADIANT, 4 }, { FIRE, 1 } })
	kit = ticket("Kit")
	check("found by its materials", kit and kit.lines[1] and kit.lines[1].item, "weapon:fiery:")
	check("sure of it, ready, the materials are in", tostring(kit.lines[1].guess) .. " " .. kit.stage .. " " .. tostring(kit.matsGot and kit.matsGot[RADIANT]) .. tostring(kit.matsGot and kit.matsGot[FIRE]), "nil ready 41")
	check("nobody was asked anything", said(from), "")
	check("the materials tab says so", (w.views[2].text.text or ""):find("2/2", 1, true) ~= nil, true)
	-- one material only could be a tip: on the order, to accept or dismiss
	hand("Kit", { { SHARD, 4 } })
	check("a single material: a guess", kit.lines[2] and (kit.lines[2].item .. tostring(kit.lines[2].guess)), "weapon:crusader:true")
	w.rows[2].no.scripts.OnClick()
	check("dismissed: the materials are kept, for nothing yet", #kit.lines .. tostring(kit.matsLoose and kit.matsLoose[SHARD]), "14")
	check("the other order keeps its own", kit.matsGot and kit.matsGot[RADIANT], 4)
	kit.matsLoose = nil
	-- it fits no recipe: they are asked, and their answer takes the materials
	from = #sentChat
	hand("Kit", { { SHARD, 3 } })
	check("asked in party chat", said(from), fr and "PARTY: j'ai bien 3x Large Brilliant Shard - c'est pour quoi ?" or "PARTY: got 3x Large Brilliant Shard - what do you need with it?")
	check("kept for them meanwhile", kit.matsLoose and kit.matsLoose[SHARD], 3)
	check("not on the order", #kit.lines, 1)
	fire("CHAT_MSG_PARTY", "crusader pls", "Kit-Market") advance(2)
	check("they say it: on the order with what they gave", kit.lines[2] and kit.lines[2].item .. tostring(kit.matsGot[SHARD]) .. tostring(kit.matsLoose), "weapon:crusader:3nil")
	check("one is still missing", BFF.Mats.Order(kit).short[1].count, 1)
	hand("Kit", { { SHARD, 1 } })
	check("the last one completes it", #BFF.Mats.Order(kit).short .. " " .. #kit.lines, "0 2")
	-- two recipes take exactly that: asked which
	from = #sentChat
	hand("Kit", { { DUST, 2 }, { EYE, 1 } })
	check("asked which of the two", said(from):find(fr and "c'est pour " or "is it for ", 1, true) ~= nil and said(from):find(fr and " ou " or " or ", 1, true) ~= nil, true)
	check("still nothing added", #kit.lines, 2)
	kit.matsLoose = nil
	-- two different enchants at once
	kit.lines = {}
	kit.matsGot = nil
	hand("Kit", { { DUST, 2 }, { EYE, 1 }, { RADIANT, 4 }, { FIRE, 1 } })
	check("two ways to read it: asked, not guessed", #kit.lines .. tostring(kit.matsLoose ~= nil), "0true")
	kit.matsLoose = nil
	BFFEnchantCharDB.off["cloak:armor:superior"] = true
	for _, e in ipairs(BFF.Enchanting.All()) do if e.name:find("Superior Defense", 1, true) then BFFEnchantCharDB.off[e.key] = true end end
	hand("Kit", { { DUST, 2 }, { EYE, 1 }, { RADIANT, 4 }, { FIRE, 1 } })
	check("one way to read it: both on the order, as guesses", #kit.lines .. tostring(kit.lines[1] and kit.lines[1].guess) .. tostring(kit.lines[2] and kit.lines[2].guess), "2truetrue")
	-- served in the same trade: what they add is a tip, nobody is asked
	D.Dismiss(kit)
	from = #sentChat
	hand("Kit", { { SHARD, 3 } }, { { id = 5350, count = 20 } })
	check("a tip is a tip", said(from), "")
	-- unticked in the Texts window
	db.msgOff.matsWhat = true
	from = #sentChat
	hand("Kit", { { SHARD, 3 } })
	check("unticked: not asked", said(from), "")
	db.msgOff.matsWhat = nil
	if ticket("Kit") then D.Dismiss(ticket("Kit")) end
	-- a stranger's stack of cloth is nobody's order
	hand("Moe", { { 4306, 20 } })
	check("a stranger: nothing", ticket("Moe"), nil)

	-- the materials view, and the way to the auction house
	BFF.ChatWindows.Open("Kit-Market")
	for _, x in ipairs(BFF.ChatWindows.Windows()) do if x.short == "Kit" then w = x end end
	w.views[2].scripts.OnClick()
	check("there for a customer without an order too", tostring(w.mats.shown) .. tostring(w.lines.shown) .. tostring(w.mats.empty.shown), "truefalsetrue")
	BFF.Picker.Open("Kit-Market", w)
	pick("fiery")
	local rows = w.mats.rows
	check("what it takes is listed", tostring(rows[1].label.text ~= nil) .. " " .. tostring(rows[2].count.text) .. " " .. tostring(rows[3].count.text), "true |cffff99190 / 4|r |cffff99190 / 1|r")
	w.mats.auction.scripts.OnClick()
	check("no Auctionator, no auction house: says so", w.mats.msg.text ~= nil and w.mats.msg.text ~= "", true)
	local lists, searches = {}, {}
	Auctionator = { API = { v1 = {
		ConvertToSearchString = function(_, t) return t.searchString .. "/" .. t.quantity end,
		CreateShoppingList = function(_, name, strings) lists[#lists + 1] = name .. "=" .. table.concat(strings, ",") end,
		MultiSearchAdvanced = function(_, terms) searches[#searches + 1] = #terms .. terms[1].searchString .. terms[1].quantity end,
		GetAuctionPriceByItemID = function(_, id) return id == RADIANT and 5000 or 20000 end,
	} } }
	w.mats.auction.scripts.OnClick()
	check("away from the auction house: saved in Auctionator", lists[1], "BFF: Kit=Large Radiant Shard/4,Essence of Fire/1")
	check("and not searched yet", #searches, 0)
	AuctionFrame = { shown = true, IsShown = function(self) return self.shown end }
	fire("AUCTION_HOUSE_SHOW") advance(1)
	check("the auction house opens: searched by itself, once", #searches .. tostring(searches[1]), "12Large Radiant Shard4")
	fire("AUCTION_HOUSE_SHOW") advance(1)
	check("the next time nothing", #searches, 1)
	w.mats.auction.scripts.OnClick()
	check("at the auction house: searched at once", #searches .. " " .. #lists, "2 1")
	rows[3].scripts.OnClick(rows[3])
	check("a click on one searches for it alone", searches[3], "1Essence of Fire1")
	-- the same from the icon in the conversation window; the saved list goes when the conversation or the order does
	AuctionFrame = nil
	local deleted = {}
	Auctionator.Shopping = { ListManager = { GetIndexForName = function() return 1 end, Delete = function(_, n) deleted[#deleted + 1] = n end } }
	local icon
	for _, b in ipairs(w.sends) do if b.shown and b.send and b.send.id == "shop" then icon = b end end
	check("an icon for the auction house in the window", icon ~= nil, true)
	if icon then icon.scripts.OnClick(icon, "LeftButton") end
	check("the icon saves the list", #lists .. " " .. tostring(db.shopLists and db.shopLists["BFF: Kit"] ~= nil), "2 true")
	BFF.Auction.Sweep()
	check("it stays while their order is on the Desk", #deleted, 0)
	BFF.Auction.Drop(w.key)
	check("gone from Auctionator with the conversation", tostring(deleted[1]) .. " " .. tostring(next(db.shopLists)), "BFF: Kit nil")
	if icon then icon.scripts.OnClick(icon, "LeftButton") end
	local real = D.FindByUnitName
	D.FindByUnitName = function() return nil end -- their order left the Desk
	BFF.Auction.Sweep()
	D.FindByUnitName = real
	check("and with the order", #deleted .. " " .. tostring(next(db.shopLists)), "2 nil")
	AuctionFrame, Auctionator = nil, nil
	from = #sentChat
	w.mats.send.scripts.OnClick()
	advance(1)
	check("the list to the customer", said(from):find("4x Large Radiant Shard", 1, true) ~= nil, true)
	-- a message while the materials are on view: counted on the Chat tab, read when you go back
	fire("CHAT_MSG_PARTY", "ty", "Kit-Market") advance(1)
	check("unread shows on the tab", (w.views[1].text.text or ""):find("1", 1, true) ~= nil, true)
	w.views[1].scripts.OnClick()
	check("and is read there", BFF.Chats.Unread(w.key), 0)

	-- the size of the windows
	check("usual size", w.w .. "x" .. w.h, "360x440")
	check("six quick replies where there is room", w.quick[6].shown, true)
	db.ui.chatSize = { w = 1, h = 9999 }
	BFF.ChatWindows.Reset()
	BFF.ChatWindows.Open("Kit-Market")
	db.ui.chatSize = nil
	for i = 1, 8 do D.Pick("Kit-Market", BFF.Enchanting.Line("boots:speed:+4")) end
	w = BFF.ChatWindows.Windows()[1]
	check("a long order scrolls", tostring(w.rows[6].shown) .. tostring(w.more.shown), "truetrue")
	D.Dismiss(ticket("Kit"))
	leave("Kit")
	GetItemInfo, GetItemInfoInstant = oldInfo, nil
	db.ui.style, db.ui.chatWindows = "desk", "tabs"
	BFF.ChatWindows.Reset()
end

do
	step("Where they are: no invitation to somebody in another city, whatever they want")
	local D, Wh = BFF.Desk, BFF.Where
	local oldMap, oldFriends, oldMode = C_Map, C_FriendList, db.otherCity
	local at, whoZone, asked, hidden = {}, nil, {}, false
	db.open, db.msgOff.farAway, db.otherCity = true, nil, nil
	C_Map = { GetBestMapForUnit = function(unit) return at[UnitName(unit) or ""] or 1453 end,
		GetMapInfo = function(id) return ({ [1453] = { name = "Stormwind City", mapType = 3 }, [1455] = { name = "Ironforge", mapType = 3 } })[id] end }
	C_FriendList = { SetWhoToUi = function() end,
		SendWho = function(q) asked[#asked + 1] = q end,
		GetNumWhoResults = function() return (whoZone and 1 or 0) end,
		GetWhoInfo = function() return { fullName = "Wanda-Market", area = whoZone } end }
	TEST_ZONE = "Stormwind City"
	advance(400)
	local function fresh(who) local t = ticket(who) if t then D.Dismiss(t) end end
	local function heard(msg, who, how)
		local n, c = #invites, #sentChat
		local say = how or trade
		say(msg, who) advance(3)
		local t = ticket(who)
		return (#invites - n) .. " " .. (#sentChat - c) .. " " .. tostring(t and t.away and t.away.how), t
	end
	local function is(name, got, want) check(name, got, want) end
	is("a portal to another city, nothing said about where: invited", (heard("WTB portal to ironforge", "Abel")):sub(1, 1), "1")
	fresh("Abel")
	is("from Darnassus, and we are in Stormwind: listed only", heard("LF portal from darnassus to IF", "Bram"), "0 0 said")
	is("the reason is on the card", D.WhyNot(ticket("Bram")):find("Darnassus", 1, true) ~= nil, true)
	fresh("Bram")
	is("a portal to the city we stand in: they are not here", heard("LF portal to SW", "Cleo"), "0 0 dest")
	fresh("Cleo")
	local r, t = heard("LF enchanter in IF, crusader", "Dora")
	is("an enchant, from Ironforge", r, "0 0 said")
	fresh("Dora")
	r, t = heard("can i get crusader? im in IF", "Ezra", whisper)
	is("whispered from Ironforge: told where we are, no invitation", r, "0 1 said")
	is("the line names our city", sentChat[#sentChat].text:find("Stormwind", 1, true) ~= nil, true)
	local n = #invites
	whisper("im here", "Ezra") advance(3)
	is("'im here': invited", #invites - n, 1)
	fresh("Ezra")

	-- the game's own answer, without a click: people we were in a group with lately
	C_RecentAllies = { GetRecentAllyByFullName = function(name) return name:find("Fern") and { stateData = { isOnline = true, currentLocation = "Ironforge" } } or nil end }
	is("a customer who comes back, seen in Ironforge", heard("WTB portal to ironforge", "Fern"), "0 0 game")
	C_RecentAllies = { GetRecentAllyByFullName = function() return { stateData = { isOnline = true, currentLocation = "Stormwind City" } } end }
	r, t = heard("WTB portal to ironforge", "Gale")
	is("and one who is here", tostring(t and t.here), "true")
	C_RecentAllies = nil
	fresh("Fern") fresh("Gale")

	-- /who, on a click of ours
	db.otherCity = "click"
	is("only after a click: nobody invited by itself", heard("WTB portal to ironforge", "Wanda"), "0 0 nil")
	is("nothing was looked up by itself", #asked, 0)
	advance(10)
	whoZone, n, t = "Ironforge", #invites, ticket("Wanda")
	D.InviteClick(t)
	is("the click asks the game", #asked .. (asked[1]:lower():find("wanda", 1, true) and " wanda" or ""), "1 wanda")
	fire("WHO_LIST_UPDATE") advance(1)
	is("in Ironforge: not invited", (#invites - n) .. tostring(t.away and t.away.how), "0who")
	D.InviteClick(t) advance(1)
	is("a second click invites anyway", #invites - n, 1)
	fresh("Wanda") advance(400)
	heard("WTB portal to ironforge", "Wanda")
	whoZone, n, t = "Stormwind City", #invites, ticket("Wanda")
	D.InviteClick(t)
	fire("WHO_LIST_UPDATE") advance(1)
	is("here: invited", #invites - n, 1)
	fresh("Wanda") advance(400)
	heard("WTB portal to ironforge", "Wanda")
	n, t = #invites, ticket("Wanda")
	D.InviteClick(t)
	advance(3)
	is("no answer from the game: invited as always", #invites - n, 1)
	fresh("Wanda")
	db.otherCity = nil

	-- joined from another city
	advance(400)
	heard("WTB portal to ironforge", "Hugo")
	t = ticket("Hugo")
	if t.stage == "lead" then D.Accept(t, true) end
	at.Hugo = 1455
	join("Hugo") advance(1)
	local c = #sentChat
	Wh.CheckGroup()
	is("one look is not enough", tostring(t.far), "nil")
	Wh.CheckGroup() advance(2)
	is("in the group but in Ironforge: waits", t.stage .. " " .. tostring(t.waitingFor), "waiting place")
	is("told once, in the group", (#sentChat - c >= 1) and sentChat[#sentChat].kind ~= "WHISPER", true)
	c = #sentChat
	Wh.CheckGroup() Wh.CheckGroup() advance(2)
	is("and not again", #sentChat - c, 0)
	at.Hugo = 1453
	Wh.CheckGroup()
	is("arrived: the order goes on", tostring(t.far) .. tostring(t.waitingFor ~= "place"), "niltrue")
	fresh("Hugo") leave("Hugo")

	-- heard beside us (General, say, yell) and no town named: here, and the game is asked nothing
	do
		local looks, real = 0, C_Map.GetBestMapForUnit
		C_Map.GetBestMapForUnit = function(...) looks = looks + 1 return real(...) end
		local one = {}
		Wh.Read(one, "LF enchanter crusader pls", nil, true)
		is("said beside us: here, nothing asked of the game", tostring(one.here) .. " " .. looks, "true 0")
		local two = {}
		Wh.Read(two, "LF portal to SW", nil, true)
		is("a town in the line: still read the long way", looks > 0, true)
		C_Map.GetBestMapForUnit = real
	end

	-- a seller who teleports to customers: the first step is the way there
	do
		local N = BFF.Net
		local was = N.Travels()
		N.SetTravels(true)
		advance(400)
		heard("LF enchanter crusader, in IF", "Jude")
		local j = ticket("Jude")
		is("goes to customers: somebody in Ironforge is invited", tostring(j ~= nil and (j.stage ~= "lead" or D.Auto() < 2)), "true")
		if j.stage == "lead" then D.Accept(j, true) end
		at.Jude = 1455
		join("Jude") advance(1)
		local c = #sentChat
		local a = D.NextActions()[1]
		is("known from their words: go there first", tostring(a.travel) .. " " .. tostring(a.text:find(Wh.Name(1455), 1, true) ~= nil), "1455 true")
		Wh.CheckGroup() Wh.CheckGroup() advance(2)
		is("seen in the group: the order waits for us", j.stage .. " " .. tostring(j.waitingFor), "waiting place")
		is("they are not told to come here", #sentChat - c, 0)
		a = D.NextActions()[1]
		is("the step is still the way there", tostring(a.travel), "1455")
		is("for a mage who knows it, the teleport itself", a.kind == "spell" and a.spellID == 3562 or a.kind == "idle", true)
		TEST_ZONE = "Ironforge"
		local realMap = C_Map.GetBestMapForUnit
		C_Map.GetBestMapForUnit = function() return 1455 end -- we arrived
		Wh.CheckGroup()
		a = D.NextActions()[1]
		is("there: the order goes on", tostring(j.far) .. " " .. tostring(a.travel), "nil nil")
		C_Map.GetBestMapForUnit, TEST_ZONE = realMap, "Stormwind City"
		fresh("Jude") leave("Jude")
		N.SetTravels(was)
	end

	db.otherCity = "any"
	local any = heard("LF portal from darnassus to IF", "Iris")
	is("checks switched off: as before", any:sub(1, 1) ~= "0" or D.Auto() < 2, true)
	fresh("Iris")
	C_Map, C_FriendList, db.otherCity, TEST_ZONE = oldMap, oldFriends, oldMode, "Dustwallow Marsh"
end

do
	step("They were in the group and left: left alone, unless they ask for something else or whisper us")
	local D = BFF.Desk
	db.open, db.auto, db.otherCity = true, 2, nil
	advance(400)
	local function heard(msg, who, how)
		local n, c, say = #invites, #sentChat, how or trade
		say(msg, who) advance(3)
		return (#invites - n) .. " " .. (#sentChat - c)
	end
	local function gone(who) local t = ticket(who) if t then D.Dismiss(t) end end
	-- in the group, not served, leaves
	check("first: invited and whispered", heard("WTB portal to stormwind", "Ines"), "1 1")
	join("Ines") advance(2)
	leave("Ines") advance(5)
	check("the same again in trade: nothing", heard("WTB portal to stormwind", "Ines"), "0 0")
	check("listed, with the reason", ticket("Ines").stage .. " " .. tostring(D.WhyNot(ticket("Ines")) == BFF.L["They were in your group and left: left alone, unless they ask for something else or whisper you."]), "lead true")
	BFFAlert.shown = false
	gone("Ines") advance(200)
	check("three minutes later: still nothing", heard("LF portal sw", "Ines"), "0 0")
	check("and no pop-up", tostring(BFFAlert.shown), "false")
	check("something else: invited", heard("WTB portal to ironforge", "Ines"):sub(1, 1), "1")
	gone("Ines") advance(400)
	check("the same, whispered to us: invited", heard("portal to stormwind pls", "Ines", whisper):sub(1, 1), "1")
	gone("Ines")
	-- the seller did not have it: taken off the order, or the whole order dismissed, while they were in the group
	heard("LF enchanter crusader", "Jana")
	join("Jana") advance(2)
	gone("Jana")
	leave("Jana") advance(130)
	check("dismissed in the group, then left: nothing for the same", heard("LF enchanter crusader", "Jana"), "0 0")
	check("nor for 'an enchanter', not said which", heard("LF enchanter", "Jana"), "0 0")
	gone("Jana")
	-- a click of the seller still invites
	heard("LF enchanter crusader", "Jana")
	local n = #invites
	D.Accept(ticket("Jana"), true) advance(2)
	check("your own click invites all the same", #invites - n, 1)
	gone("Jana")
	-- kept on the card, so a /reload does not forget it
	check("on their card", type(db.customers.jana and db.customers.jana.left), "table")
	-- served, and back later for another one; then the time of the setting
	heard("WTB portal to stormwind", "Kurt")
	join("Kurt") advance(2)
	for _, l in ipairs(ticket("Kurt").lines) do l.done = true end
	leave("Kurt") advance(130)
	check("served, the old line still in trade: nothing", heard("WTB portal to stormwind", "Kurt"), "0 0")
	gone("Kurt")
	advance(180)
	check("after five minutes it is a new order", heard("WTB portal to stormwind", "Kurt"):sub(1, 1), "1")
	join("Kurt") advance(2) leave("Kurt") gone("Kurt")
	db.leftQuiet = 1800
	advance(600)
	check("set to half an hour: ten minutes is too soon", heard("WTB portal to stormwind", "Kurt"), "0 0")
	gone("Kurt") advance(1300)
	check("and half an hour is enough", heard("WTB portal to stormwind", "Kurt"):sub(1, 1), "1")
	join("Kurt") advance(2) leave("Kurt") gone("Kurt")
	db.leftQuiet = 0
	advance(5)
	check("no pause: invited at once", heard("WTB portal to stormwind", "Kurt"):sub(1, 1), "1")
	db.leftQuiet = nil
	gone("Kurt")
end

do
	step("What the game refuses is written down and not called again")
	check("the list of recent allies is never asked for", ALLIES_ASKED, 0)
	local calls, old = 0, BFF.db.refused
	local function j(...) local o = {} for i = 1, select("#", ...) do o[i] = tostring((select(i, ...))) end return table.concat(o, " ") end
	local function who() calls = calls + 1 fire("ADDON_ACTION_FORBIDDEN", "BFF", "C_FriendList.SendWho()") end
	check("taken by the game", BFF.Ask("Fine", function() end), true)
	check("refused: the caller is told", BFF.Ask("SendWho", who), false)
	check("and it is not tried again", j(BFF.Ask("SendWho", who), calls, BFF.Refused("SendWho")), j(false, 1, true))
	fire("ADDON_ACTION_BLOCKED", "BFF_Mage", "C_PartyInfo.ConvertToRaid()")
	check("known by the name the game gives", BFF.Refused("ConvertToRaid"), true)
	fire("ADDON_ACTION_FORBIDDEN", "OtherAddon", "C_PartyInfo.Other()")
	check("another addon's is not ours", BFF.Refused("Other"), false)
	BFF.db.refused = old
end

do
	step("First the invitation: names of items, words we cannot read, and nothing before it")
	local D = BFF.Desk
	db.open, db.auto, db.otherCity, db.approach = true, 2, nil, nil
	advance(400)
	local function heard(msg, who, how)
		local n, c, say = #invites, #sentChat, how or trade
		say(msg, who) advance(3)
		return (#invites - n) .. " " .. (#sentChat - c)
	end
	local function gone(who) local t = ticket(who) if t then D.Dismiss(t) end end
	-- an axe, a helm and an elixir are not enchants
	for i, msg in ipairs({ "WTB fiery war axe", "WTB |cff0070dd|Hitem:870::::|h[Fiery War Axe]|h|r 30g", "LF crusader's chain helm", "wtb elixir of demonslaying", "wtb globe of water" }) do
		check(msg, heard(msg, "Axel" .. string.char(96 + i)), "0 0")
		check("not even listed", ticket("Axel" .. string.char(96 + i)), nil)
	end
	check("the enchant itself", heard("LF fiery on my war axe", "Bea"):sub(1, 1), "1") gone("Bea")
	-- which one not said: invited at once; said in a word we do not know: asked
	check("LF enchanter", heard("LF enchanter, will tip nicely", "Cora"):sub(1, 1), "1") gone("Cora")
	check("LF enchanter mongoose: asked, not invited", heard("LF enchanter mongoose", "Dirk"), "0 1") gone("Dirk")
	check("the same in a whisper", heard("can you enchant mongoose on my sword?", "Egon", whisper), "0 1")
	check("and once they name one we have", heard("crusader then", "Egon", whisper):sub(1, 1), "1") gone("Egon")
	check("with a portal we have: invited", heard("LF port to stormwind and enchanter for mongoose", "Fay"):sub(1, 1), "1") gone("Fay")
	check("with a portal we cannot open: not invited", heard("LF port to darnassus and enchanter for mongoose", "Finn"):sub(1, 1), "0") gone("Finn")
	check("a portal we cannot open: nothing", heard("LF port to darnassus", "Flo"), "0 0") gone("Flo")
	-- nothing comes before the invitation
	local order, oldSound = {}, PlaySound
	PlaySound = function() order[#order + 1] = "sound" end
	local told
	BFF.Listen("NEW_REQUEST", function() if told then order[#order + 1] = "request" end end)
	BFF.Listen("DESK_CHANGED", function() if told then order[#order + 1] = "windows" end end)
	local real = InviteUnit
	InviteUnit = function(...) order[#order + 1] = "invite" return real(...) end
	told = true
	trade("WTB portal to stormwind", "Gus") advance(3)
	told = nil
	InviteUnit, PlaySound = real, oldSound
	check("the invitation is the first thing that happens", order[1], "invite")
	local n = 0 for _, what in ipairs(order) do if what == "invite" then n = n + 1 end end
	check("once", n, 1)
	gone("Gus")
	-- "invite anyway": nobody's place is looked at or looked up
	local looks, oldAllies, oldFriends = 0, C_RecentAllies, C_FriendList
	local function look() looks = looks + 1 end
	C_RecentAllies = { GetRecentAllyByFullName = look }
	C_FriendList = { GetFriendInfo = look, SendWho = look, GetNumWhoResults = look, GetWhoInfo = look }
	db.otherCity = "any"
	check("invite anyway", heard("WTB portal to stormwind from IF", "Hal"):sub(1, 1), "1") gone("Hal")
	db.auto = 1
	heard("WTB portal to stormwind", "Ida")
	n = #invites
	D.InviteClick(ticket("Ida"))
	check("a click invites at once", #invites - n, 1) gone("Ida")
	check("nothing looked up", looks, 0)
	C_RecentAllies, C_FriendList, db.otherCity, db.auto = oldAllies, oldFriends, nil, 2
end

do
	step("A whisper with a greeting and a place is an order; windows close when the customer or the request is gone")
	local D, W = BFF.Desk, BFF.ChatWindows
	local keep = {}
	for _, v in ipairs({ "style", "chatWindows", "chatOpen", "chatOrder", "chatLarge", "chatKeep" }) do keep[v] = db.ui[v] db.ui[v] = nil end
	db.open, db.auto, db.otherCity, db.approach, db.ui.style = true, 2, "any", { enchant = "whisper" }, "chat"
	W.Reset() advance(700)
	local n = #invites
	whisper("yo fiery, im at if", "Wim") advance(3)
	check("invited", invites[#invites] .. " " .. (#invites - n), "Wim-Market 1")
	check("for the enchant only", #ticket("Wim").lines .. " " .. tostring(ticket("Wim").lines[1].item), "1 weapon:fiery:")
	local function shown(who) for _, w in ipairs(W.Windows()) do if w.key == who:lower() then return true end end for _, w in ipairs(W.Cards()) do if w.key == who:lower() then return true end end return false end
	check("their window is there", shown("Wim"), true)
	D.Dismiss(ticket("Wim")) advance(1)
	check("dismissed by hand: it closes", shown("Wim"), false)
	whisper("hows it going", "Wes") join("Wes") advance(3)
	W.Open("Wes-Market") advance(1)
	check("opened by hand when they are in the group", shown("Wes"), true)
	leave("Wes") advance(2)
	check("closes when they leave", shown("Wes"), false)
	whisper("hows it going", "Wyn") W.Open("Wyn-Market") advance(60) D.Sweep() advance(700) D.Sweep() advance(20)
	check("a talk you opened yourself stays", shown("Wyn"), true)
	W.Reset()
	whisper("fiery weapon pls", "Wat") advance(3)
	check("waiting for them", shown("Wat"), true)
	advance(330) D.Sweep() advance(330) D.Sweep() advance(20)
	check("they never came and the request ran out", tostring(ticket("Wat")) .. " " .. tostring(shown("Wat")), "nil false")
	W.Reset()
	for v in pairs(keep) do db.ui[v] = keep[v] end
	db.ui.style, db.otherCity, db.approach = keep.style, nil, nil
end

do
	step("The addon names itself: once a day per customer, behind a few lines, whatever their own texts say")
	local D = BFF.Desk
	local function last() return (sentChat[#sentChat] or {}).text end
	db.open, db.auto, db.otherCity, db.sign, db.signed = true, 2, "any", nil, nil
	advance(700)
	local tail, ty = " (via Mage's BFF addon)", "thank you!"
	-- the invitation carries it, sent after the invitation itself; the advert never does
	local invited = #invites
	trade("LF portal to SW", "Sol") advance(3)
	check("in the invitation", last():sub(-#tail) == tail and last():find("inviting you", 1, true) ~= nil and #invites == invited + 1, true)
	check("nothing but the listed lines", BFF.Sign("ad", "WTS", "Sam-Market", "en") .. BFF.Sign("cannot", " sorry", "Sam-Market", "en"), "WTS sorry")
	join("Sol") advance(3)
	D.Tell(ticket("Sol"), "thanks") advance(4)
	check("they read it in the invitation: not in the thanks", last(), ty)
	-- their own wording, and the question that stands in for the invitation
	db.msg.en.invite = "yo {name}, come get your {service}"
	trade("LF portal to SW", "Sun") advance(3)
	check("their own invitation, and the name behind it", last():match("^yo Sun, come get your .*%(via Mage's BFF addon%)$") ~= nil, true)
	db.msg.en.invite = nil
	db.approach = { enchant = "whisper" }
	trade("LF enchanter", "Sue") advance(3)
	check("which enchant names Enchanter's BFF", last():match("^hey Sue, which enchant do you need%?.*%(via Enchanter's BFF addon%)$") ~= nil, true)
	local enTail = " (via Enchanter's BFF addon)"
	local order = { name = "Testenchant-Market", lines = { { service = "enchant", state = "ready", item = "weapon:crusader:" } } }
	check("enchant invite", BFF.Sign("invite", "Crusader", order, "en"), "Crusader" .. enTail)
	check("daily limit shared across services", BFF.Sign("whereTo", "where?", order.name, "en"), "where?")
	order.name, order.lines[1].done = "Testthanks-Market", true
	check("completed enchant", BFF.Sign("thanksParty", "merci", order, "fr"), "merci (via l'addon Enchanter's BFF)")
	check("enchant book without ticket", BFF.Sign("mats", "book", "Testbook-Market", "en", "enchant"), "book" .. enTail)
	check("preview in French", BFF.WithSignature("whatPiece", "où", "fr"), "où (via l'addon Enchanter's BFF)")
	check("custom signature left alone", BFF.WithSignature("whatEnchant", "Enchanter's BFF", "en"), "Enchanter's BFF")
	order.lines[2] = { service = "portal", state = "ready", item = "SW" }
	check("portal follows completed enchant", BFF.WithSignature("invite", "SW", "en", order), "SW" .. tail)
	check("enchant question in mixed order", BFF.WithSignature("whatEnchant", "which?", "en", order), "which?" .. enTail)
	check("other profession book", BFF.WithSignature("mats", "craft", "en", order, "craft"), "craft" .. tail)
	check("long enchant signature deferred", BFF.WithSignature("whatEnchant", ("a"):rep(255 - #tail), "en"), nil)
	db.approach = nil
	D.Dismiss(ticket("Sun")) D.Dismiss(ticket("Sue"))
	-- no room in the invitation: it stays one message, and the thanks carries it
	db.msg.en.invite = ("long "):rep(47) .. "{name}"
	local before = #sentChat
	trade("LF portal to SW", "Sid") advance(3)
	check("a long invitation stays one message", #sentChat - before .. " " .. tostring(last():find("Mage's BFF", 1, true)), "1 nil")
	db.msg.en.invite = nil
	check("the thanks is still due", BFF.Sign("thanksParty", ty, "Sid-Market", "en"), ty .. tail)
	D.Dismiss(ticket("Sid"))
	db.signed, db.sign = nil, nil
	leave("Sol") advance(700)
	db.msgOff.invite = true
	trade("LF portal to SW", "Sol") advance(3) join("Sol") advance(30)
	db.msgOff.invite = nil
	-- invited without a word: the thanks carries it, with their own wording too
	db.msg.en.thanksParty = "ty {name}, see you!"
	local n = #sentChat
	D.Tell(ticket("Sol"), "thanks") advance(4)
	check("their own text, and the name behind it", last(), "ty Sol, see you!" .. tail)
	check("one line", #sentChat - n, 1)
	D.Tell(ticket("Sol"), "thanks", nil, nil, true) advance(30) D.Tell(ticket("Sol"), "thanks", nil, nil, true) advance(4)
	check("once a day", last(), "ty Sol, see you!")
	db.msg.en.thanksParty = nil
	-- everybody in the group has read it
	trade("LF portal to SW", "Sky") advance(3) join("Sky") advance(3)
	db.signed = nil
	advance(30) D.Tell(ticket("Sol"), "thanks", nil, nil, true) advance(4)
	check("said to one", last():sub(-#tail), tail)
	advance(30) D.Tell(ticket("Sky"), "thanks") advance(4)
	check("the other one has read it too", last(), "Sky: " .. ty)
	leave("Sol") leave("Sky") advance(5)
	-- the next day, in French, named by themselves, too long, switched off
	local function sign(text, lang) return BFF.Sign("busy", text, "Sol-Market", lang) end
	check("the same day: no", sign("two minutes", "en"), "two minutes")
	db.signed.day = "20000101"
	check("the next day again, in French", sign("deux minutes", "fr"), "deux minutes (via l'addon Mage's BFF)")
	db.signed = nil
	check("their text names it already", sign("two minutes, Mage's BFF is on it", "en"), "two minutes, Mage's BFF is on it")
	db.signed = nil
	local long = ("word "):rep(48) .. "end"
	check("never a second message for it", sign(long, "en"), long)
	check("and it is still due", sign("two minutes", "en"), "two minutes" .. tail)
	db.signed, db.sign = nil, false
	check("switched off", sign("two minutes", "en"), "two minutes")
	-- another seller's copy of the addon reads such a line as no order
	for _, text in ipairs({ "thank you! (via Mage's BFF addon)", "merci ! (via l'addon Mage's BFF)", "hey Anna, inviting you for a portal to Stormwind - tips welcome (via Mage's BFF addon)", "hey Anna, which enchant do you need? - your mats, tips welcome (via Mage's BFF addon)", "salut Anna, je t'invite pour un portail pour Hurlevent - pourboire bienvenu (via l'addon Mage's BFF)", "Anna, your order is ready (via Mage's BFF addon)", "mats for Crusader: 4x Large Brilliant Shard 2x Righteous Orb (via Mage's BFF addon)",
		"hey Anna, inviting you for a portal to Stormwind - tips welcome", "hey Anna, which enchant do you need? - your mats, tips welcome", "salut Anna, je t'invite pour un portail pour Hurlevent - pourboire bienvenu",
		"hey Anna, which enchant do you need? - your mats, tips welcome (whisper !ench)",
		"LFW [Enchanting] (Book won't open? Whisper !ench) - RECOVERY + FIERY + REVELATION + INSIGHT - your mats - tips welcome - SW, IF, DARNA",
		"sorry Anna, can't do weapon Crusader: I don't have it", "sorry Anna, I don't have +8 strength - the closest I have is Enchant Bracer - Greater Strength (+7 str), want that one?" }) do
		for _, direct in ipairs({ true, false }) do
			local r = BFF.Radar.Read(text, direct)
			check("no order: " .. text, r and #r.lines or 0, 0)
		end
	end
	for _, text in ipairs({ "inviting you, need a port to sw", "hey, sorry to bother, can you do crusader?", "hey, can you do crusader? i don't have it yet", "sorry, can i get a portal to sw?" }) do
		local r = BFF.Radar.Read(text, true)
		check("still an order: " .. text, r and #r.lines or 0, 1)
	end
	db.otherCity = nil
end

do
	step("Every whispered enchant gets an answer: by its name, misspelt, and after we asked")
	local D = BFF.Desk
	db.open, db.auto, db.otherCity, db.approach = true, 2, "any", { enchant = "whisper" }
	advance(700)
	local function say(msg, who, how) -- what we answer: the whispers, and whether they were invited
		local c, n = #sentChat, #invites;
		(how or whisper)(msg, who) advance(4)
		local out = {}
		for j = c + 1, #sentChat do if sentChat[j].kind == "WHISPER" then out[#out + 1] = sentChat[j].text end end
		return table.concat(out, " / ") .. (#invites > n and " (invited)" or "")
	end
	check("a real whisper of 12 Dec", say("hey, can you do supewrior impact? your mats", "Zob"), "sorry Zob, can't do superior impact: I don't have it")
	check("said once", say("superior impact?", "Zob"), "")
	-- "which enchant do you need?": every answer to it gets one from us
	check("asked which", say("LF enchanter", "Zoa", trade), "hey Zoa, which enchant do you need? - your mats, tips welcome (whisper !ench)")
	check("one we lack: told so", say("demonslaying", "Zoa"), "sorry Zoa, can't do weapon Demonslaying: I don't have it")
	check("the next one we lack too", say("ok lifestealing?", "Zoa"), "sorry Zoa, can't do weapon Lifestealing: I don't have it")
	check("and one we have: invited", say("crusader then", "Zoa"):find("(invited)", 1, true) ~= nil, true)
	-- which piece
	check("asked which", say("LF enchanter", "Zoe", trade), "hey Zoe, which enchant do you need? - your mats, tips welcome (whisper !ench)")
	check("a stat several pieces carry: which piece, not invited yet", say("greater strength", "Zoe"), "hey Zoe, greater strength for which piece? I have it for bracer - your mats, tips welcome")
	local got = say("bracers pls, im at if", "Zoe")
	check("the piece alone is the answer", tostring(ticket("Zoe").lines[1].item) .. " " .. #ticket("Zoe").lines .. " " .. tostring(got:find("(invited)", 1, true) ~= nil), "bracer:strength:greater 1 true")
	check("asked again", say("can you do greater strength?", "Zom"), "hey Zom, greater strength for which piece? I have it for bracer - your mats, tips welcome")
	check("a piece we lack it for: told so, with the closest", say("gloves", "Zom"):match("^sorry Zom") ~= nil, true)
	-- never more than three refusals in one visit
	for _, m in ipairs({ "demonslaying", "lifestealing", "icy chill" }) do say(m, "Zon") end
	check("three refusals are enough", say("unholy weapon?", "Zon"), "")
	for _, w in ipairs({ "Zob", "Zoa", "Zoe", "Zom", "Zon" }) do if ticket(w) then D.Dismiss(ticket(w)) end end
	db.otherCity, db.approach = nil, nil
end

do
	step("A whisper from somebody we took, without an invitation waiting for them: invited again")
	local D = BFF.Desk
	db.open, db.auto, db.otherCity, db.approach = true, 3, "any", { enchant = "whisper" }
	ERR_DECLINE_GROUP_S, ERR_ALREADY_IN_GROUP_S = "%s declines your group invitation.", "%s is already in a group."
	local Q = "cant you do crusader?" -- (a real whisper of 12 Dec was "cant you do 8 stam on chest and 7 stam on boots")
	local function says(who, msg, how) local n, c = #invites, #sentChat;(how or whisper)(msg, who) advance(2) return #invites - n, #sentChat - c end
	advance(900)
	check("out of the blue", says("Una", Q), 1)
	check("their invitation is still waiting: not twice", (says("Una", "crusader pls")), 0)
	fire("CHAT_MSG_SYSTEM", "Una-Market declines your group invitation.") advance(1)
	local n, said = says("Una", Q)
	check("declined, then a whisper: invited again, nothing said", n .. " " .. said, "1 0")
	fire("CHAT_MSG_SYSTEM", "Una-Market is already in a group.") advance(1)
	check("in another group, then a whisper", (says("Una", Q)), 1)
	fire("CHAT_MSG_SYSTEM", "Una-Market is already in a group.") advance(1)
	check("or just 'inv pls'", (says("Una", "inv pls")), 1)
	fire("CHAT_MSG_SYSTEM", "Una-Market is already in a group.") advance(1)
	check("repeating it in public: left alone", (says("Una", "LF enchanter crusader", trade)), 0)
	advance(130)
	check("the invitation ran out, then a whisper", (says("Una", Q)), 1)
	D.Dismiss(ticket("Una"))
	-- away from keyboard
	local oldAfk = UnitIsAFK
	local afk = true
	function UnitIsAFK() return afk end
	fire("PLAYER_FLAGS_CHANGED", "player")
	check("away: listed, not invited", (says("Uma", Q)) .. " " .. ticket("Uma").stage, "0 lead")
	BFF.ChatWindows.Open("Uma-Market")
	check("their window says why", BFFChat.key .. " " .. BFFChat.stage.text, "uma " .. BFF.L["You are AFK: not invited"])
	check("a public one as well", (says("Ulf", "LF enchanter crusader", trade)), 0)
	local before = #invites
	afk = false
	fire("PLAYER_FLAGS_CHANGED", "player") advance(1)
	check("back: who whispered is invited, the public one is not", (#invites - before) .. " " .. ticket("Uma").stage .. " " .. ticket("Ulf").stage, "1 coming lead")
	D.Dismiss(ticket("Uma")) D.Dismiss(ticket("Ulf"))
	afk = true fire("PLAYER_FLAGS_CHANGED", "player")
	says("Uwe", Q) advance(200)
	before = #invites
	afk = false fire("PLAYER_FLAGS_CHANGED", "player") advance(1)
	check("too long ago: yours to decide", #invites - before, 0)
	D.Dismiss(ticket("Uwe"))
	UnitIsAFK, db.otherCity, db.approach = oldAfk, nil, nil
	advance(60)
end

do
	step("One thing we surely have is enough to invite; a guess alone is asked about")
	local D = BFF.Desk
	db.open, db.auto, db.otherCity, db.approach, db.guess = true, 3, "any", { enchant = "whisper" }, nil
	local keep, book = BFFEnchantCharDB.recipes, {}
	for id, r in pairs(keep) do book[id] = r end
	for i, r in ipairs({ { "Chest - Superior Stamina", "a chest piece to increase Stamina by 8" }, { "Boots - Minor Stamina", "boots to increase Stamina by 1" },
		{ "Boots - Lesser Stamina", "boots to increase Stamina by 3" }, { "Boots - Stamina", "boots to increase Stamina by 5" },
		{ "Boots - Greater Stamina", "boots to increase Stamina by 7" }, { "Chest - Greater Stats", "a chest piece to increase all stats by 4" } }) do
		book[995000 + i] = { name = "Enchant " .. r[1], desc = "Permanently enchant " .. r[2] .. ".", reagents = {} }
	end
	BFFEnchantCharDB.recipes = book
	local function says(who, msg, how) -- invited or not, then what we whispered
		local n, c = #invites, #sentChat;
		(how or whisper)(msg, who) advance(2)
		local out = {}
		for j = c + 1, #sentChat do if sentChat[j].kind == "WHISPER" then out[#out + 1] = sentChat[j].text end end
		return (#invites > n and "INVITED " or "") .. table.concat(out, " / ")
	end
	local function items(who)
		local out = {}
		for _, l in ipairs(ticket(who).lines) do out[#out + 1] = tostring(l.item) .. (l.guess and "?" or "") end
		return table.concat(out, " ")
	end
	advance(900)
	-- a real whisper of 12 Dec: no number for the boots, and it was left alone
	local said = says("Yan", "can you do 8 stam on chest and stam on boots? 1g tip i got mats")
	check("a real whisper: invited", said:sub(1, 8), "INVITED ")
	check("both on the order, the strongest boots we have", items("Yan"), "chest:stamina:superior boots:stamina:greater")
	check("both named", said, "INVITED hey Yan, inviting you for chest +8 stamina and boots +7 stamina - your mats, tips welcome")
	check("one stat for two pieces", says("Yve", "can you do stam to chest and boots"):sub(1, 7) .. " " .. items("Yve"), "INVITED chest:stamina:superior boots:stamina:greater")
	-- one clear, one we can only guess
	said = says("Yul", "can you do 8 stam on chest and 6 stats chest?")
	check("one clear, one a guess: invited", said:sub(1, 7) .. " " .. items("Yul"), "INVITED chest:stamina:superior chest:stats:greater?")
	check("only the clear one is promised, the other number said", said,
		"INVITED hey Yul, I can do the chest +8 stamina, not the chest +6 all stats (I have chest +4 all stats) - inviting you, your mats, tips welcome")
	check("the same in public", says("Yma", "LF enchanter 8 stam chest and 6 stats chest", trade):sub(1, 7), "INVITED")
	-- only a guess: the user's choice, "whisper" unless set otherwise
	local ASK = "hey %s, is chest +4 all stats the one you need? - your mats, tips welcome"
	check("only a guess: asked", says("Yas", "can you do 6 stats chest?"), ASK:format("Yas"))
	check("still a guess in the list", items("Yas") .. " " .. ticket("Yas").stage, "chest:stats:greater? lead")
	check("not asked twice", says("Yas", "can you do 6 stats chest?"), "")
	check("a yes: invited", says("Yas", "yes pls") .. items("Yas"), "INVITED chest:stats:greater")
	check("in public too", says("Yon", "LF enchanter 6 stats chest", trade), ASK:format("Yon"))
	check("perhaps a sword of that name: nothing is asked in public", says("Yip", "WTB fiery sword", trade), "")
	D.SetGuess("enchant", "nothing")
	check("set to do nothing", says("Yeo", "LF enchanter 6 stats chest", trade) .. "|" .. says("Yeb", "can you do 6 stats chest?"), "|")
	check("and the Desk says why", D.WhyNot(ticket("Yeb")), BFF.L["Not sure which one they mean: you decide."])
	check("one clear, one a guess: invited all the same", says("Yog", "8 stam on chest and 6 stats chest?"):sub(1, 7), "INVITED")
	D.SetGuess("enchant", "both")
	check("set to invite and whisper", says("Yam", "can you do 6 stats chest?"),
		"INVITED hey Yam, is chest +4 all stats the one you need? inviting you - your mats, tips welcome")
	check("a yes clears the doubt", says("Yam", "yes") .. items("Yam"), "chest:stats:greater")
	D.SetGuess("enchant", "whisper")
	check("the default is not saved", next(db.guess), nil)
	for _, w in ipairs({ "Yan", "Yve", "Yul", "Yma", "Yas", "Yon", "Yip", "Yeo", "Yeb", "Yog", "Yam" }) do if ticket(w) then D.Dismiss(ticket(w)) end end
	BFFEnchantCharDB.recipes = keep
	db.otherCity, db.approach, db.guess = nil, nil, nil
	advance(60)
end

do
	step("The conversation windows: one block, small, in order, green for the group")
	local D, W, Ch = BFF.Desk, BFF.ChatWindows, BFF.Chats
	for _, t in ipairs({ unpack(BFF.queue.tickets) }) do D.Dismiss(t) end
	while party[1] do leave(party[1]) end
	advance(400)
	W.Reset()
	for _, k in ipairs({ "chatOpen", "chatOrder", "chatLarge", "chatSize", "chatAt", "chatVia", "chatKeep", "chatCombat" }) do db.ui[k] = nil end
	db.ui.style, db.ui.chatWindows, db.open = "chat", "separate", true
	local over, fight = nil, false
	local oldFight = InCombatLockdown
	function InCombatLockdown() return fight end
	-- windows and cards that remember where they were put
	local function at(f) return f.at.x .. "," .. f.at.y end
	local function names(list) local o = {} for i, f in ipairs(list) do o[i] = f.key:match("^%a+") end return table.concat(o, " ") end
	local function win(who) for _, w in ipairs(W.Windows()) do if w.key:find("^" .. who) then return w end end end
	local function card(who) for _, w in ipairs(W.Cards()) do if w.key:find("^" .. who) then return w end end end

	-- asked in this order; two of them join
	whisper("crusader pls", "Aria") whisper("portal to sw pls", "Bert") whisper("crusader pls", "Cora") whisper("portal to if pls", "Drew")
	for _, n in ipairs({ "Aria", "Bert", "Cora", "Drew" }) do W.Add(n .. "-Market") end
	advance(2)
	check("four customers, four windows", #W.Windows(), 4)
	check("small ones", tostring(W.Windows()[1].small) .. tostring(W.Windows()[1].box.shown) .. tostring(W.Windows()[1].quick[1].shown), "truefalsefalse")
	check("the same service together, whoever asked first on top of it", names(W.Windows()), "bert drew aria cora")
	join("Cora") join("Drew") advance(2)
	check("who is in the group comes first", names(W.Windows()), "drew cora bert aria")
	check("and knows it", tostring(win("drew").inGroup) .. tostring(win("bert").inGroup), "truefalse")
	local x = win("drew").at.x
	check("one column", tostring(win("cora").at.x == x and win("bert").at.x == x and win("aria").at.x == x), "true")
	check("each under the one before it", tostring(win("drew").at.y > win("cora").at.y and win("cora").at.y > win("bert").at.y and win("bert").at.y > win("aria").at.y), "true")
	check("on the right side", x > 800, true)

	-- moving: wherever one is dropped, the block goes
	local function drop(f, dx, dy)
		f.GetLeft, f.GetTop = function() return f.at.x + dx end, function() return 900 + f.at.y + dy end
		f.moving = true
		f.scripts.OnDragStop(f)
		f.GetLeft, f.GetTop = nil, nil
	end
	local was = { x = win("drew").at.x, y = win("drew").at.y }
	drop(win("cora"), -300, -100)
	check("dragged by the second: all of them go along", at(win("drew")), (was.x - 300) .. "," .. (was.y - 100))
	W.Arrange()
	check("and stay there", at(win("drew")), (was.x - 300) .. "," .. (was.y - 100))
	for _, n in ipairs({ "Aria", "Bert", "Cora" }) do D.Dismiss(ticket(n)) W.Close(BFF.Chats.Key(n .. "-Market")) end
	leave("Cora") advance(2)
	check("one window left", names(W.Windows()), "drew")
	local d = win("drew")
	local left, top = d.at.x, d.at.y
	drop(d, -700, -500)
	check("a single window goes where it is dropped, both ways", at(d), (left - 700) .. "," .. (top - 500))
	D.Restage(ticket("Drew")) BFF.Signal("DESK_CHANGED") advance(2)
	check("and is still there after the next thing happens", at(d), (left - 700) .. "," .. (top - 500))
	-- near the bottom: the block moves up as far as it must, and back
	whisper("portal to sw pls", "Esme") W.Add("Esme-Market") whisper("portal to sw pls", "Fred") W.Add("Fred-Market") advance(2)
	local lowest = 0
	for _, w in ipairs(W.Windows()) do lowest = math.min(lowest, w.at.y - w.h) end
	check("nothing under the edge of the screen", lowest >= -900, true)
	db.ui.chatAt = nil
	W.Arrange()

	-- large and small
	local e = win("esme")
	e.sizer.scripts.OnClick()
	check("large: the chat and the quick replies", tostring(win("esme").small) .. tostring(win("esme").box.shown) .. tostring(win("esme").quick[1].shown), "falsetruetrue")
	check("the others stay small", tostring(win("drew").small), "true")
	win("esme").sizer.scripts.OnClick()
	check("small again", tostring(win("esme").small) .. tostring(win("esme").via.shown), "truefalse")
	db.ui.chatLarge = true W.ApplyLook()
	check("the setting: they start large", tostring(win("drew").small), "false")
	db.ui.chatLarge = nil W.ApplyLook()

	-- what they said, on the small window
	whisper("where are you", "Esme") advance(1)
	check("the last line shows", win("esme").last.text.text:find("where are you", 1, true) ~= nil, true)
	check("and counts as unread", BFF.Chats.Unread(win("esme").key) > 0, true)
	win("esme").last.scripts.OnClick()
	check("a click opens the conversation, read", tostring(win("esme").small) .. BFF.Chats.Unread(win("esme").key), "false0")
	win("esme").sizer.scripts.OnClick()

	-- "Dismiss" on the small window: the order and the window, nothing said; the next one is not hit by a double click
	local said = #sentChat
	whisper("portal to sw pls", "Hans") W.Add("Hans-Market") whisper("portal to sw pls", "Ines") W.Add("Ines-Market") join("Ines") advance(2)
	said = #sentChat
	check("on the small ones only", tostring(win("hans").dismiss.shown), "true")
	win("hans").sizer.scripts.OnClick()
	check("large has its own row of buttons", tostring(win("hans").dismiss.shown), "false")
	win("hans").sizer.scripts.OnClick()
	win("hans").dismiss.scripts.OnClick(win("hans").dismiss)
	check("dismissed: no order, no window", ticket("Hans") == nil and win("hans") == nil, true)
	win("ines").dismiss.scripts.OnClick(win("ines").dismiss)
	check("the second half of a double click does nothing", ticket("Ines") ~= nil and win("ines") ~= nil, true)
	advance(1)
	win("ines").dismiss.scripts.OnClick(win("ines").dismiss)
	check("someone in the group too", ticket("Ines") == nil and win("ines") == nil, true)
	check("nothing said to them", #sentChat, said)
	advance(1)
	leave("Ines") advance(2)
	whisper("portal to sw pls", "Jana") W.Add("Jana-Market") advance(2)
	local shift = IsShiftKeyDown
	function IsShiftKeyDown() return true end
	win("jana").dismiss.scripts.OnClick(win("jana").dismiss)
	IsShiftKeyDown = shift
	whisper("portal to if pls", "Jana") advance(1)
	check("shift-click: never shown again", ticket("Jana") == nil and win("jana") == nil, true)
	check("the others are untouched", names(W.Windows()), "drew esme fred")

	-- one customer at a time
	db.ui.chatOpen = "one" W.ApplyLook()
	check("one window", #W.Windows() .. " " .. #W.Cards(), "1 2")
	check("the one in the group", names(W.Windows()), "drew")
	local y0 = W.Windows()[1].at.y
	card("fred").scripts.OnClick(card("fred"))
	check("a click on a line opens that one instead, in the same place", names(W.Windows()) .. " " .. tostring(W.Windows()[1].at.y == y0), "fred true")
	D.Dismiss(ticket("Fred")) W.Close(BFF.Chats.Key("Fred-Market")) advance(2)
	check("closed: the next one takes the place", names(W.Windows()), "drew")
	db.ui.chatOpen = nil W.ApplyLook()

	-- the mouse is on them: nothing moves; somebody new goes to the end
	local before = at(win("drew")) .. " " .. at(win("esme"))
	win("drew").IsMouseOver = function() return true end
	over = win("drew")
	whisper("portal to if pls", "Gus") join("Gus") W.Add("Gus-Market") advance(1)
	check("nothing moved under the mouse", at(win("drew")) .. " " .. at(win("esme")), before)
	check("the new one is a line at the end", names(W.Cards()), "gus")
	over.IsMouseOver = nil
	advance(2)
	check("then it has its place", names(W.Windows()) .. " " .. #W.Cards(), "drew gus esme 0")

	-- a fight: the windows are left alone
	fight = true
	local shown = #W.Windows()
	leave("Gus") advance(2)
	check("who leaves during a fight is closed after it", #W.Windows(), shown)
	W.Size(win("drew"))
	check("no change of size in a fight", tostring(win("drew").small), "true")
	fight = false
	fire("PLAYER_REGEN_ENABLED") advance(2)
	check("after it: closed, and large", names(W.Windows()) .. tostring(win("drew").small), "drew esmefalse")

	-- whisper or party chat
	d = win("drew")
	local function last() return sentChat[#sentChat].kind .. " " .. sentChat[#sentChat].text end
	local function typed(f, text) f.box:SetText(text) f.box.scripts.OnEnterPressed(f.box) advance(1) end
	typed(d, "one sec")
	check("in the group: party chat", last(), "PARTY one sec")
	local real, menu = BFF.UI.OpenMenu, nil
	BFF.UI.OpenMenu = function(_, options) menu = options end
	d.via.scripts.OnClick(d.via)
	menu[1].pick()
	typed(d, "just for you")
	check("whisper chosen: whispered", last(), "WHISPER just for you")
	d.quick[1].scripts.OnClick(d.quick[1]) advance(1)
	check("the quick replies too", sentChat[#sentChat].kind, "WHISPER")
	d.via.scripts.OnClick(d.via)
	menu[2].pick()
	typed(d, "back here")
	check("and back to the group", last(), "PARTY back here")
	e = win("esme")
	e.sizer.scripts.OnClick()
	e = win("esme")
	e.via.scripts.OnClick(e.via)
	menu[2].pick()
	typed(e, "hello")
	check("not in the group: whispered, whatever is chosen", last(), "WHISPER hello")
	db.ui.chatVia = "w"
	check("the setting: always whispered", Ch.Route("Gus-Market") .. Ch.Route("Drew-Market"), "wp")
	db.ui.chatVia, BFF.UI.OpenMenu = nil, real

	-- no two share a window, whatever comes and goes
	for i = 1, 14 do
		local n = "Pal" .. string.char(96 + i)
		whisper("portal to sw pls", n) W.Add(n .. "-Market")
	end
	advance(3)
	local seen, twice, off = {}, false, false
	for _, list in ipairs({ W.Windows(), W.Cards() }) do
		for _, f in ipairs(list) do
			twice = twice or seen[at(f)] or false
			seen[at(f)] = true
			if f.at.x < 0 or f.at.x + 360 > 1600 or f.at.y > 0 then off = true end
		end
	end
	check("sixteen conversations: all somewhere, none on top of another", (#W.Windows() + #W.Cards()) .. tostring(twice) .. tostring(off), "16falsefalse")
	W.Reset()
	step("Closing a customer chat during combat")
	local function closeX(f) f.close.scripts.OnClick(f.close, "LeftButton") end
	W.Add("Esme-Market")
	W.Open("Drew-Market")
	local small, large, order = win("esme"), win("drew"), ticket("Drew")
	check("both sizes, with a customer order", small.small and not large.small and order ~= nil, true)
	fight = true
	W.Add("Drew-Market") W.Add("Esme-Market") W.Add("Ivy-Market")
	closeX(small)
	check("small X closes only that conversation immediately", names(W.Windows()), "drew")
	closeX(large)
	check("large X closes immediately, new arrival waits", #W.Windows() + #W.Cards(), 0)
	check("X keeps the order", ticket("Drew"), order)
	BFF.Signal("DESK_CHANGED")
	fight = false
	fire("PLAYER_REGEN_ENABLED") advance(1)
	check("only the new chat opens at the end of combat", names(W.Windows()), "ivy")
	closeX(win("ivy"))
	W.Open("Drew-Market")
	check("order can be reopened in a reused window", names(W.Windows()), "drew")
	W.Reset()
	db.ui.chatWindows = "tabs"
	W.Open("Drew-Market") W.Open("Esme-Market")
	fight = true
	W.Add("Drew-Market")
	closeX(BFFChat)
	check("the tabbed window closes immediately", BFFChat:IsShown(), false)
	fight = false
	fire("PLAYER_REGEN_ENABLED")
	check("old tab updates do not bring it back", BFFChat:IsShown(), false)
	W.Open("Drew-Market")
	check("can reopen the window with the other tab intact", BFFChat:IsShown() and BFFChat.tabs[2].shown, true)
	fight, db.ui.chatCombat = true, true
	closeX(BFFChat)
	W.Add("Ivy-Market")
	check("a closed protected window stays hidden even with combat updates enabled", BFFChat:IsShown(), false)
	fight, db.ui.chatCombat = false, nil
	fire("PLAYER_REGEN_ENABLED")
	check("a new customer still gets their tab when combat ends", BFFChat:IsShown() and BFFChat.key, Ch.Key("Ivy-Market"))
	W.Reset()
	for _, t in ipairs({ unpack(BFF.queue.tickets) }) do D.Dismiss(t) end
	while party[1] do leave(party[1]) end
	InCombatLockdown = oldFight
	db.ui.style, db.ui.chatWindows = "desk", "tabs"
end

print("\nsmoke ok (" .. locale .. ")")
