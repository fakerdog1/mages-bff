-- Customers, tags, prices per customer, order history, payment split, scam guards, costs: played against a
-- stand-in for the WoW API with a tiny test module ("shop": portal, water, an enchant that needs materials).
-- Run from the project folder:  lua5.1 tests/customers.lua [frFR]
local locale = arg and arg[1] or "enUS"
local frames, timers, clock = {}, {}, 1000
local party, tradePartner, money, targetMoney, myItems, theirItems = {}, nil, 100000, 0, {}, {}
local guild, friends, near = {}, {}, {}

local function widget()
	local w = { scripts = {}, events = {}, attrs = {} }
	return setmetatable(w, { __index = function(_, k)
		if k == "SetScript" or k == "HookScript" then return function(self, name, fn) self.scripts[name] = fn end end
		if k == "RegisterEvent" then return function(self, e) self.events[e] = true end end
		if k == "CreateFontString" or k == "CreateTexture" then return function() return widget() end end
		if k == "IsShown" then return function(self) return self.shown end end
		if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
		if k == "Show" then return function(self) self.shown = true end end
		if k == "Hide" then return function(self) self.shown = false end end
		if k == "SetText" then return function(self, t) self.text = t end end
		if k == "GetText" then return function(self) return self.text or "" end end
		if k == "AddLine" then return function(self, t) self.lines = self.lines or {} self.lines[#self.lines + 1] = t end end
		if k == "SetChecked" then return function(self, v) self.checked = v end end
		if k == "GetChecked" then return function(self) return self.checked end end
		if k == "SetAttribute" then return function(self, a, v) self.attrs[a] = v end end
		if k == "GetAttribute" then return function(self, a) return self.attrs[a] end end
		if k == "GetWidth" then return function() return 800 end end
		if k == "GetHeight" then return function() return 460 end end
		if k == "GetStringWidth" then return function() return 60 end end
		if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
		if k == "GetFrameLevel" then return function() return 1 end end
		if k == "HasFocus" then return function() return false end end
		if k == "GetUnit" then return function(self) return "x", self.unit end end
		if k:match("^[A-Z]") then return function() end end
		return nil
	end })
end
function CreateFrame(kind, name) local f = widget() frames[#frames + 1] = f if name then _G[name] = f end return f end
UIParent, UISpecialFrames, SlashCmdList = widget(), {}, {}
Minimap, GameTooltip, TradeFrame = widget(), widget(), widget()
TradeFrame.shown = false
local printed = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed + 1] = m end }
function GetLocale() return locale end
function GetTime() return clock end
function time() return 1796600000 + clock end
function date(f, at)
	if f == "%H:%M" then return "12:00" end
	if f == "%H" then return "12" end
	if f == "%w" then return os.date("!%w", at or time()) end
	if at then return os.date("!%Y-%m-%d", at) end
	return os.date("!%Y-%m-%d", time())
end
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
	if unit == "NPC" then return tradePartner end
	if unit == "mouseover" then return GameTooltip.who end
	local i = tonumber(unit:match("^party(%d)$"))
	return i and party[i] or nil
