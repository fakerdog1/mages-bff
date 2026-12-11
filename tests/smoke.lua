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
function CreateFrame(kind, name) local f = widget() frames[#frames + 1] = f if name then _G[name] = f end return f end
UIParent, UISpecialFrames, SlashCmdList = widget(), {}, {}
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
	if unit == "player" then return "Polymorph" end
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
function GetRealZoneText() return "Ironforge" end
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

step("Not the group leader: a click suggests the invite to the leader, nothing goes out on its own")
do
	local lead, i1 = UnitIsGroupLeader, #invites
	UnitIsGroupLeader = function() return false end
	join("Xan") -- someone else's group
	trade("LF portal to SW", "Yul")
	check("no automatic invite when not the leader", #invites, i1)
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
check("ribbon shows the order", (BFFChat.want.text or ""):find(locale == "frFR" and "Hurlevent" or "Stormwind", 1, true) ~= nil, true)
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
fire("CHAT_MSG_PARTY_LEADER", "one sec, grabbing runes", "Polymorph-Market") advance(1)
local yl = BFF.Chats.Lines("Yan-Market")
check("logged as mine, in group", yl[#yl].mine and yl[#yl].where == "p" and yl[#yl].text, "one sec, grabbing runes")
-- two in the group: a line that names one goes to that one; an answer to the only one who spoke goes to them;
-- anything else to both, as said to the group; never to someone who is not in the group
trade("LF portal to SW", "Zed") join("Zed")
advance(5)
local function last(name) local l = BFF.Chats.Lines(name) return l[#l] or {} end
fire("CHAT_MSG_PARTY_LEADER", "zed trade me pls", "Polymorph-Market") advance(1)
check("named: theirs", last("Zed-Market").text == "zed trade me pls" and last("Zed-Market").where, "p")
check("named: not the other's", last("Yan-Market").text ~= "zed trade me pls", true)
fire("CHAT_MSG_PARTY", "where are you?", "Yan-Market") advance(1)
fire("CHAT_MSG_PARTY_LEADER", "next to the bank", "Polymorph-Market") advance(1)
check("an answer to the one who spoke", last("Yan-Market").text == "next to the bank" and last("Yan-Market").where, "p")
check("not to the other", last("Zed-Market").text ~= "next to the bank", true)
advance(90)
fire("CHAT_MSG_PARTY_LEADER", "portal up in a sec", "Polymorph-Market") advance(1)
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
for _, text in ipairs(thanks) do fire("CHAT_MSG_PARTY_LEADER", text, "Polymorph-Market") end
advance(1)
check("each thank you in its own conversation", (last("Yan-Market").text or "") .. " | " .. (last("Zed-Market").text or ""), "Yan: " .. ty .. " | Zed: " .. ty)
advance(90)
BFF.Chats.Quick("Zed-Market", "omw")
for _ = 1, 3 do advance(1) end
check("a quick reply from Zed's window goes out in party", sentChat[#sentChat].kind .. " " .. sentChat[#sentChat].text, "PARTY omw")
fire("CHAT_MSG_PARTY_LEADER", "omw", "Polymorph-Market") advance(1)
check("and is filed under Zed only, no name needed", tostring(last("Zed-Market").text == "omw" and last("Zed-Market").where) .. " " .. tostring(last("Yan-Market").text == "omw"), "p false")
leave("Zed")
fire("CHAT_MSG_PARTY_LEADER", "bye all", "Polymorph-Market") advance(1)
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
check("the one-line ribbon button stays hidden for a list", BFFChat.link.shown, false)
local before = #sentChat
BFFChatRow2.link.scripts.OnClick(BFFChatRow2.link)
check("a click sends that recipe's link to the customer", #sentChat == before + 1 and sentChat[#sentChat].text, BFFChatRow2.link.link)
check("it is the recipe link", (BFFChatRow2.link.link or ""):find("|Henchant:", 1, true) ~= nil, true)
BFF.Desk.RemoveLine(fi, fi.lines[2])
check("removed again", #fi.lines, 1)
BFF.ChatWindows.Open("Finn-Market")
check("one enchant: the button sits on the ribbon", BFFChat.link.shown, true)
GetSpellLink = nil
BFF.ChatWindows.Open("Finn-Market")
check("no link to give: no button", BFFChat.link.shown, false)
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
	net("1^R^Polymorph^Quirin-Market^portal^IF", "Mara")
	check("a referral for something we were not asked: ignored", ticket("Quirin"), nil)
	net("1^Q^780^portal^SW^Ironforge", "Mara")
	advance(3)
	net("1^R^Someone^Quirin-Market^portal^SW", "Mara")
	check("a referral for another seller: not ours", ticket("Quirin"), nil)
	net("1^R^Polymorph^Quirin-Market^portal^SW", "Mara")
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
	fire("CHAT_MSG_ADDON", "BFF", "1^R^Polymorph Grey^Tessa Vale^portal^SW", "CHANNEL", "Mara Stone")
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
	net("1^R^Polymorph^Quentin-Market^portal^SW", "Mara")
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
	whisperNet("1^R^Polymorph^Vera-Market^portal^SW", "Zed-Market")
	advance(2)
	t = ticket("Vera")
	check("by hand from our circle: on the Desk", j(t ~= nil, t and t.lines[1].item), j(true, "SW"))
	check("and their addon hears it was taken", lastWhisper(), "BFF|1^K^Vera-Market|WHISPER|Zed-Market")
	fresh("Vera")
	whisperNet("1^R^Polymorph^Walt-Market^portal^SW", "Kim-Market")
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
	whisperNet("1^R^Polymorph^Uma-Market^portal^SW", "Zed-Market")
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
end

step("Can't do: one answer, the closest enchant offered, no window until they write back")
do
	advance(400)
	db.ui.chatWindows, db.ui.style = "separate", "chat"
	BFF.ChatWindows.Reset()
	local function lastTo(who)
		for i = #sentChat, 1, -1 do
			if sentChat[i].kind == "WHISPER" and tostring(sentChat[i].target):find(who, 1, true) then return sentChat[i].text end
		end
	end
	-- an enchant we do not have, a near one we do: "want +9 str on bracers", we know +7
	whisper("want +9 str on bracers", "Zara")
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
	check("a portal we cannot do: no window", #BFF.ChatWindows.Windows(), 0)
	whisper("ah ok thx anyway", "Xena")
	check("their reply opens it", #BFF.ChatWindows.Windows(), 1)
	-- an offer they turn down stays an offer turned down
	whisper("want +9 str on bracers", "Wade")
	whisper("no, only +9", "Wade")
	check("no is not yes", ticket("Wade").lines[1].item, "bracer:strength:superior")
	BFF.Desk.Dismiss(ticket("Yann")) BFF.Desk.Dismiss(ticket("Xena")) BFF.Desk.Dismiss(ticket("Wade"))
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
	whisper("Hey, I'd like " .. link(13937, "Enchant 2H Weapon - Greater Impact") .. " please, Im in SW", "Hal")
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
	check("no piece, no number: our necklace only a guess", u and u.lines[1] and u.lines[1].guess, true)
	check("a guess: nobody invited", #invites, inv)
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
	for _, l in ipairs(v and v.lines or {}) do items[#items + 1] = l.item .. (l.guess and "?" or "") end
	check("both lines kept", table.concat(items, ", "), "neck:spellpower:?, weapon:crusader:")
	check("a guess in the ticket: nobody invited", #invites, inv)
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

print("\nsmoke ok (" .. locale .. ")")
