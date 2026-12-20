-- Offline tests for the radar side: own words, confidence, cancel phrases, questions, line splitting, adverts
-- (fit, rotation, results), competitor watch, demand by hour, automatic answers, notices, whisper tab cleanup.
-- Run from the project folder:  lua5.1 tests/radar.lua [frFR]
local locale = arg and arg[1] or "enUS"
local passed, failed = 0, 0
local function show(v)
	if type(v) ~= "table" then return tostring(v) end
	local parts = {}
	for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. show(x) end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end
local function eq(name, got, want)
	if show(got) == show(want) then passed = passed + 1
	else failed = failed + 1 print("FAIL " .. name .. "\n   got  " .. show(got) .. "\n   want " .. show(want)) end
end

-- ---- a small stand-in for the game (same idea as tests/smoke.lua)
local frames, timers, clock, sent, invites, party = {}, {}, 1000, {}, {}, {}
local function widget()
	local w = { scripts = {}, events = {} }
	return setmetatable(w, { __index = function(_, k)
		if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
		if k == "RegisterEvent" then return function(self, e) self.events[e] = true end end
		if k == "CreateFontString" or k == "CreateTexture" then return function() return widget() end end
		if k == "IsShown" then return function(self) return self.shown end end
		if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
		if k == "Show" then return function(self) self.shown = true end end
		if k == "Hide" then return function(self) self.shown = false end end
		if k == "SetText" then return function(self, t) self.text = t if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end end
		if k == "GetText" then return function(self) return self.text or "" end end
		if k == "SetChecked" then return function(self, v) self.checked = v end end
		if k == "GetChecked" then return function(self) return self.checked end end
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
UIParent, UISpecialFrames, SlashCmdList, Minimap, GameTooltip, TradeFrame = widget(), {}, {}, widget(), widget(), widget()
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
function GetLocale() return locale end
function GetTime() return clock end
local hourNow = "14"
function date(f) if f == "%H:%M" then return "12:00" elseif f == "%H" then return hourNow end return "2026-12-07" end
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
function UnitName(unit)
	if unit == "player" then return "Testmagus" end
	local i = tonumber(tostring(unit):match("^party(%d)$"))
	return i and party[i] or nil
end
function UnitExists(unit) return UnitName(unit) ~= nil end
function UnitIsUnit(a, b) return a == b end
function UnitIsAFK() return false end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel(unit) return unit == "player" and 43 or 30 end
function UnitFactionGroup() return "Alliance" end
function UnitIsGroupLeader() return true end
function IsInGroup() return #party > 0 end
function IsInRaid() return false end
function GetNumGroupMembers() return #party + 1 end
function GetRealZoneText() return "Ironforge" end
function GetSubZoneText() return "The Commons" end
function GetRealmName() return "Market" end
function Ambiguate(n) return (n:gsub("%-.*", "")) end
local KNOWN = { [10059] = true, [11416] = true, [3561] = true, [3562] = true, [5504] = true, [5505] = true, [587] = true }
local NAMES = { [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge", [5504] = "Conjure Water", [587] = "Conjure Food" }
function IsSpellKnown(id) return KNOWN[id] or false end
function IsUsableSpell() return true, false end
function GetSpellInfo(id) return NAMES[id] end
local combat = false
function InCombatLockdown() return combat end
function IsShiftKeyDown() return false end
function PlaySound() end
function GetBindingKey() return "F5" end
function GetBindingText(k) return k end
function SendChatMessage(text, kind, _, target) sent[#sent + 1] = { text = text, kind = kind, target = target } end
function InviteUnit(name) invites[#invites + 1] = name end
function UninviteUnit() end
function InitiateTrade() end
function GetMoney() return 0 end
function GetItemCount() return 10 end
function GetItemIcon() return "icon" end
function GetTargetTradeMoney() return 0 end
function GetTradePlayerItemInfo() end
function GetTradePlayerItemLink() end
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
-- The .toc as it is, plus this agent's new files where the report says they go (until the .toc lists them).
local EXTRA = { ["Core\\Chats.lua"] = { "Core\\Watch.lua", "Core\\Replies.lua" }, ["UI\\Messages.lua"] = { "UI\\Adverts.lua", "UI\\Demand.lua" } }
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
loadToc("BFF", "BFF", {})
loadToc("BFF_Mage", "BFF_Mage", {})
BFFCharDB = { on = true } -- the addon is switched on for this character
fire("ADDON_LOADED", "BFF")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")

local db, P, T, R = BFF.db, BFF.Parser, BFF.Text, BFF.Radar
db.sign = false -- the addon's name behind a few lines has its own step ("The addon names itself")
db.prices.portal = { mode = "fixed_tip", amount = 2000 }
db.setupDone = true
local function trade(msg, who) fire("CHAT_MSG_CHANNEL", msg, who .. "-Market", "", "2. Trade - City", "", "", 0, 2, "Trade") advance(2) end
local function whisper(msg, who) fire("CHAT_MSG_WHISPER", msg, who .. "-Market") advance(2) end
local function ticket(name) return BFF.queue:find(name:lower()) end
local function lastTo(name)
	for i = #sent, 1, -1 do
		if sent[i].target and sent[i].target:find(name, 1, true) then return sent[i].text end
	end
end
local function countTo(name)
	local n = 0
	for _, s in ipairs(sent) do if s.kind == "WHISPER" and s.target and s.target:find(name, 1, true) then n = n + 1 end end
	return n
end
local function read(msg, opts)
	local r = P.parse(msg, opts)
	if not r then return "-" end
	local out = {}
	for _, l in ipairs(r.lines) do out[#out + 1] = l.service .. (l.item and (":" .. l.item) or "") end
	if r.cancel then out[#out + 1] = "cancel" end
	if r.question then out[#out + 1] = r.question .. "?" end
	if r.confidence then out[#out + 1] = r.confidence end
	return table.concat(out, " ")
end
local W = { direct = true }

-- ---- 1. own words, any alphabet
eq("lower cyrillic", T.lower("ПОРТАЛ Штормград"), "портал штормград")
eq("no ask word, no request", read("portal sw"), "-")
P.SetUserWords({ "нужен", "gimme", "Été" }, { "ролл", "boost", "раздача" })
eq("cyrillic trigger", read("НУЖЕН portal sw"), "portal:SW sure")
eq("ascii trigger", read("gimme portal sw"), "portal:SW sure")
eq("accented trigger, typed plain", read("ete portal sw"), "portal:SW sure")
eq("trigger is a whole word", read("нуженx portal sw"), "-")
eq("cyrillic ignore", read("LF port to SW, РОЛЛ 100"), "-")
eq("ignore beats a whisper", read("sw pls boost", W), "-")
eq("without the ignore word", read("LF port to SW"), "portal:SW sure")
eq("split words", P.SplitWords(" нужен , gimme,, x "), { "нужен", "gimme", "x" })
local many = {}
for i = 1, 80 do many[i] = "w" .. i end
P.SetUserWords(many, {})
eq("bounded to 50", #P.user.trigger, 50)
R.SetWords("trigger", "нужен, gimme")
R.SetWords("ignore", "ролл")
eq("saved words", { db.words.trigger, db.words.ignore }, { { "нужен", "gimme" }, { "ролл" } })
eq("explain uses them", R.Explain("нужен portal sw", false) ~= BFF.L["Nothing I sell in that line."], true)

-- ---- 2. confidence
eq("ask + service + item", read("LF port to SW"), "portal:SW sure")
eq("short whisper", read("sw", W), "portal:SW sure")
eq("whisper question", read("portal?", W), "portal sure")
eq("loose whisper reading", read("portal stormwind for those two hunters standing over by the mailbox", W), "portal:SW weak")
eq("long chatty whisper", read("hey so i was wondering if maybe at some point you could possibly port me to stormwind thanks", W), "portal:SW weak")
eq("known customer", read("portal stormwind for those two hunters standing over by the mailbox", { direct = true, known = true }), "portal:SW sure")
local guessed = { lines = { { service = "enchant", guess = true } } }
eq("guess mark", P.confidence({ t = " crusader pls ", asks = true, direct = true }, guessed), "weak")

-- ---- 3. already served
local LEAD = { hasLead = true }
for _, line in ipairs({ "thx, got one", "nvm", "found one", "all good", "never mind found a mage", "c'est bon merci",
	"plus besoin", "j'ai trouvé", "laisse tomber", "non merci" }) do
	eq("cancel: " .. line, read(line, LEAD), "cancel")
end
eq("cancel needs a lead", read("nvm", W), "-")
eq("a request is not a cancel", read("LF port to SW", LEAD), "portal:SW sure")

-- ---- 7. questions
eq("q sell", read("what do you sell?", W), "sell?")
eq("q sell fr", read("tu vends quoi ?", W), "sell?")
eq("q where", read("where are you", W), "where?")
eq("q where fr", read("t'es où ?", W), "where?")
eq("q can", read("can you do a portal to darnassus?", W), "portal:DN can? sure")
eq("q can fr", read("tu peux faire un portail pour hurlevent ?", W), "portal:SW can? sure")
eq("no question in public", read("where are you mage, need port to SW"), "portal:SW sure")

-- ---- 6. splitting
local LINK = "|cff71d5ff|Hspell:10059|h[Portal: Stormwind]|h|r"
local long = {}
for i = 1, 30 do long[#long + 1] = (i % 4 == 0) and LINK or "déjà-vu" end
long = table.concat(long, " ")
local pieces = T.split(long, 255)
local okLen, okLinks, okUtf = true, true, true
for _, p in ipairs(pieces) do
	if #p > 255 then okLen = false end
	local opens = select(2, p:gsub("|H", ""))
	local whole = select(2, p:gsub("|cff71d5ff|Hspell:10059|h%[Portal: Stormwind%]|h|r", ""))
	if opens ~= whole or select(2, p:gsub("|c", "")) ~= select(2, p:gsub("|r", "")) then okLinks = false end
	local bare = p:gsub("[%z\1-\127]", ""):gsub("[\194-\244][\128-\191]+", "")
	if bare ~= "" or p:find("^[\128-\191]") then okUtf = false end
end
eq("split: several pieces", #pieces > 1, true)
eq("split: each fits", okLen, true)
eq("split: links whole", okLinks, true)
eq("split: characters whole", okUtf, true)
eq("split: nothing lost", table.concat(pieces, " "), long)
local cut = T.split(string.rep("é", 200), 255)
eq("split: one long word", { #cut, #cut[1], #cut[2] }, { 2, 254, 146 })
eq("short line untouched", T.split("hello", 255), { "hello" })
local before = #sent
BFF.Whisper("Zed-Market", long)
for _ = 1, 6 do advance(1) end
eq("whisper sent in pieces", #sent - before, #pieces)
eq("colour span stays whole", #T.atoms("a |cffff0000red words here|r b"), 3)

-- ---- 11. adverts
local A = BFF.Advert
eq("offer items", #A.OfferItems("portals to SW / IF (20s, tip), water & food (tips); [a, b] x"), 3)
local vars = { offer = "one (1g, tip), two, three, four", featured = LINK .. " " .. LINK .. " " .. LINK }
local text, dropped = A.Fit("WTS {offer}! {featured}", vars, 255)
eq("fits as is", { text == "WTS one (1g, tip), two, three, four! " .. vars.featured, dropped }, { true, 0 })
text, dropped = A.Fit("WTS {offer}! {featured}", vars, 180)
eq("drops last offer items", { text, dropped }, { "WTS one (1g, tip), two, three! " .. vars.featured, 1 })
text, dropped = A.Fit("WTS {offer}! {featured}", vars, 125)
eq("then drops whole links", { text, dropped }, { "WTS one (1g, tip)! " .. LINK .. " " .. LINK, 4 })
eq("default advert", A.Text() ~= nil and #A.Text() <= 255, true)
eq("no saved advert: the simple way", { A.Mode(), #A.List() }, { "simple", 0 })
A.Add("WTS {offer} first", "trade")
A.Add("second {offer}", "say")
A.Add("third {offer}", "trade")
for i = 1, 20 do A.Add("more " .. i) end
eq("bounded to 8", #A.List(), 8)
while #A.List() > 3 do A.Remove(#A.List()) end
local order = {}
for i = 1, 4 do
	before = #sent
	eq("advert sent " .. i, A.Send(), true)
	order[#order + 1] = sent[#sent].kind .. ":" .. sent[#sent].text:match("^%S+")
	eq("guard", A.Send(), false)
	advance(A.GUARD + 1)
end
eq("rotation", order, { "CHANNEL:WTS", "SAY:second", "CHANNEL:third", "CHANNEL:WTS" })
eq("old API", { type(A.SinceLast()), A.GUARD }, { "number", 30 })
advance(400)
A.Send()                                         -- "second", in say
trade("LF port to IF pls", "Bea")                -- within three minutes
advance(200)
trade("LF port to SW pls", "Cid")                -- too late
eq("advert results", { A.Results(1) }, { 2, 0 })
eq("advert results 2", { A.Results(2) }, { 2, 1 })
local len = A.Measure("WTS {offer} " .. string.rep("x", 300))
eq("live count sees the overflow", len > 255, true)

-- ---- 4. competitor watch
local Wt = BFF.Watch
eq("advert with a price", Wt.Read("WTS portals to SW IF Darn 50s each, /w me"), { services = { "portal" }, price = 5000 })
eq("gold and silver", Wt.Read("Selling ports 1g 50s").price, 15000)
eq("enchanter lfw", Wt.Read("Enchanter LFW, your mats, tips appreciated").services, { "enchant" })
eq("fr advert", Wt.Read("Vends portails Hurlevent 2po").price, 20000)
eq("a buyer is not a seller", Wt.Read("WTB port to SW, anyone selling?"), nil)
eq("chatter", Wt.Read("selling my soul for a good group"), nil)
trade("WTS portals 50s", "Rival")
trade("selling ports and water 1g", "Other")
trade("WTS portals 40s", "Rival")
local n, low, high = Wt.Active("portal")
eq("two sellers, price range", { n, low, high }, { 2, 4000, 10000 })
eq("not a lead", ticket("Rival"), nil)
eq("summary names the service", Wt.Summary(nil, tostring):find("4000 - 10000", 1, true) ~= nil, true)
for i = 1, 60 do Wt.Note("Bot" .. i, "WTS portals", "Trade") end
eq("bounded", #Wt.sellers.portal, Wt.MAX_SELLERS)
advance(Wt.WINDOW + 5)
eq("quiet after 15 minutes", (Wt.Active("portal")), 0)

-- ---- 5. demand by hour
local Dm = BFF.Demand
local hours, max, total = Dm.ByHour()
eq("counted on NEW_REQUEST", { hours[14], total }, { 2, 2 })
eq("by service and city", Dm.Top(5)[1].service, "portal")
hourNow = "09"
trade("need water pls", "Dan")
eq("another hour", (Dm.ByHour("water"))[9], 1)
local store = { days = {} }
for d = 1, 45 do Dm.Count({ lines = { { service = "portal", item = "SW" } } }, ("2026-%02d-%02d"):format(1 + math.floor(d / 29), d % 28 + 1), d % 24, store) end
eq("30 days kept", Dm.Days(store) <= 30, true)
local bucket = { days = {} }
for i = 1, 100 do Dm.Count({ lines = { { service = "enchant", item = "e" .. i } } }, "d", 3, bucket) end
local keys = 0
for _ in pairs(bucket.days.d[3]) do keys = keys + 1 end
eq("keys per hour bounded", keys <= Dm.KEYS + 1, true)
-- the week: which day a date is, requests per day and hour, the busiest hours
eq("weekday of a date", { Dm.Weekday("2026-12-14"), Dm.Weekday("2026-12-13"), Dm.Weekday("2024-02-29"), Dm.Weekday("d") }, { 1, 7, 4 })
local week = { days = {} }
for _ = 1, 3 do Dm.Count({ lines = { { service = "portal", item = "SW" } } }, "2026-12-13", 20, week) end
Dm.Count({ lines = { { service = "portal", item = "IF" }, { service = "enchant", item = "weapon:crusader:" } } }, "2026-12-06", 20, week)
Dm.Count({ lines = { { service = "enchant" } } }, "2026-12-14", 9, week)
local grid, gmax, gtotal, perDay = Dm.ByWeek(nil, week)
eq("week grid: two Sundays add up", { grid[7][20], grid[1][9], gmax, gtotal, perDay[7] }, { 5, 1, 5, 6, 5 })
eq("week grid: one service", (Dm.ByWeek("enchant", week))[7][20], 1)
local sun, sunMax, sunTotal = Dm.ByHour(nil, week, 7)
eq("the hours of one day of the week", { sun[20], sun[9], sunMax, sunTotal }, { 5, 0, 5, 5 })
eq("the hours of another", select(3, Dm.ByHour(nil, week, 1)), 1)
eq("a day nothing was asked", select(3, Dm.ByHour(nil, week, 3)), 0)
local best = Dm.Best(2, nil, week)
eq("busiest hours", { #best, best[1].day, best[1].hour, best[1].count, best[2].day }, { 2, 7, 20, 5, 1 })
-- asked most, split by whether you have it; a row that names nothing is in neither list
local have, lack = Dm.Split(6, nil, function(row)
	if not row.item then return nil end
	return row.service == "portal"
end, week)
eq("split: have", { #have, have[1].item, have[1].count }, { 2, "SW", 3 })
eq("split: lack", { #lack, lack[1].item }, { 1, "weapon:crusader:" })
eq("split: at most so many", #(Dm.Split(1, nil, function() return true end, week)), 1)
-- what other sellers heard elsewhere: kept apart, and two sellers of one zone are not added up
do
	local far = { days = {} }
	eq("far: a first report", Dm.Far("anna", "Stormwind", "portal:IF", 3, "2026-12-14", 20, far), 3)
	eq("far: the same zone, another seller heard less: nothing more", Dm.Far("bob", "Stormwind", "portal:IF", 2, "2026-12-14", 20, far), 0)
	eq("far: that seller heard more in the end: only the difference", Dm.Far("bob", "Stormwind", "portal:IF", 2, "2026-12-14", 20, far), 1)
	eq("far: another zone adds up", Dm.Far("carl", "Darnassus", "portal:IF", 2, "2026-12-14", 20, far), 2)
	eq("far: nothing for nothing", Dm.Far("carl", "Darnassus", "portal:IF", 0, "2026-12-14", 20, far), 0)
	local fh, _, ftotal = Dm.ByHour(nil, far)
	eq("far: read like the rest", { fh[20], ftotal }, { 6, 6 })
	eq("far: not in your own numbers", Dm.FarStore() ~= Dm.Store() and Dm.FarStore().days ~= Dm.Store().days, true)
end
-- a service that is switched off: nothing is listed, and the Market panel still counts what was asked
do
	local total0 = select(3, Dm.ByHour("water"))
	db.sell.water = false
	trade("need water pls", "Gil")
	eq("switched off: no request listed", ticket("Gil"), nil)
	eq("switched off: counted", select(3, Dm.ByHour("water")) - total0, 1)
	trade("need water pls", "Gil")
	eq("the same person again a moment later: once", select(3, Dm.ByHour("water")) - total0, 1)
	trade("need water pls", "Hal")
	eq("another person: counted", select(3, Dm.ByHour("water")) - total0, 2)
	db.sell.water = nil
end

-- ---- 3 again, live: a lead is closed silently
db.auto = 1 -- show only: the request stays a lead
trade("LF port to SW pls", "Eve")
eq("lead listed", ticket("Eve") and ticket("Eve").stage, "lead")
before = #sent
whisper("thx, got one", "Eve")
eq("lead closed", ticket("Eve"), nil)
eq("nothing said", #sent, before)
db.auto = 2

-- ---- 2 live: the weak marker
db.auto = 1
whisper("portal stormwind for those two hunters standing over by the mailbox", "Fay")
eq("weak marker", ticket("Fay") and ticket("Fay").weak, true)
BFF.Desk.Dismiss(ticket("Fay"))
db.auto = 2

-- ---- 7 live: answers are off until ticked, then once per two minutes
whisper("what do you sell?", "Gus")
eq("off by default", countTo("Gus"), 0)
db.msgOn.sellAnswer, db.msgOn.whereAnswer, db.msgOn.canYes, db.msgOn.canNo = true, true, true, true
advance(130)
whisper("what do you sell?", "Gus")
eq("sell answer", lastTo("Gus") ~= nil and lastTo("Gus"):find(BFF.Desk.Offer("en"), 1, true) ~= nil, true)
whisper("where are you", "Gus")
eq("once per two minutes", countTo("Gus"), 1)
advance(130)
whisper("where are you", "Gus")
eq("where answer", lastTo("Gus"), "I'm in Ironforge, The Commons, Gus")
whisper("t'es où ?", "Hal")
eq("where answer fr", lastTo("Hal"), "je suis à Ironforge, The Commons, Hal")
local req = R.Read("can you do a portal to darnassus?", true)
eq("can: no", select(2, BFF.Replies.Build(req, "Ivy", "en")), "sorry Ivy, can't do a portal to Darnassus: I get it at level 50")
req = R.Read("can you do a portal to stormwind?", true)
eq("can: yes", select(2, BFF.Replies.Build(req, "Ivy", "en")), "yes Ivy, I can do a portal to Stormwind - 20s + tip if you like")

-- ---- 9. busy reply
eq("not mid-order", BFF.Replies.MidOrder(), false)
local busyWith = BFF.queue:add({ key = "work", name = "Work", short = "Work", lines = {}, stage = "working", lang = "en", paid = 0 }, clock)
local jo = { key = "jo", name = "Jo-Market", short = "Jo", lines = {}, stage = "lead", lang = "fr", direct = true }
eq("busy is opt-in", BFF.Replies.Busy(jo), false)
db.msgOn.busy = true
eq("busy said", BFF.Replies.Busy(jo), true)
advance(2)
eq("busy text", lastTo("Jo"), "salut Jo, je finis une commande, deux minutes")
eq("it is their one whisper", { jo.whispered, BFF.Replies.Busy(jo) }, { true, false })
BFF.queue:remove(busyWith)

-- ---- 13. notices
local kim = { key = "kim", name = "Kim-Market", short = "Kim", lines = {}, stage = "waiting", lang = "en" }
eq("notice is opt-in", BFF.Notify(kim, "ready"), false)
db.msgOn.ready = true
eq("notice sent", BFF.Notify(kim, "ready"), true)
advance(2)
eq("notice text", lastTo("Kim"), "Kim, your order is ready")
eq("once", BFF.Notify(kim, "ready"), false)
party[1] = "Lou"
before = #sent
eq("in the group: party chat", BFF.Notify("Lou-Market", "ready", { name = "Lou" }), true)
advance(2)
eq("party line", { sent[#sent].kind, sent[#sent].text },
	{ "PARTY", locale == "frFR" and "Lou, ta commande est prête" or "Lou, your order is ready" })

-- ---- 8. quick replies
eq("quick defaults", BFF.Quick("en")[1], "omw")
eq("quick defaults fr", #BFF.Quick("fr"), 6)
db.quick = { en = { "brt", "", "which city?" } }
eq("own quick list", { BFF.Quick("en")[1], BFF.Quick("en")[2] }, { "brt", "which city?" })
BFF.Chats.Quick("Lou-Market", "brt")
advance(2)
eq("quick in party when grouped", { sent[#sent].kind, sent[#sent].text }, { "PARTY", "brt" })
party[1] = nil
BFF.Chats.Quick("Lou-Market", "brt")
eq("quick whispered otherwise", { sent[#sent].kind, sent[#sent].target }, { "WHISPER", "Lou-Market" })

-- ---- 10. whisper tab cleanup
local closed = {}
function FCF_Close(f) closed[#closed + 1] = f.name end
local function tab(name, target, extra)
	local f = { name = name, isTemporary = true, chatType = "WHISPER", chatTarget = target }
	for k, v in pairs(extra or {}) do f[k] = v end
	_G[name], _G[name .. "Tab"] = f, {}
	return f
end
tab("ChatFrame11", "Quiet-Market")
tab("ChatFrame12", "Unread-Market")
tab("ChatFrame13", "Loud-Market")
tab("ChatFrame14", "Typing-Market", { editBox = { HasFocus = function() return true end } })
ChatFrame1 = { name = "ChatFrame1" }
CHAT_FRAMES = { "ChatFrame1", "ChatFrame11", "ChatFrame12", "ChatFrame13", "ChatFrame14" }
ChatFrame12Tab.alerting = true
eq("tab cleanup is opt-in", BFF.Chats.CleanTabs(), 0)
BFF.Chats.TabSettings().on = true
BFF.Chats.TabSettings().minutes = 5
eq("first sight starts the clock", BFF.Chats.CleanTabs(), 0)
advance(280)
whisper("hello again", "Loud")
advance(30)
combat = true
eq("never in combat", BFF.Chats.CleanTabs(), 0)
combat = false
db.open = false
eq("only while the shop is open", BFF.Chats.CleanTabs(), 0)
db.open = true
eq("quiet tab closed", { BFF.Chats.CleanTabs(), closed }, { 1, { "ChatFrame11" } })

-- ---- 12. the pages build and refresh, every message has a live example
BFF.ToggleWindow()
for _, id in ipairs({ "messages", "adverts" }) do
	local ok, err = pcall(BFF.UI.ShowPage, id)
	eq("page " .. id, ok or err, true)
end
eq("example for a message", BFF.MsgSample(BFF.Msg("invite", "en"), "en"), "hey Anna, inviting you for a portal to Stormwind - 20s + tip if you like")
eq("example fr", BFF.MsgSample(BFF.Msg("busy", "fr"), "fr"), "salut Anna, je finis une commande, deux minutes")
for key in pairs(BFF.MSG_DEFAULTS.en) do
	if BFF.MSG_DEFAULTS.fr[key] == nil then eq("french text for " .. key, nil, "a text") end
end
BFF.DemandPanel.Toggle()
eq("market panel", BFF.DemandPanel.Shown(), true)
eq("market: the bars of one day, and back", { n = 2, BFF.DemandPanel.Day(7), BFF.DemandPanel.Day(nil) }, { n = 2, 7, nil })
eq("market: a portal we can open is ours", BFF.DemandPanel.CanDo({ service = "portal", item = "SW" }), true)
eq("market: a service named without which one is in neither list", BFF.DemandPanel.CanDo({ service = "portal" }), nil)
eq("market: a service nobody here sells", BFF.DemandPanel.CanDo({ service = "nothing" }), nil)
-- a row is named by the module that sells it, never by another one (a portal was listed as "an enchant")
do
	local other = { id = "other", services = { { id = "zzz" } }, short = function() return "icon", "an enchant" end }
	BFF.modules.other = other
	table.insert(BFF.moduleOrder, 1, "other")
	eq("market: the stand-in module is asked first", BFF.ActiveModules()[1], other)
	local label = BFF.DemandPanel.Label({ service = "portal", item = "SW", key = "portal:SW", count = 1 })
	table.remove(BFF.moduleOrder, 1)
	BFF.modules.other = nil
	eq("market: a portal keeps its own name", label ~= "an enchant" and (label:find("Stormwind") or label:find("Hurlevent")) ~= nil, true)
end
BFFDB.ui.chatWindows = "tabs"
BFF.ChatWindows.Open("Lou-Market")
eq("chat window has quick buttons", #BFFChat.quick, 6)

-- Inside a dungeon the group's chat makes no new request; someone already on the Desk is still heard.
do
	BFFDB.listen.group = true
	local inside = true
	IsInInstance = function() return inside, inside and "party" or "none" end
	fire("CHAT_MSG_PARTY", "sw", "Dungeonmate-Market") advance(2)
	eq("party chat in a dungeon is not a request", ticket("Dungeonmate"), nil)
	inside = false
	fire("CHAT_MSG_PARTY", "port sw pls", "Dungeonmate-Market") advance(2)
	eq("outside it is", ticket("Dungeonmate") ~= nil, true)
	inside = true
	local before = #ticket("Dungeonmate").lines
	fire("CHAT_MSG_PARTY", "and 2 water", "Dungeonmate-Market") advance(2)
	eq("a customer already on the Desk is still heard inside", #ticket("Dungeonmate").lines >= before, true)
	IsInInstance = nil
end

-- Someone who was told the price of their order is never sent the general offer again.
do
	BFFDB.listen.whisper = true
	advance(200)
	whisper("port to sw pls", "Haggler")
	local t = ticket("Haggler")
	eq("the haggler has an order", t ~= nil and #BFF.Desk.Open(t) > 0, true)
	local n = #sent
	whisper("can i do 30s", "Haggler")
	eq("a counter-offer is not answered by the addon", #sent, n)
	eq("the seller is told about it", ticket("Haggler").haggle, "can i do 30s")
	advance(200)
	n = #sent
	whisper("how much?", "Haggler")
	local last = sent[#sent]
	eq("a bare price question is answered", #sent, n + 1)
	eq("with the price of their own order, not the general offer", last and last.text:find("whisper me", 1, true) == nil and last.text:find("Stormwind", 1, true) ~= nil, true)
	advance(200)
	n = #sent
	whisper("how much?", "Stranger")
	eq("a stranger still gets the general offer", sent[#sent] and sent[#sent].text:find("whisper me", 1, true) ~= nil, true)
end

-- Another mage's advert is not a request.
do
	advance(200)
	for i, line in ipairs({ "portals to if and sw from danrassus - tip what you can", "Portals to IF and SW from Darnassus - tip what you can",
		"ports to SW / IF, tip appreciated", "mage services: portals for tip", "free portals to sw from if" }) do
		trade(line, "Rival" .. i)
		eq("a seller's advert is not listed: " .. line, ticket("Rival" .. i), nil)
	end
	trade("LF portal to SW, will tip", "Buyer")
	eq("a buyer who promises a tip still is", ticket("Buyer") ~= nil, true)
	trade("port to if pls, tipping 50s", "Buyertwo")
	eq("and one who names the tip", ticket("Buyertwo") ~= nil, true)
end

-- what became of our invitations
do
	local inv = Dm.InviteStore()
	for k in pairs(inv) do inv[k] = nil end
	Dm.Invited(true, "2026-12-14") Dm.Answered("other", true, "2026-12-14")
	Dm.Invited(false, "2026-12-14") Dm.Answered("other", false, "2026-12-14")
	Dm.Invited(true, "2026-12-15") Dm.Answered("joined", true, "2026-12-15")
	Dm.Invited(true, "2026-12-15") Dm.Answered("declined", true, "2026-12-15")
	local sum = Dm.InviteSum(7)
	eq("invites: counted", { sum.sent, sum.instant, sum.joined, sum.other, sum.otherInstant, sum.declined, sum.days }, { 4, 3, 1, 2, 1, 1, 2 })
	eq("invites: the newest day only", Dm.InviteSum(1).sent, 2)
	for i = 1, 40 do Dm.Invited(true, ("2027-01-%02d"):format(i)) end
	local n = 0
	for _ in pairs(inv) do n = n + 1 end
	eq("invites: 30 days kept", n, 30)
	for k in pairs(inv) do inv[k] = nil end
end

-- ---- the message a request was taken from shows in the customer's conversation
do
	local Ch = BFF.Chats
	local function pub(who)
		local out = {}
		for _, l in ipairs(Ch.Lines(who .. "-Market")) do if l.where == "c" then out[#out + 1] = l.text .. "@" .. tostring(l.src) end end
		return out
	end
	local auto, open = db.auto, db.open
	db.open = true
	if BFF.Desk.SetAuto then BFF.Desk.SetAuto(1) else db.auto = 1 end
	trade("WTB port to Stormwind", "Zed")
	local t = ticket("Zed")
	eq("asked: a lead is listed", t ~= nil and t.stage, "lead")
	eq("asked: a lead has no conversation yet", pub("Zed"), {})
	eq("asked: nothing unread", Ch.Unread("Zed-Market"), 0)
	if t then
		BFF.Desk.Accept(t)
		eq("asked: ours now, the request is in the conversation", pub("Zed"), { "WTB port to Stormwind@Trade" })
		eq("asked: still nothing unread", Ch.Unread("Zed-Market"), 0)
		trade("WTB port to Stormwind", "Zed")
		eq("asked: the same words are filed once", #pub("Zed"), 1)
		trade("WTB port to Ironforge too", "Zed")
		eq("asked: other words are a new line", #pub("Zed"), 2)
		whisper("port to stormwind pls", "Zed")
		eq("asked: a whisper is not filed twice", #pub("Zed"), 2)
		BFF.Desk.Dismiss(t, true)
	end
	eq("asked: filed by its time", (function()
		Ch.Forget("Yan-Market")
		fire("CHAT_MSG_WHISPER", "hi", "Yan-Market")
		local l = Ch.Lines("Yan-Market")[1]
		Ch.Heard("Yan-Market", "wtb port", "Trade", (l.stamp or 0) - 5)
		return Ch.Lines("Yan-Market")[1].text
	end)(), "wtb port")
	db.auto, db.open = auto, open
end

-- Public chat audit includes ignored chatter. It never uses the sender or loose channel-name matching as data.
do
	local function channel(text, id, name, who)
		fire("CHAT_MSG_CHANNEL", text, who or "Watcher-Market", "", name, "", "", id, 5, name)
	end
	local command = SlashCmdList.BFF
	channel("before", 2, "Trade")
	eq("audit starts off", BFFCharDB.publicAudit, nil)
	local printed = {}
	local oldPrint = BFF.Print
	BFF.Print = function(msg) printed[#printed + 1] = msg end
	command("audit on")
	local full = table.concat({ BFF.L["Trade"], BFF.L["General"], BFF.L["Say and Yell"],
		BFF.L["LookingForGroup and other public channels"] }, " · ")
	eq("audit names enabled sources", printed[1], BFF.L["Recording %s. /reload to stop and save."]:format(full))
	printed = {}
	local rows = BFFCharDB.publicAudit
	local before = #sent
	channel("|Hplayer:Somebody:1|h[Somebody]|h |cffff8000|Htrade:Player-1234:42|h[Enchanting]|h|r", 2, "Trade")
	eq("audit visible text only", rows[1], { channel = "trade", text = "[player] [Enchanting]", result = "none" })
	channel("good morning", 1, "Général")
	fire("CHAT_MSG_SAY", "a", "Watcher")
	fire("CHAT_MSG_YELL", "b", "Watcher")
	eq("audit city channels", { rows[2].channel, rows[3].channel, rows[4].channel }, { "general", "say", "yell" })
	command("audit")
	eq("audit status counts", printed[2], BFF.L["Trade"] .. " 1  ·  " .. BFF.L["General"] .. " 1  ·  " .. BFF.L["Say"] .. " 1  ·  " .. BFF.L["Yell"] .. " 1  ·  " .. BFF.L["LookingForGroup"] .. " 0  ·  " .. BFF.L["Other channels"] .. " 0")
	eq("audit sends nothing", #sent, before)
	channel("private", 0, "Trade - Friends")
	channel("private", nil, "Trade")
	channel("mine", 2, "Trade", "Testmagus-Market")
	for _, k in ipairs({ "WHISPER", "GUILD", "PARTY", "RAID" }) do fire("CHAT_MSG_" .. k, "private", "Watcher") end
	issecretvalue = function(x) return x == "hidden" end
	channel("hidden", 2, "Trade")
	channel("secret sender", 2, "Trade", "hidden")
	issecretvalue = nil
	eq("audit excludes private, own and hidden messages", #rows, 4)
	local zone = GetRealZoneText
	GetRealZoneText = function() return "Westfall" end
	channel("outdoors", 1, "General")
	fire("CHAT_MSG_YELL", "outdoors", "Watcher")
	fire("CHAT_MSG_SAY", "outdoors", "Watcher")
	channel("lfg", 26, "LookingForGroup")
	channel("local", 22, "LocalDefense")
	eq("audit follows enabled public channels everywhere", { rows[5].channel, rows[6].channel, rows[7].channel,
		rows[8].channel, rows[9].channel }, { "general", "yell", "say", "lfg", "other" })
	GetRealZoneText = zone
	IsInInstance = function() return true, "party" end
	fire("CHAT_MSG_SAY", "inside", "Watcher")
	IsInInstance = nil
	db.listen.trade, db.listen.general, db.listen.say = false, false, false
	command("audit on")
	eq("audit omits disabled sources", printed[#printed], BFF.L["Recording %s. /reload to stop and save."]:format(BFF.L["LookingForGroup and other public channels"]))
	channel("LF port SW", 2, "Commerce")
	channel("muted", 1, "Général")
	fire("CHAT_MSG_YELL", "muted", "Watcher")
	fire("CHAT_MSG_SAY", "muted", "Watcher")
	db.listen.other = false
	command("audit on")
	eq("audit warns when all sources are off", printed[#printed], BFF.L["Audit on. Enable public channels in Settings > Listening to start recording."])
	channel("muted", 26, "LookingForGroup")
	db.listen.trade, db.listen.general, db.listen.say, db.listen.other = true, true, true, true
	eq("audit skips channels the radar ignores", #rows, 9)
	channel("WTB portal to Stormwind", 2, "Trade", "Buyer-Market")
	eq("audit records confidence", rows[10].result, "sure")
	eq("audit knows destination and availability", rows[10].matches, { { service = "portal", item = "SW", state = "ready" } })
	db.sell.portal = false
	channel("WTB portal to Stormwind", 2, "Trade")
	db.sell.portal = true
	eq("audit disabled service", rows[11].result, "unsold")
	channel("good morning", 2, "Trade")
	eq("audit no stale disabled result", rows[12].result, "none")
	command("audit off")
	channel("after", 2, "Trade")
	eq("audit off preserves sample", #rows, 12)
	command("audit on")
	for i = 13, 4999 do rows[i] = { channel = "trade" } end
	eq("audit no early notice", BFFAuditNotice, nil)
	fire("CHAT_MSG_YELL", "WTB portal to Stormwind", "Lastbuyer")
	eq("audit visible notice at limit", BFFAuditNotice:IsShown(), true)
	eq("audit notice gives count", BFFAuditNotice.text:GetText():find("5000/5000", 1, true) ~= nil, true)
	eq("audit final breakdown", printed[#printed]:find(BFF.L["Yell"] .. " 3", 1, true) ~= nil, true)
	BFFAuditNotice.scripts.OnClick(BFFAuditNotice)
	command("audit on")
	channel("too many", 2, "Trade")
	eq("audit notice stays dismissed", BFFAuditNotice:IsShown(), false)
	eq("audit capped across restarts", #rows, 5000)
	eq("audit last entry processed", rows[5000].result, "sure")
	-- Streaming must not retain rows, even with a full older sample.
	local active, writes = false, 0
	LoggingChat = function(enable)
		if enable ~= nil then active, writes = enable, writes + 1 end
		return active or nil
	end
	command("audit stream")
	command("audit stream")
	eq("stream enables native log once", { active, writes }, { true, 1 })
	command("audit")
	eq("stream status warns about private chat", printed[#printed], BFF.L["WoW chat logging is on, including private chat. The local collector must run separately. /bff audit off to stop."])
	local function streamTotal(count)
		return BFF.L["Stream heard %d public messages this session. Check the collector for saved counts."]:format(count)
	end
	eq("stream starts at zero", printed[#printed - 2], streamTotal(0))
	channel("new", 2, "Trade")
	channel("same", 1, "General")
	channel("same", 1, "General")
	channel("private", 0, "Trade - Friends")
	channel("self", 1, "General", "Testmagus-Market")
	fire("CHAT_MSG_WHISPER", "hi", "Watcher")
	fire("CHAT_MSG_SAY", "test", "Watcher")
	fire("CHAT_MSG_YELL", "test", "Watcher")
	db.listen.general = false
	channel("muted", 1, "General")
	db.listen.general = true
	command("audit stream")
	eq("repeating stream retains counts", printed[#printed - 2], streamTotal(5))
	eq("stream per-channel counts", printed[#printed - 1], BFF.L["Trade"] .. " 1  ·  " .. BFF.L["General"] .. " 2  ·  " .. BFF.L["Say"] .. " 1  ·  " .. BFF.L["Yell"] .. " 1  ·  " .. BFF.L["LookingForGroup"] .. " 0  ·  " .. BFF.L["Other channels"] .. " 0")
	active = false
	channel("after external stop", 2, "Trade")
	command("audit")
	eq("external stop pauses counts", printed[#printed - 2], streamTotal(5))
	active = true
	eq("stream preserves existing full sample", #BFFCharDB.publicAudit, 5000)
	command("audit off")
	eq("stream turns off owned log", { active, writes }, { false, 2 })
	active = true
	command("audit stream")
	command("audit off")
	eq("does not disable existing logging", { active, writes }, { true, 2 })
	active = false
	command("audit clear")
	command("audit on")
	channel("old", 2, "Trade")
	command("audit stream")
	eq("stream restart begins a new count", printed[#printed - 2], streamTotal(0))
	for i = 1, 500 do channel("new", 2, "Trade") end
	eq("stream reports milestone automatically", printed[#printed], streamTotal(500))
	command("audit")
	eq("stream on-demand count", printed[#printed - 2], streamTotal(500))
	eq("stream suspends ordinary sampling", #BFFCharDB.publicAudit, 1)
	command("audit on")
	eq("switching back stops native log", active, false)
	LoggingChat = function() error("unavailable") end
	command("audit stream")
	channel("still sampling", 2, "Trade")
	eq("failed stream keeps current mode", #BFFCharDB.publicAudit, 2)
	LoggingChat = nil
	BFF.Print = oldPrint
	command("audit clear")
	channel("after clear", 2, "Trade")
	eq("audit cleared", BFFCharDB.publicAudit, nil)
end

-- Timing is opt-in. Only an actual local invite during public chat counts.
do
	local probe, command = BFF.InviteProbe, SlashCmdList.BFFTIME
	local oldPrint, output = BFF.Print, {}
	BFF.Print = function(line) output[#output + 1] = line end
	local tick = 0
	debugprofilestop = function() tick = tick + 0.125 return tick end
	GetFramerate = function() return 92 end
	GetNetStats = function() return 0, 0, 31, 39 end
	db.auto, db.open = 2, true
	eq("timing defaults off", probe.enabled, false)
	command("start")
	trade("LF port to SW", "Timingbuyer")
	eq("one public timing", #probe.rows, 1)
	local row = probe.rows[1] or {}
	eq("timer recorded local interval", (row.us or 0) > 0, true)
	eq("only measurements retained", row, { us = row.us, fps = 92, home = 31, world = 39 })
	whisper("port to sw please", "Privatebuyer")
	trade("WTS portals to SW", "Timingvendor")
	trade("LF port to SW", "Testmagus")
	eq("exclude whispers, adverts and self", #probe.rows, 1)
	command("stop")
	eq("timing disabled", probe.enabled, false)
	eq("timing summary includes p95", output[#output]:find("p95", 1, true) ~= nil, true)
	trade("LF port to SW", "Timingstopped")
	eq("timing stopped", #probe.rows, 1)
	GetFramerate, GetNetStats = nil, nil
	for i = 1, 512 do probe.record(i) end
	eq("bounded timing buffer", #probe.rows, 512)
	eq("reused samples clear missing metrics", probe.rows[1], { us = 512 })
	command("reset")
	eq("timing reset", #probe.rows, 0)
	debugprofilestop, BFF.Print = nil, oldPrint
end

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