end
function UnitExists(unit) return UnitName(unit) ~= nil end
function UnitIsPlayer() return true end
function UnitIsUnit(a, b) return a == b end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel() return 60 end
function UnitFactionGroup() return "Alliance" end
function UnitIsGroupLeader() return true end
function UnitIsAFK() return false end
function IsInGroup() return #party > 0 end
function IsInRaid() return false end
function GetNumGroupMembers() return #party + 1 end
function GetRealZoneText() return "Ironforge" end
function GetRealmName() return "Market" end
function Ambiguate(n) return (n:gsub("%-.*", "")) end
function IsInGuild() return true end
function UnitIsInMyGuild(unit) return guild[UnitName(unit) or ""] or false end
C_FriendList = { GetFriendInfo = function(name) return friends[name] and { name = name } or nil end }
function CheckInteractDistance(unit) return near[UnitName(unit) or ""] or false end
function IsSpellKnown() return false end
function GetSpellInfo() return nil end
function InCombatLockdown() return false end
function IsShiftKeyDown() return false end
function PlaySound() end
function GetBindingKey() return "F5" end
function GetBindingText(k) return k end
local sent = {}
function SendChatMessage(text, kind, _, target) sent[#sent + 1] = { text = text, kind = kind, target = target } end
function InviteUnit() end
function UninviteUnit() end
function InitiateTrade() end
function GetMoney() return money end
function GetItemCount() return 5 end
function GetItemIcon() return "icon" end
function GetTargetTradeMoney() return targetMoney end
function GetTradePlayerItemInfo(i) local it = myItems[i] if it then return "item", nil, it.count end end
function GetTradePlayerItemLink(i) local it = myItems[i] return it and ("|Hitem:" .. it.id .. "::|h[x]|h") or nil end
function GetTradeTargetItemInfo(i) local it = theirItems[i] if it then return it.name, nil, it.count end end
function GetTradeTargetItemLink(i) local it = theirItems[i] return it and ("|Hitem:" .. it.id .. "::|h[" .. it.name .. "]|h") or nil end
function ClickTradeButton() end
function ClearCursor() end
function GetChannelList() return 1, "General", false, 2, "Trade - City", false end
NUM_BAG_SLOTS = 4
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemID = function() end,
	GetContainerItemInfo = function() end, PickupContainerItem = function() end }

local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end
local passed = 0
local function check(what, got, want)
	if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
	passed = passed + 1
end
local function step(title) print("== " .. title) end

-- the core in .toc order, plus this agent's new files when the .toc does not name them yet
local ns, listed = {}, {}
for line in io.lines("BFF/BFF.toc") do
	local file = line:match("^([%w_\\]+%.lua)%s*$")
	if file then
		listed[file] = true
		assert(loadfile("BFF/" .. file:gsub("\\", "/")))("BFF", ns)
	end
end
for _, file in ipairs({ "Core\\Tags.lua", "Core\\Guards.lua", "UI\\Tooltip.lua" }) do
	if not listed[file] then
		print("  (not in BFF.toc yet, loaded by the test: " .. file .. ")")
		assert(loadfile("BFF/" .. file:gsub("\\", "/")))("BFF", ns)
	end
end

