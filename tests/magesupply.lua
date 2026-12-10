-- Mage supply and scrolls against a stand-in for the WoW API (the stub follows tests/smoke.lua): an order larger
-- than one trade, the gift after a big tip, the conjure plan with a fake mana pool, the raid share, the lockbox and
-- come-to-you requests.  Run:  lua5.1 tests/magesupply.lua [frFR]
local locale = arg[1] or "enUS"
local frames, timers, clock = {}, {}, 1000
local sentChat, trades, picked = {}, {}, nil
local party, tradePartner, money, targetMoney, tradeItems, bags = {}, nil, 100000, 0, {}, {}
local mana, guild, scrolls, resting, near = 1000, {}, {}, true, false
local COST = { [5505] = 120, [587] = 60 }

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
function UnitIsAFK() return false end
GameTooltip, TradeFrame = widget(), widget()
TradeFrame.shown = false
local printed = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed + 1] = m print("  chat> " .. m) end }
function GetLocale() return locale end
function GetTime() return clock end
function time() return 1796600000 + clock end
function date(f) return f == "%H:%M" and "12:00" or "2026-12-07" end
function geterrorhandler() return function(e) error(e, 0) end end
C_Timer = { After = function(d, fn) timers[#timers + 1] = { at = clock + d, fn = fn } end, NewTicker = function() end }
local function advance(seconds)
	for _ = 1, math.floor(seconds * 10 + 0.5) do -- in tenths, so a timer set by a timer runs in its turn
		clock = clock + 0.1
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
function IsInGuild() return true end
function UnitIsInMyGuild(unit) return guild[UnitName(unit) or ""] or false end
function UnitInRaid() return nil end
function UnitPower() return mana end
function UnitPowerMax() return 2000 end
function GetSpellPowerCost(id) return { { type = 0, name = "MANA", cost = COST[id] or 100 } } end
function IsResting() return resting end
function CheckInteractDistance() return near end
function GetItemSpell(id) if id == 277492 then return "Khadgar's Unlocking", 990277 elseif id == 213548 then return "Liminal Passage", 990213 end end
function GetNumGroupMembers() return #party + 1 end
function GetRealZoneText() return "Ironforge" end
function GetRealmName() return "Market" end
function Ambiguate(n) return (n:gsub("%-.*", "")) end
local KNOWN = { [10059] = true, [11416] = true, [3561] = true, [3562] = true, [5504] = true, [5505] = true, [587] = true }
local NAMES = { [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge", [5504] = "Conjure Water", [587] = "Conjure Food", [3561] = "Teleport: Stormwind" }
function IsSpellKnown(id) return KNOWN[id] or false end
function IsUsableSpell() return true, false end
function GetSpellInfo(id) return NAMES[id] end
function InCombatLockdown() return false end
function IsShiftKeyDown() return false end
function PlaySound() end
function GetBindingKey() return "F5" end
function GetBindingText(k) return k end
function SendChatMessage(text, kind, _, target) sentChat[#sentChat + 1] = { text = text, kind = kind, target = target } print(("  %s%s: %s"):format(kind, target and (" " .. tostring(target)) or "", text)) end
function InviteUnit() end
function UninviteUnit() end
function InitiateTrade(unit) trades[#trades + 1] = UnitName(unit) end
function GetMoney() return money end
function GetItemCount(id) if id == 277492 or id == 213548 then return scrolls[id] or 0 end return 7 end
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
	GetContainerNumFreeSlots = function(bag)
		if bag ~= 0 then return 0 end
		local n = 16
		for _ in pairs(bags) do n = n - 1 end
		return n
	end,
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
local checks = 0
local function check(what, got, want)
	checks = checks + 1
	if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end
local function has(what, text, part)
	checks = checks + 1
	if not tostring(text):find(part, 1, true) then error(("%s: '%s' does not contain '%s'"):format(what, tostring(text), part), 2) end
end
local function step(title) print("\n== " .. title) end
local function join(name) party[#party + 1] = name fire("GROUP_ROSTER_UPDATE") end
local function leave(name) for i, n in ipairs(party) do if n == name then table.remove(party, i) end end fire("GROUP_ROSTER_UPDATE") end
local function whisper(msg, who) fire("CHAT_MSG_WHISPER", msg, who .. "-Market") advance(2) end
local function stock(id, n)
	for slot = 1, 16 do
		if n > 0 and not bags[slot] then bags[slot] = { id = id, count = 20 } n = n - 1 end
	end
	fire("BAG_UPDATE_DELAYED")
end
local function empty() bags = {} fire("BAG_UPDATE_DELAYED") end
local function openTrade(name) tradePartner, TradeFrame.shown, tradeItems = name, true, {} fire("TRADE_SHOW") advance(3) end
local function completeTrade(pays)
	targetMoney = pays
	fire("TRADE_MONEY_CHANGED")
	advance(3)
	fire("TRADE_PLAYER_ITEM_CHANGED")
	fire("UI_INFO_MESSAGE", 1, "Trade complete.")
	money = money + pays
	for slot, b in pairs(bags) do if b.locked then bags[slot] = nil end end
	TradeFrame.shown, tradePartner, tradeItems, targetMoney = false, nil, {}, 0
	fire("TRADE_CLOSED")
	advance(3)
end
local function inWindow() local n = 0 for _ in pairs(tradeItems) do n = n + 1 end return n end
local function ticket(name) return BFF.Desk.FindAny(name:lower()) end
local function nextAction() return BFF.Desk.NextAction() end

loadToc("BFF", "BFF", {})
local M = {}
loadToc("BFF_Mage", "BFF_Mage", M)
BFFCharDB = { on = true } -- the addon is switched on for this character
fire("ADDON_LOADED", "BFF")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
local db, D = BFF.db, BFF.Desk
local mage = BFF.modules.mage
local fr = locale == "frFR"
db.auto = 3 -- the addon fills trades
db.autoKick = false

step("Defaults: nothing new talks or gives away on its own")
check("gift off", db.mage.gift.on, false)
check("raid supply off", db.mage.raid.on, false)
check("logout warning on", db.mage.logoutWarn, true)
check("lockbox off", db.sell.lockbox, false)
check("come-to off", db.sell.cometo, false)
check("party lines off", db.msgOn.raidLimitParty, nil)
check("teleport spell", (M.TeleportSpell("SW")), 3561)
check("teleport known", select(3, M.TeleportSpell("SW")), true)
check("no teleport for a code that is not a city", M.TeleportSpell("XX"), nil)

step("An order of 20 stacks takes four trades")
check("stacks keep the whole order", M.stacks(BFF.Text.normalize("20 stacks water pls")), 20)
check("small orders unchanged", M.stacks(BFF.Text.normalize("2 stacks water")), 2)
whisper("20 stacks water pls", "Anna")
join("Anna")
local anna = ticket("Anna")
local line = anna.lines[1]
check("whole order kept", line.qty, 20)
has("conjure for the first trade", nextAction().text, fr and "0 sur 6 piles" or "(0 of 6 stacks)")
check("plan counts what is ordered", M.plan().kinds.water.orders, 20)
local given = 0
for round = 1, 4 do
	stock(2288, 6)
	local a = nextAction()
	check("round " .. round .. " offers the trade", a.kind, "trade")
	D.ClickAction(a)
	openTrade("Anna")
	local want = math.min(6, 20 - given)
	check("round " .. round .. " stacks in the window", inWindow(), want)
	completeTrade(0)
	given = given + want
	if round < 4 then
		check("given after round " .. round, line.given, given)
		check("still open", line.done, nil)
		has("count said", mage.describe(line, "en"), ("(%d of 20 given)"):format(given))
		has("count said in French", mage.describe(line, "fr"), ("(%d sur 20 donn"):format(given))
		has("count on the desk", select(2, mage.short(line, "en")), given .. "/20")
		check("plan counts what is left", M.plan().kinds.water.orders, 20 - given)
		empty()
	end
end
check("all given", line.given, 20)
check("order done", line.done, true)
check("ticket served", anna.stage, "done")
empty()
leave("Anna")

step("A gift for a big tip, in the next trade")
db.auto = 2
db.mage.gift.on = true
whisper("water pls", "Bob")
join("Bob")
stock(2288, 1)
D.ClickAction(nextAction())
openTrade("Bob")
D.ClickAction(nextAction()) -- "put the order in the trade window"
advance(3)
check("one stack in the window", inWindow(), 1)
completeTrade(15000) -- tips mode: all of it is a tip, above the 1g threshold
local bob = ticket("Bob")
local gift = bob.lines[#bob.lines]
check("a gift line was added", gift.gift, true)
check("gift stacks", gift.qty, 2)
check("the gift is confirmed", gift.provisional, nil)
check("the gift costs nothing", D.PriceOf(gift, bob).mode, "free")
check("nothing owed", D.Owes(bob), 0)
has("conjure for the gift", nextAction().text, fr and "0 sur 2 piles" or "(0 of 2 stacks)")
stock(2288, 2)
local a = nextAction()
check("gift action is a trade", a.kind, "trade")
has("gift action text", a.text:lower(), fr and "cadeau : 2 eau pour bob" or "gift: 2 water for bob")
D.ClickAction(a)
openTrade("Bob")
D.ClickAction(nextAction())
advance(3)
check("two gift stacks in the window", inWindow(), 2)
completeTrade(0)
check("gift given", gift.done, true)
leave("Bob")
empty()

step("A small tip gets no gift; the gift goes into the same trade when the addon fills trades")
whisper("water pls", "Cid")
join("Cid")
stock(2288, 1)
D.ClickAction(nextAction())
openTrade("Cid")
D.ClickAction(nextAction())
advance(3)
completeTrade(500)
check("no gift for 5s", #ticket("Cid").lines, 1)
leave("Cid")
empty()
db.auto = 3
whisper("water pls", "Dora")
join("Dora")
stock(2288, 3)
D.ClickAction(nextAction())
openTrade("Dora")
check("the order is in the window", inWindow(), 1)
completeTrade(20000) -- the money shows before the trade completes: the gift joins this trade
local dora = ticket("Dora")
check("gift line on the order", dora.lines[#dora.lines].gift, true)
check("gift handed over in the same trade", dora.lines[#dora.lines].done, true)
check("only one gift", #dora.lines, 2)
leave("Dora")
empty()
-- the money was shown, then the trade was cancelled: the promised gift is taken back
whisper("water pls", "Gus")
join("Gus")
stock(2288, 3)
D.ClickAction(nextAction())
openTrade("Gus")
targetMoney = 20000
fire("TRADE_MONEY_CHANGED")
advance(2)
local gus = ticket("Gus")
check("gift promised", gus.lines[#gus.lines].provisional, true)
TradeFrame.shown, tradePartner, tradeItems, targetMoney = false, nil, {}, 0
fire("TRADE_CLOSED")
advance(4)
check("gift taken back", #gus.lines, 1)
check("the order itself is still open", gus.lines[1].done, nil)
D.Dismiss(gus)
leave("Gus")
empty()
db.mage.gift.on = false

step("The conjure plan with a fake mana pool")
mana = 50
local plan = M.plan()
check("casts: 2 water and 1 food for stock", plan.casts, 3)
check("water casts", plan.kinds.water.casts, 2)
check("mana needed", plan.mana, 2 * 120 + 60)
check("mana held", plan.manaHave, 50)
check("drink first", plan.drink, true)
check("free bag slots", plan.free, 16)
check("room enough", plan.noRoom, false)
local idle = mage.idleStep()
check("no water to drink: wait", idle.kind, "idle")
has("says what the cast needs", idle.text, "120")
stock(2288, 1)
plan = M.plan()
check("one water cast left", plan.kinds.water.casts, 1)
idle = mage.idleStep()
check("drink our own water", idle.kind, "item")
check("the water to drink", idle.itemUse, "item:2288")
mana = 150
plan = M.plan()
check("enough for the next cast", plan.drink, false)
check("not enough for all of it", plan.short, true)
check("conjure now", mage.idleStep().kind, "spell")
stock(2288, 15)
check("bags full", M.plan().free, 0)
check("no room to conjure food", mage.idleStep().bagsFull, true)
BFF.UI.ShowPage("mage")
BFF.UI.Refresh()
check("the Mage tab was built with the supply block", M.tabExtras, true)
has("plan lines", table.concat((M.planLines()), " | "), "60")
empty()
mana = 1000

step("Raid supply: free for the guild, a share per person")
db.mage.raid.on, db.mage.raid.perPerson = true, 2
db.msgOn.raidLimitParty = true
guild.Cara = true
whisper("4 stacks water pls", "Cara")
join("Cara")
local cara = ticket("Cara")
check("trimmed to the share", cara.lines[1].qty, 2)
check("free for a guild member", D.PriceOf(cara.lines[1], cara).mode, "free")
stock(2288, 2)
D.ClickAction(nextAction())
openTrade("Cara")
check("two stacks in the window", inWindow(), 2)
completeTrade(0)
check("share counted", M.raidUsed.cara, 2)
check("served", cara.stage, "done")
advance(200)
local before = #sentChat
whisper("2 stacks water pls", "Cara")
advance(5)
local again = ticket("Cara")
check("past the share: nothing more on the order", again == nil or again == cara or #D.Open(again) == 0, true)
has("refused politely in party chat", sentChat[#sentChat].text, "your share") -- in the customer's language
check("in party chat, not a whisper", sentChat[#sentChat].kind, "PARTY")
check("said once", #sentChat, before + 1)
whisper("water pls", "Dan")
join("Dan")
local dan = ticket("Dan")
check("a stranger pays as usual", D.PriceOf(dan.lines[1], dan).mode, "tips")
D.Dismiss(dan)
leave("Dan") leave("Cara")
empty()
db.mage.raid.on = false

step("Lockbox requests: read, judged by the scrolls in the bags, served in the trade window")
local function parse(text, direct)
	local req = BFF.Parser.parse(text, { direct = direct })
	local out = {}
	for _, l in ipairs(req and req.lines or {}) do out[#out + 1] = l.service end
	return table.concat(out, " ")
end
check("EN public", parse("LF lockpick, need someone to open lockbox", false), "lockbox")
check("EN question", parse("anyone can unlock box?", false), "lockbox")
check("a rogue selling is not a request", parse("WTS lockpicking, free with tips", false), "")
check("talk about locks is not a request", parse("this lock is annoying", true), "")
check("EN whisper", parse("can you open my lockbox?", true), "lockbox")
check("FR whisper", parse("tu peux crocheter coffre svp ?", true), "lockbox")
check("FR public", parse("cherche qqn pour crocheter un coffre svp", false), "lockbox")
check("a warlock summon is not for us", parse("LF summon to BRD", false), "")
check("stuck, to us", parse("im stuck in gadgetzan, no hs", true):find("cometo") ~= nil, true)
check("stuck, French", parse("je suis coince a gadgetzan sans pierre", true):find("cometo") ~= nil, true)
check("no scroll: cannot", mage.verdict({ service = "lockbox", module = "mage" }), "reagent")
check("no scroll: not listed", M.syncScrollServices() or #M.services, 3)
scrolls[277492] = 2
fire("BAG_UPDATE_DELAYED")
check("with the scroll: ready", mage.verdict({ service = "lockbox", module = "mage" }), "ready")
check("listed as a service", M.services[4] and M.services[4].id, "lockbox")
check("still off until switched on", db.sell.lockbox, false)
check("not taken while off", BFF.Radar.Read("can you open my lockbox?", true), nil)
db.sell.lockbox = true
has("offered", D.Offer("en"), "lockboxes opened")
whisper("can you open my lockbox?", "Eve")
join("Eve")
local eve = ticket("Eve")
check("lockbox line", eve.lines[1].service, "lockbox")
check("priced by tips", D.PriceOf(eve.lines[1], eve).mode, "tips")
a = nextAction()
check("step: open the trade", a.kind, "trade")
D.ClickAction(a)
openTrade("Eve")
local want = M.scrollWant()
check("unlock with the scroll", want and want.itemUse, "item:277492")
check("secure button aimed at the scroll", BFFMageScrollButton.attrs.item, "item:277492")
check("secure button type", BFFMageScrollButton.attrs.type, "item")
check("secure button shown", BFFMageScrollButton.shown, true)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 990277)
advance(1)
check("box opened", eve.lines[1].done, true)
completeTrade(3000)
check("button hidden again", BFFMageScrollButton.shown, false)
leave("Eve")
scrolls[277492] = 0
fire("BAG_UPDATE_DELAYED")
check("scroll gone: not listed", #M.services, 3)

step("Come to you: the scroll of Liminal Passage")
scrolls[213548] = 1
fire("BAG_UPDATE_DELAYED")
db.sell.cometo = true
whisper("im stuck in gadgetzan, no hs, port to sw pls", "Finn")
join("Finn")
local finn = ticket("Finn")
resting = false
check("not resting: go to an inn first", nextAction().kind, "idle")
resting = true
a = nextAction()
check("use the scroll", a.kind, "item")
check("on the customer", a.unit, finn.unit)
check("the scroll", a.itemUse, "item:213548")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 990213)
advance(1)
a = nextAction()
check("then the portal", a.kind, "spell")
has("to Stormwind", a.spell, "Portal: Stormwind")

step("Logout warning")
empty()
check("nothing held: silent", M.logoutWarning(), false)
stock(2288, 2)
local n = #printed
fire("PLAYER_CAMPING")
check("one line", #printed, n + 1)
has("says 15 minutes", printed[#printed], "15")
advance(60)
db.mage.logoutWarn = false
check("switched off", M.logoutWarning(), false)

step("Hooks for the other files")
M.PriceOverride = function(l) return l.service == "portal" and { mode = "fixed", amount = 4200 } or nil end
check("price override first", mage.priceOf({ service = "portal", item = "SW" }).amount, 4200)
M.PriceOverride = nil
local whereToken = M.WhereToken
M.WhereToken = function() return "IF bank" end
check("where token", mage.tokens("en").where, "IF bank")
M.WhereToken = whereToken
has("portal links fall back to spell names", mage.tokens("en").portals, "Portal: Stormwind")
GetSpellLink = function(id) return "|Hspell:" .. id .. "|h[x]|h" end
has("portal links", mage.tokens("en").portals, "|Hspell:10059|h")
local costs = {}
local cost = BFF.Customers.Cost
BFF.Customers.Cost = function(copper, what) costs[#costs + 1] = what .. copper end
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 10059) -- Finn's portal
check("the rune is booked as a cost", costs[1], "rune2000")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 10059)
check("a portal for nobody is not", #costs, 1)
BFF.Customers.Cost = cost

-- The client can hide mana from addons: a "secret" number cannot be compared or added. It is treated as unknown.
do
	local boom = function() error("attempt to compare a secret number value") end
	local SECRET = setmetatable({}, { __lt = boom, __le = boom, __add = boom, __eq = boom })
	local was, wasMax = UnitPower, UnitPowerMax
	issecretvalue = function(v) return rawequal(v, SECRET) end
	UnitPower = function() return SECRET end
	UnitPowerMax = function() return SECRET end
	local ok, p = pcall(M.plan)
	check("hidden mana does not break the plan", ok, true)
	check("hidden mana is unknown", ok and p.manaHave, nil)
	check("hidden mana never says drink", ok and p.drink, false)
	check("plan lines with hidden mana", (pcall(M.planLines)), true)
	UnitPower, UnitPowerMax, issecretvalue = was, wasMax, nil
end

print(("\nmagesupply ok (%s): %d checks"):format(locale, checks))