-- a small module: portals and water at a fixed price, an enchant done with the customer's materials
local CITY = { SW = "Stormwind", IF = "Ironforge" }
local WATER, SHARD = 100, 555
BFF.RegisterModule({
	id = "shop", title = "Shop", usable = function() return true end,
	services = {
		{ id = "portal", title = "Portals", icon = "i", price = { mode = "fixed", amount = 2000 } },
		{ id = "water", title = "Water", icon = "i", price = { mode = "fixed", amount = 1000 } },
		{ id = "ench", title = "Enchants", icon = "i", price = { mode = "mats_tip" } },
		{ id = "tipjar", title = "Buffs", icon = "i", price = { mode = "tips" } },
	},
	verdict = function() return "ready" end,
	describe = function(l) return l.service == "portal" and ("a portal to " .. tostring(CITY[l.item] or "?")) or l.service end,
	short = function(l) return "i", l.service == "portal" and (CITY[l.item] or "portal") or l.service end,
	tradeItems = function(t)
		local out = {}
		for _, l in ipairs(BFF.Desk.Open(t)) do
			if l.service == "water" then
				for _ = 1, (l.qty or 1) do out[#out + 1] = { WATER } end
			end
		end
		return out
	end,
	onTradeGiven = function(t, given)
		for _, l in ipairs(t.lines) do
			if l.service == "water" and (given[WATER] or 0) > 0 then l.done = true end
		end
	end,
	reagentsFor = function(l) return l.service == "ench" and { { id = SHARD, count = 2, name = "Large Shard" } } or nil end,
	reagentsHeld = function(t) return t.held end,
})
BFFCharDB = { on = true } -- the addon is switched on for this character
fire("ADDON_LOADED", "BFF")
fire("PLAYER_LOGIN")
local db, C, Pr, T, G, D = BFF.db, BFF.Customers, BFF.Pricing, BFF.Tags, BFF.Guards, BFF.Desk
db.auto, db.ui.alerts, db.ui.style = 2, false, "desk"

local function join(name) party[#party + 1] = name fire("GROUP_ROSTER_UPDATE") end
local function leave(name)
	for i, n in ipairs(party) do if n == name then table.remove(party, i) end end
	fire("GROUP_ROSTER_UPDATE")
end
local function line(service, item, qty) return { service = service, item = item, qty = qty or 1, module = "shop" } end
local function order(name, ...)
	local t
	for _, l in ipairs({ ... }) do t = D.AddLine(name, l) end
	D.Accept(t, true)
	return t
end
local function openTrade(name) tradePartner, TradeFrame.shown, myItems, theirItems, targetMoney = name, true, {}, {}, 0 fire("TRADE_SHOW") advance(0.5) end
local function closeTrade(pays, completed)
	if completed then
		fire("UI_INFO_MESSAGE", 1, "Trade complete.")
		money = money + pays
	end
	TradeFrame.shown, tradePartner = false, nil
	fire("TRADE_CLOSED")
	advance(2)
	myItems, theirItems, targetMoney = {}, {}, 0
end
local function offer(copper) targetMoney = copper fire("TRADE_MONEY_CHANGED") end

step("Rule tags: regular, big tipper, slow payer, guildmate, friend; hand tags stick")
local anna = C.Card("anna", "Anna", true)
anna.visits, anna.tips = 2, 0
T.Recompute("anna")
check("not a regular after 2 visits", T.Has("anna", "regular"), false)
anna.visits = 3
T.Recompute("anna")
check("regular after 3 visits", T.Has("anna", "regular"), true)
check("set by rule, not by hand", T.Auto("anna", "regular") and not T.Hand("anna", "regular"), true)
check("the Desk sees it (queue priority)", C.Tags("anna").regular, true)
anna.tips = 3 * 6000
T.Recompute("anna")
check("big tipper", T.Has("anna", "bigTipper"), true)
anna.tips = 300
T.Recompute("anna")
check("big tipper goes away with the average", T.Has("anna", "bigTipper"), false)
C.SetTag("anna", "Anna", "payFirst", true)
anna.visits = 0
T.Recompute("anna")
check("rule tag recomputed away", T.Has("anna", "regular"), false)
check("hand tag stays", T.Has("anna", "payFirst"), true)
C.SetTag("anna", "Anna", "payFirst", false)
friends["Anna"] = true
T.Recompute("anna")
check("friend from the friends list", T.Has("anna", "friend"), true)
friends["Anna"] = nil
T.Recompute("anna")
check("no longer a friend", T.Has("anna", "friend"), false)
guild["Anna"] = true
party[1] = "Anna"
check("guildmate seen on the unit", T.SeeUnit("party1") and T.Has("anna", "guildmate"), true)
party = {}
T.Rules().visits = 1
anna.visits = 1
T.Recompute("anna")
check("the number of visits is a setting", T.Has("anna", "regular"), true)
T.Rules().visits = 3
check("card shows which is which", T.All("anna")[1].by, "rule")

step("Prices by tag: percent off, free")
local base = { mode = "fixed", amount = 1000 }
check("no deal: the same table", Pr.forCustomer(base, "anna"), base)
T.SetDeal("guildmate", "percent", 20)
check("20% off for a guildmate", Pr.forCustomer(base, "anna").amount, 800)
check("stranger pays full", Pr.forCustomer(base, "nobody"), base)
check("not free yet", C.Tag("anna", "free"), false)
T.SetDeal("guildmate", "free")
check("free for a guildmate", Pr.forCustomer(base, "anna").mode, "free")
check("the Desk's free check agrees", C.Tag("anna", "free"), true)
T.SetDeal("guildmate", nil)
check("deal removed", Pr.forCustomer(base, "anna"), base)

step("Own price phrase, price per item")
check("default phrase", Pr.phrase(db.prices.portal, "en"), "20s")
Pr.setPhrase("portal", "en", "{price}, tip if you like it")
Pr.setPhrase("portal", "fr", "{price}, pourboire si ça vous plaît")
check("own phrase, found from the price table", Pr.phrase(db.prices.portal, "en"), "20s, tip if you like it")
check("own phrase in French", Pr.phrase(db.prices.portal, "fr", 1, nil, "portal"), "20pa, pourboire si ça vous plaît")
check("other services keep theirs", Pr.phrase(db.prices.water, "en"), "10s")
check("free stays free", Pr.phrase({ mode = "free", service = "portal" }, "en"), "free")
Pr.setPhrase("portal", "en", "")
Pr.setPhrase("portal", "fr", "")
check("phrase removed", db.phrases.portal, nil)
check("no override", Pr.override("portal", "SW"), nil)
Pr.setOverride("portal", "SW", { mode = "fixed", amount = 3000 })
check("override for one city", Pr.override("portal", "SW").amount, 3000)
check("other city untouched", Pr.override("portal", "IF"), nil)
Pr.setOverride("portal", "SW", nil)
check("override removed", db.priceFor.portal, nil)

step("Price memory: the quote stays when the price list changes")
local bob = order("Bob-Market", line("portal", "SW"))
check("frozen at accept", Pr.frozen(bob, bob.lines[1]) and Pr.frozen(bob, bob.lines[1]).amount, 2000)
check("kept per line index", bob.quoted and bob.quoted[1] and bob.quoted[1].amount, 2000)
db.prices.portal.amount = 9000
Pr.freeze(bob)
check("still the quoted price", Pr.frozen(bob, bob.lines[1]).amount, 2000)
bob.lines[1].item = "IF"
check("another city is not the quoted one", Pr.frozen(bob, bob.lines[1]), nil)
db.prices.portal.amount = 2000
D.Dismiss(bob)
check("dismissed order is in the history", C.Orders()[1].key == "bob" and C.Orders()[1].outcome, "dismissed")

step("Usual order: the same thing three visits in a row")
for i = 1, 3 do
	check("no usual before three visits (" .. i .. ")", C.Usual("cleo"), nil)
	local t = order("Cleo-Market", line("portal", "SW"))
	t.lines[1].done, t.paid = true, D.Required(t)
	D.Advance(t)
	check("finished", t.stage, "done")
	check("order logged as paid", C.Orders()[1].key == "cleo" and C.Orders()[1].outcome, "paid")
	D.Dismiss(t)
end
local usual, label = C.Usual("cleo")
check("usual service", usual and usual.service, "portal")
check("usual item", usual and usual.item, "SW")
check("usual name", label, "Stormwind")
check("three visits counted", db.customers.cleo.visits, 3)
check("three orders, not six (logged once each)", (function() local n = 0 for _, e in ipairs(C.Orders()) do if e.key == "cleo" then n = n + 1 end end return n end)(), 3)
local again = D.AddLine("Cleo-Market", line("portal", nil))
check("greeting names it for a new portal request", (C.UsualFor(again, "en")), "Stormwind")
check("message default exists", BFF.Msg("inviteUsual", "en"):find("{usual} again", 1, true) ~= nil, true)
check("French too", BFF.Msg("inviteUsual", "fr"):find("encore {usual}", 1, true) ~= nil, true)
check("opt-in", db.msgOn.inviteUsual, nil)
D.Dismiss(again)
local other = order("Cleo-Market", line("portal", "IF"))
other.lines[1].done, other.paid = true, D.Required(other)
D.Advance(other)
D.Dismiss(other)
check("a different city breaks the habit", C.Usual("cleo"), nil)
check("days: orders by service", C.Day().services.portal, 4)

step("Order history is capped")
local before = #C.Orders()
for i = 1, 320 do C.LogTicket({ key = "x" .. i, short = "X" .. i, paid = 0, lines = { { service = "tipjar", done = true, module = "shop" } } }) end
check("had some before", before > 0, true)
check("capped at 300", #C.Orders(), 300)
check("newest first", C.Orders()[1].key, "x320")
check("nothing due = served", C.Orders()[1].outcome, "served")

step("One trade for a mixed ticket: stacks matched to lines, payment split, counted once")
local dan = order("Dan-Market", line("portal", "SW"), line("water", nil, 2))
join("Dan")
check("due for both", D.Required(dan), 4000)
openTrade("Dan")
check("trade knows the ticket", BFF.Trade.Current().ticket, dan)
myItems = { { id = WATER, count = 20 }, { id = WATER, count = 20 } }
fire("TRADE_PLAYER_ITEM_CHANGED")
offer(4500)
local nLedger = #db.ledger
closeTrade(4500, true)
check("one payment", #db.ledger, nLedger + 1)
local e = db.ledger[1]
check("whole amount", e.copper, 4500)
check("tip separate", e.tip, 500)
check("two parts", e.parts and #e.parts, 2)
check("portal part", e.parts[1][1] == "portal" and e.parts[1][2] == "SW" and e.parts[1][3], 2000)
check("water part", e.parts[2][1] == "water" and e.parts[2][3], 2000)
check("earnings text shows the split", C.PartsText(e) ~= nil and C.PartsText(e):find("Stormwind", 1, true) ~= nil, true)
check("both stacks matched to the water line", dan.lines[2].handed, 2)
check("water line closed by its module", dan.lines[2].done, true)
check("card total once", db.customers.dan.paid, 4500)
check("ticket paid once", dan.paid, 4500)
-- a second trade on the same ticket: a tip only, nothing is allocated twice
openTrade("Dan")
offer(300)
closeTrade(300, true)
check("second payment is all tip", db.ledger[1].tip, 300)
check("no part charged twice", db.ledger[1].parts[1][3] + db.ledger[1].parts[2][3], 0)
check("lines remember what was covered", dan.lines[1].paid, 2000)
local by = C.Breakdown("service")
local sums = {}
for _, b in ipairs(by) do sums[b.id] = b.copper end
check("breakdown: portal", sums.portal, 2000 + 250 + 150)
check("breakdown: water", sums.water, 2000 + 250 + 150)
check("breakdown by hour", C.Breakdown("hour")[1].id, 12)
dan.lines[1].done = true
D.Advance(dan)
leave("Dan")

step("Scam guards")
local eve = order("Eve-Market", line("ench", "crusader"))
join("Eve")
openTrade("Eve")
check("no warning for a customer", #G.log, 0)
for _ = 1, 30 do advance(1) end -- lets the invites queued earlier go out first
local chatBefore = #sent
offer(5000)
check("gold up is fine", #G.log, 0)
offer(1000)
check("gold down warns", G.log[#G.log] and G.log[#G.log].id, "money")
check("warning line shown", BFFGuardLine ~= nil and BFFGuardLine.shown, true)
advance(3)
check("nothing said to the customer", #sent, chatBefore)
offer(2000)
local n = #G.log
offer(2000)
check("a rise or the same amount does not warn", #G.log, n)
theirItems[1] = { id = 777, name = "Linen Cloth", count = 1 }
fire("TRADE_TARGET_ITEM_CHANGED", 1)
check("wrong material warns", G.log[#G.log].id == "mats" and G.log[#G.log].text:find("Linen Cloth", 1, true) ~= nil, true)
theirItems[1] = { id = SHARD, name = "Large Shard", count = 1 }
fire("TRADE_TARGET_ITEM_CHANGED", 1)
n = #G.log
fire("TRADE_ACCEPT_UPDATE", 0, 1)
check("too few materials warns when they accept", #G.log == n + 1 and G.log[#G.log].id, "mats")
theirItems[1] = { id = SHARD, name = "Large Shard", count = 2 }
fire("TRADE_TARGET_ITEM_CHANGED", 1)
check("changing items after accepting warns", G.log[#G.log].id, "items")
advance(5)
theirItems[1] = { id = SHARD, name = "Large Shard", count = 1 }
n = #G.log
fire("TRADE_TARGET_ITEM_CHANGED", 1)
check("fewer of an item that was lying there warns", #G.log == n + 1 and G.log[#G.log].id, "items")
closeTrade(0, false)
check("line hidden when the trade closes", BFFGuardLine.shown, false)
G.Set("money", false)
openTrade("Eve")
offer(5000) offer(10)
check("switched off: silent", #G.log, 0)
closeTrade(0, false)
G.Set("money", true)
check("back on", G.Enabled("money"), true)
-- the materials came in an earlier trade: the trade the enchant is cast in has none, and that is fine
eve.held = { [SHARD] = 2 }
openTrade("Eve")
n = #G.log
fire("TRADE_ACCEPT_UPDATE", 0, 1)
check("materials given before: no too-few warning", #G.log, n)
closeTrade(0, false)
eve.held = { [SHARD] = 1 }
openTrade("Eve")
n = #G.log
fire("TRADE_ACCEPT_UPDATE", 0, 1)
check("part given before, rest missing: still warns", #G.log == n + 1 and G.log[#G.log].text:find(locale == "frFR" and "0 sur 1" or "0 of 1", 1, true) ~= nil, true)
closeTrade(0, false)
eve.held = { [SHARD] = 1 }
openTrade("Eve")
theirItems[1] = { id = SHARD, name = "Large Shard", count = 1 }
fire("TRADE_TARGET_ITEM_CHANGED", 1)
n = #G.log
fire("TRADE_ACCEPT_UPDATE", 0, 1)
check("part before, rest now: no warning", #G.log, n)
closeTrade(0, false)
eve.held = nil
openTrade("Zed")
check("no order with us warns", G.log[1] and G.log[1].id, "stranger")
closeTrade(0, false)
D.Dismiss(eve)
leave("Eve")
party = { "Dan" }
near["Dan"] = true
check("in trade range", G.InTradeRange("party1"), true)
near["Dan"] = nil
check("out of range", G.InTradeRange("party1"), false)
check("unknown without a unit", G.InTradeRange("party3"), nil)
party = {}

step("Leaving while owing: the popup, the debt, the unblock offer")
local fay = order("Fay-Market", line("portal", "SW"))
join("Fay")
fay.lines[1].done = true
D.Advance(fay)
check("waiting for payment", fay.stage, "payment")
leave("Fay")
check("debt on the card", db.customers.fay.owes, 2000)
check("slow payer by rule", T.Has("fay", "slowPayer"), true)
check("popup asks", BFFOwesPopup ~= nil and BFFOwesPopup.shown, true)
check("order logged as unpaid", C.Orders()[1].key == "fay" and C.Orders()[1].outcome, "unpaid")
BFFOwesPopup.buttons[1].scripts.OnClick(BFFOwesPopup.buttons[1])
check("Block blocks", C.Blocked("fay"), true)
check("popup closed", BFFOwesPopup.shown, false)
C.Payment("fay", "Fay", 2000, 0, "debt")
check("debt cleared by a later payment", db.customers.fay.owes, nil)
check("unblock offered", BFFOwesPopup.shown, true)
BFFOwesPopup.buttons[1].scripts.OnClick(BFFOwesPopup.buttons[1])
check("unblocked", C.Blocked("fay"), false)
BFFOwesPopup:Hide()
C.Owes("gus", "Gus", 0)
check("never for a tips-only service (nothing owed)", BFFOwesPopup.shown, false)
C.Owes("gus", "Gus", 500)
BFFOwesPopup.buttons[3].scripts.OnClick(BFFOwesPopup.buttons[3])
check("paid another way clears the debt", db.customers.gus.owes, nil)
check("and the slow payer mark", T.Has("gus", "slowPayer"), false)

step("Costs and net income")
local gold = C.Day().gold
check("net without costs", C.Net(), gold)
C.Cost(300, "rune")
C.Cost(200, "rune")
C.Cost(1000, "materials")
check("costs of today", C.Costs(date("%Y-%m-%d"), date("%Y-%m-%d")), 1500)
check("net income", C.Net(), gold - 1500)
check("by kind", db.costs[date("%Y-%m-%d")].what.rune, 500)
db.costs["2020-01-01"] = { total = 5, what = {} }
C.TrimCosts()
check("old cost days trimmed", db.costs["2020-01-01"], nil)
C.SetGoal(500000)
check("session goal", C.Goal(), 500000)

step("Tooltip line")
db.customers.fay.owes = 700
local tipLine = BFF.Tooltip.Line("fay")
check("visits, owes", tipLine ~= nil and tipLine:find("700", 1, true) == nil and tipLine:find("ff4c4c", 1, true) ~= nil, true)
check("nothing for a stranger", BFF.Tooltip.Line("nobody"), nil)
GameTooltip.who, GameTooltip.unit, GameTooltip.lines = "Fay", "mouseover", {}
BFF.Tooltip.OnUnit(GameTooltip)
check("one line added", #GameTooltip.lines, 1)
db.ui.tooltip = false
BFF.Tooltip.OnUnit(GameTooltip)
check("switched off", #GameTooltip.lines, 1)
db.ui.tooltip = nil
db.customers.fay.owes = nil

step("Export and import")
C.SetTag("cleo", "Cleo", "regular", true)
db.customers.cleo.note = "likes; commas, and = signs 100%"
C.Block("zed bad", "Zed Bad", true)
local text = C.Export()
check("header", text:match("^[^\n]+"), "BFF-CUSTOMERS 1")
local snap = { visits = db.customers.cleo.visits, paid = db.customers.cleo.paid, note = db.customers.cleo.note, dan = db.customers.dan.paid }
local count = 0
for _ in pairs(db.customers) do count = count + 1 end
db.customers, db.ignore = {}, {}
BFF.db.customers, BFF.db.ignore = db.customers, db.ignore
local added, merged, skipped = C.Import(text)
check("all cards back", added, count)
check("none skipped", skipped, 0)
check("visits", db.customers.cleo.visits, snap.visits)
check("paid", db.customers.cleo.paid, snap.paid)
check("note with odd characters", db.customers.cleo.note, snap.note)
check("hand tag", C.HandTag("cleo", "regular"), true)
check("block", C.Blocked("zed bad"), true)
check("another card", db.customers.dan.paid, snap.dan)
added, merged = C.Import(text)
check("second import adds nothing", added, 0)
check("it merges", merged, count)
check("totals not doubled", db.customers.cleo.paid, snap.paid)
added, merged, skipped = C.Import("BFF-CUSTOMERS 1\nrubbish\n;;;;;;;;;;;;\nprint('x');os.exit()")
check("rubbish is skipped, never run", added == 0 and skipped, 3)

step("The tabs draw")
SlashCmdList.BFF("")
for _, id in ipairs({ "customers", "ledger" }) do BFF.UI.ShowPage(id) end
check("Earnings opens on the business analysis", BFF.LedgerPage.view, "analysis")
check("the analysis is drawn", BFF.Analysis.frame and BFF.Analysis.frame.shown, true)
for _, v in ipairs({ { "orders", "unpaid" }, { "orders", "all" }, { "breakdown", "service" }, { "breakdown", "item" }, { "breakdown", "hour" }, { "days" }, { "payments" } }) do
	BFF.UI.LedgerView(v[1], v[2])
end
BFF.UI.ShowPage("customers")
BFF.CustomersPage.OpenRules()
check("rules window", BFFRules ~= nil and BFFRules.shown, true)
BFF.CustomersPage.OpenCopy(false)
check("copy box holds the export", BFFCopyBox ~= nil and BFFCopyBox.shown, true)
BFF.CustomersPage.OpenCopy(true)
for _, f in ipairs(frames) do
	if f.scripts.OnEnter then f.scripts.OnEnter(f) end
end
BFF.UI.Refresh()

step("Deleting the ledger clears orders and costs too")
check("orders kept until then", #C.Orders() > 0, true)
BFF.Data.DeleteLedger()
check("orders gone", #C.Orders(), 0)
check("costs gone", C.Costs(), 0)

step("The books: profit by service, by day, and the figures")
local Bk, An = BFF.Books, BFF.Analysis
local function dayAgo(n) return date("%Y-%m-%d", time() - n * 86400) end
local function svc(r, id)
	for i, s in ipairs(r.services) do
		if s.id == id then return s, i end
	end
end
C.Payment("ann", "Ann", 3000, 500, "portal", { { "portal", "SW", 2500 } })
C.Cost(2000, "rune", "portal")
C.Payment("bob", "Bob", 10000, 0, "mixed", { { "enchant", 123, 6000 }, { "water", nil, 4000 } })
C.Cost(4500, "materials", "enchant")
C.Payment("cy", "Cy", 700, 700)
local r = Bk.Report(7)
check("seven days", #r.days, 7)
check("income", r.income, 13700)
check("costs", r.cost, 6500)
check("profit", r.profit, 7200)
check("payments", r.payments, 3)
check("average payment", r.perPayment, 4567)
check("tips", r.tips, 1200)
check("one day worked", r.active, 1)
check("three payers", r.payers, 3)
check("most profitable first", r.services[1].id, "water")
check("portal income with its tip", svc(r, "portal").income, 3000)
check("portal cost", svc(r, "portal").cost, 2000)
check("portal profit", svc(r, "portal").profit, 1000)
check("portal per sale", svc(r, "portal").each, 1000)
check("enchant profit", svc(r, "enchant").profit, 1500)
check("a tip without an order", svc(r, "?").income, 700)
check("best seller", r.items[1].id, "enchant: 123")
check("hour of the day", r.hours[12].n, 3)
check("no time open yet", r.perHour, nil)
db.open = true
Bk.Tick(3600)
check("profit per hour open", Bk.Report(7).perHour, 7200)
-- a cost booked the old way (kind only) lands on the service of that kind
C.Cost(500, "rune")
check("old-style rune cost is the portal's", svc(Bk.Report(7), "portal").cost, 2500)
-- an older day whose payments are no longer kept, and a loss on it
db.days[dayAgo(3)] = { gold = 5000, customers = 2 }
db.costs[dayAgo(3)] = { total = 6000, what = { rune = 6000 } }
db.days[dayAgo(10)] = { gold = 1000, customers = 1 }
r = Bk.Report(7)
check("older income is not itemised", svc(r, Bk.UNSORTED).income, 5000)
check("old costs sorted by kind", svc(r, "portal").cost, 8500)
check("portal now loses", svc(r, "portal").profit, -5500)
check("two days worked", r.active, 2)
check("weakest day is the loss", r.worst.day, dayAgo(3))
check("its loss", r.worst.profit, -1000)
check("best day is today", r.best.day, dayAgo(0))
check("running total starts with the loss", r.days[4].run, -1000)
check("running total ends at the profit", r.days[7].run, r.profit)
check("the period before", r.prev.income, 1000)
check("profit per day worked", r.perDay, math.floor(r.profit / 2 + 0.5))
-- removing a payment takes it out of the day's own record too
C.RemovePayment(1)
r = Bk.Report(7)
check("tip removed", svc(r, "?"), nil)
check("income after the removal", r.income, 18000)
-- the payments have left the list of the last 500: the day still knows what each service brought in
local keep = db.ledger
db.ledger = {}
r = Bk.Report(7)
check("portal income from the day's record", svc(r, "portal").income, 3000)
check("sales from the day's record", svc(r, "enchant").n, 1)
check("payments from the day's record", r.payments, 2)
db.ledger = keep
-- an unpaid order counts as money left on the table
table.insert(C.Orders(), 1, { at = time(), key = "dan", name = "Dan", outcome = "unpaid", due = 2000, paid = 500 })
r = Bk.Report(7)
check("unpaid orders", r.orders.unpaid >= 1, true)
check("left on the table", r.lost >= 1500, true)
check("thirty days hold the older day too", Bk.Report(30).income, 19000)
check("a loss shows a minus", An.Money(-150):find("-", 1, true) ~= nil, true)
check("a loss is red", An.Money(-150):find("|cffff6b63", 1, true) ~= nil, true)
check("a gain is green", An.Money(150):find("|cff5fd36f", 1, true) ~= nil, true)
check("a gain with its sign", An.Money(150, true):find("+", 1, true) ~= nil, true)
check("nothing is neither", An.Money(0):find("|c", 1, true), nil)
check("a cost is red, with a minus", An.Spent(300):find("|cffff6b63-", 1, true) ~= nil, true)

step("The analysis draws for every period")
BFF.UI.ShowPage("ledger")
for _, span in ipairs({ 7, 30, 120 }) do
	BFF.UI.LedgerView("analysis", span)
	check("report of " .. span .. " days", An.report.span, span)
end
check("analysis shown", An.frame.shown, true)
check("a line about customers", #An.text > 0, true)
for _, f in ipairs(frames) do
	if f.scripts.OnEnter then f.scripts.OnEnter(f) end
end
BFF.UI.LedgerView("payments")
check("analysis hidden again", An.frame.shown, false)
BFF.Data.DeleteLedger()
BFF.UI.LedgerView("analysis", 30)
check("an empty period draws", Bk.Report(30).income, 0)
BFF.UI.LedgerView("payments")

print(("\ncustomers ok (%s): %d checks"):format(locale, passed))
