-- Offline test for BFF_Professions: the matcher, then a selling session against a stand-in for the WoW API
-- (the stand-in is the one of tests/smoke.lua). Run:  lua5.1 tests/professions.lua [frFR]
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

-- ---------------------------------------------------------------------------------------------
-- The game as this test needs it: item counts follow the bags, stacks can be split, a profession window.
local checks = 0
local soft, failed = true, 0
local function ok(what, got, want)
	checks = checks + 1
	if soft then
		if got ~= want then failed = failed + 1 print(("FAIL %s: got %s, want %s"):format(what, tostring(got), tostring(want))) end
	else check(what, got, want) end
end
function GetItemCount(id)
	local n = 0
	for _, b in pairs(bags) do if b.id == id then n = n + b.count end end
	return n
end
local function give(id, count) -- into the first free bag slot
	for slot = 1, 16 do
		if not bags[slot] then bags[slot] = { id = id, count = count } return end
	end
end
local function take(id) for slot, b in pairs(bags) do if b.id == id then bags[slot] = nil end end end
C_Container.SplitContainerItem = function(bag, slot, n) local b = bags[slot] b.count = b.count - n picked = { id = b.id, count = n } end
local theirItems = {}
function GetTradeTargetItemInfo(i) local it = theirItems[i] if it then return it.name, nil, it.count end end
function GetTradeTargetItemLink(i) local it = theirItems[i] return it and ("|Hitem:" .. it.id .. "::|h[" .. it.name .. "]|h") or nil end
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id)
	assert(type(caller) == "string")
	return ({ [7068] = 30000, [13463] = 5000, [8925] = 400, [8846] = 2000, [13423] = 8000, [13468] = 600000 })[id]
end } } }

local ALCHEMY = {
	[17635] = { name = "Flask of the Titans", item = 13510, desc = "Increases the player's maximum health by 1200 for 2 hours.",
		reagents = { { 8846, 30, "Gromsblood" }, { 13423, 10, "Stonescale Oil" }, { 13468, 1, "Black Lotus" }, { 8925, 1, "Crystal Vial" } } },
	[17574] = { name = "Greater Fire Protection Potion", item = 13457, desc = "Absorbs 1950 to 3250 fire damage. Lasts 1 hour.",
		reagents = { { 7068, 1, "Elemental Fire" }, { 13463, 1, "Dreamfoil" }, { 8925, 1, "Crystal Vial" } } },
	[7837] = { name = "Fire Protection Potion", item = 6049, desc = "Absorbs 975 to 1625 fire damage.", reagents = { { 4402, 1, "Small Flame Sac" } } },
	[17571] = { name = "Elixir of the Mongoose", item = 13452, desc = "Increases Agility by 25 and chance to get a critical hit by 2% for 1 hour.",
		reagents = { { 13465, 2, "Mountain Silversage" }, { 13466, 2, "Plaguebloom" }, { 8925, 1, "Crystal Vial" } } },
	[17187] = { name = "Transmute: Arcanite", item = 12360, desc = "Turns Thorium and an Arcane Crystal into Arcanite.",
		reagents = { { 12359, 1, "Thorium Bar" }, { 12363, 1, "Arcane Crystal" } } },
	[6624] = { name = "Free Action Potion", item = 5634, desc = "Makes you immune to stun and movement impairing effects for 30 sec.", reagents = {} },
	[17556] = { name = "Major Healing Potion", item = 13446, desc = "Restores 1050 to 1750 health.", reagents = {} },
	[3447] = { name = "Healing Potion", item = 929, desc = "Restores 280 to 360 health.", reagents = {} },
	[17638] = { name = "Flask of Chromatic Resistance", item = 13513, learned = false, reagents = {} },
}
local TAILORING = {
	[18445] = { name = "Mooncloth Bag", item = 14155, reagents = { { 14048, 4, "Bolt of Runecloth" }, { 14342, 1, "Mooncloth" } } },
	[18560] = { name = "Mooncloth", item = 14342, reagents = { { 14256, 2, "Felcloth" } } },
	[18405] = { name = "Runecloth Bag", item = 14046, reagents = { { 14048, 5, "Bolt of Runecloth" } } },
	[18406] = { name = "Runecloth Robe", item = 13858, reagents = { { 14048, 5, "Bolt of Runecloth" } } },
}
local ENCHANTING = { [20034] = { name = "Enchant Weapon - Crusader", reagents = {} } }
local window, cooldownOf, crafted = nil, {}, {}
C_TradeSkillUI = {
	GetTradeSkillLine = function() if window then return window.id, window.name, 300, 300, 0 end end,
	GetAllRecipeIDs = function() local ids = {} for id in pairs(window and window.book or {}) do ids[#ids + 1] = id end table.sort(ids) return ids end,
	GetRecipeInfo = function(id) local r = window.book[id] return r and { name = r.name, learned = r.learned ~= false, recipeID = id } end,
	GetRecipeDescription = function(id) return window.book[id] and window.book[id].desc end,
	GetRecipeNumReagents = function(id) return #window.book[id].reagents end,
	GetRecipeReagentInfo = function(id, i) local r = window.book[id].reagents[i] return r[3], nil, r[2], 0 end,
	GetRecipeReagentItemLink = function(id, i) return "|Hitem:" .. window.book[id].reagents[i][1] .. "::|h[x]|h" end,
	GetRecipeItemLink = function(id) local r = window.book[id] return r.item and ("|Hitem:" .. r.item .. "::|h[" .. r.name .. "]|h") end,
	GetRecipeNumItemsProduced = function() return 1, 1 end,
	GetRecipeCooldown = function(id) return cooldownOf[id] end,
	CraftRecipe = function(id, n) crafted[#crafted + 1] = { id = id, n = n } end,
}
local function open(id, name, book) window = { id = id, name = name, book = book } fire("TRADE_SKILL_SHOW") advance(1) end

BFFProfDB = { chars = { ["Alto-Market"] = { name = "Alto", seen = 5, profs = { [164] = { name = "Blacksmithing",
	list = { { id = 16729, n = "Lionheart Helm", i = 12640 } } } }, cds = {} } } }
local X = {}
loadToc("BFF", "BFF", {})
loadToc("BFF_Mage", "BFF_Mage", {})
BFFEnchantCharDB = { recipes = { [20034] = { name = "Enchant Weapon - Crusader", reagents = {} } } }
loadToc("BFF_Enchanting", "BFF_Enchanting", {})
loadToc("BFF_Professions", "BFF_Professions", X)
BFFCharDB = { on = true } -- the addon is switched on for this character
fire("ADDON_LOADED", "BFF")
fire("PLAYER_LOGIN")
BFF.db.sign = false -- (its own step in tests/smoke.lua)
fire("PLAYER_ENTERING_WORLD")
local L = BFF.L
local module = BFF.modules.professions

step("Reading the profession windows")
ok("silent before a book is read", module.usable(), false)
open(333, "Enchanting", ENCHANTING)
ok("Enchanting is left to its own module", #X.myProfs(), 0)
open(171, "Alchemy", ALCHEMY)
ok("alchemy recipes read", #X.own(171), 8)
ok("usable after the first read", module.usable(), true)
open(197, "Tailoring", TAILORING)
ok("two professions", #X.myProfs(), 2)
ok("one service per profession", #module.services, 2)
local titans = X.recipe("171:17635")
ok("product", titans.item, 13510)
ok("reagents", #titans.reagents, 4)
ok("not learned is not a recipe of ours", X.recipe("171:17638"), nil)
ok("but it is known by name", X.entry("171:17638").name, "Flask of Chromatic Resistance")
ok("catalogue published for the other characters", #BFFProfDB.chars["Testmagus-Market"].profs[171].list, 8)

step("Matching")
local function read(msg, direct, known)
	local req = BFF.Parser.parse(msg, { direct = direct, known = known, profBook = X.book(), profServices = X.has, enchants = {} })
	local parts = {}
	for _, l in ipairs(req and req.lines or {}) do
		if l.module == "professions" then
			local e = l.item and X.entry(l.item)
			parts[#parts + 1] = (l.qty and l.qty > 1 and (l.qty .. "x ") or "") .. (e and e.name or (l.item and ("!" .. l.label)) or ("?" .. l.service))
				.. (l.guess and " ~" or "") .. (l.mats and (" [" .. l.mats .. "]") or "") .. (l.alt and (" @" .. l.alt) or "")
		end
	end
	return table.concat(parts, " + ")
end
ok("name and amount", read("WTB 2 flasks of the titans"), "2x Flask of the Titans")
ok("crafter word, nothing named", read("LF alchemist"), "?alchemy")
ok("any tailor", read("any tailor for mooncloth bag x5?"), "5x Mooncloth Bag")
ok("WTS is not a request", read("WTS flask of the titans 80g"), "")
ok("LFW is not a request", read("alchemist LFW, can make flasks, your mats"), "")
ok("guild recruitment", read("<Sunrise> recruiting, we need alchemists and tailors"), "")
ok("several items", read("need gfpp x5 and mongoose"), "5x Greater Fire Protection Potion + Elixir of the Mongoose")
ok("nickname with a prefix", read("wtb fire prot"), "Greater Fire Protection Potion ~")
ok("transmute, their mats", read("LF arcanite xmute, my mats"), "Transmute: Arcanite [customer]")
ok("item link is exact", read("wtb |cffffffff|Hitem:13510::::::::60:::::|h[Flask of the Titans]|h|r x3"), "3x Flask of the Titans")
ok("can anyone craft", read("can anyone craft free action potions?"), "Free Action Potion")
ok("a healer is not a potion", read("LF healer for strat"), "")
ok("heal is not a potion", read("need heal ubrs"), "")
ok("exact name", read("wtb healing potion"), "Healing Potion")
ok("bare tier pick", read("wtb healing pots"), "Major Healing Potion ~")
ok("whisper, one word", read("titans", true), "Flask of the Titans")
ok("whisper, by effect", read("25 agility elixir pls", true), "Elixir of the Mongoose ~")
ok("whisper, chatter", read("that was a nice run yesterday, the mongoose proc saved us all honestly", true), "")
ok("French", read("cherche alchimiste pour 2 fiole des titans"), "2x Flask of the Titans")
ok("bag by size", read("wtb 16 slot bag"), "Mooncloth Bag")
ok("cooldown cloth, not the bag", read("wtb mooncloth"), "Mooncloth")
ok("listed, not learned", read("wtb flask of chromatic resistance"), "Flask of Chromatic Resistance")
ok("in a pack, not in the book", read("wtb 2 major mana potion"), "2x !major mana potion")
ok("an alt makes it", read("WTB lionheart helm"), "Lionheart Helm @Alto")
ok("no blacksmith here", read("LF blacksmith"), "")
ok("enchants stay with Enchanting", read("LF enchanter for fiery weapon"), "")
ok("your mats", read("need 3 gfpp your mats", true), "3x Greater Fire Protection Potion [seller]")
for _, msg in ipairs({ "LFM UBRS need tank and healer", "LF port to IF pls", "WTB water x4", "any mage for portal to SW?", "need 1 more dps for strat live",
	"WTB [Arcanite Reaper] pst", "can someone summon me to BRM", "lf enchanter +15 agi 2h my mats", "who can open lockbox?", "anyone selling runecloth?",
	"WTB arcane crystal 30g", "need a tank for the fire lord, free loot", "cherche un mage pour un portail svp", "LF tailor LFW?" }) do
	ok("not for us: " .. msg, read(msg), "")
end
ok("search like a customer", X.search("fire prot", X.own(171))[1].name, "Greater Fire Protection Potion")


step("Not in the book: the nearest we have")
local function lineOf(msg, direct)
	local req = BFF.Parser.parse(msg, { direct = direct, profBook = X.book(), profServices = X.has, enchants = {} })
	for _, l in ipairs(req and req.lines or {}) do if l.module == "professions" then return l end end
end
local near = module.closest(lineOf("wtb superior healing potion"), "en")
ok("same potion, nearest strength", near and X.entry(near.key).name, "Major Healing Potion")
ok("a different thing of the same kind is not near", module.closest(lineOf("wtb flask of chromatic resistance"), "en"), nil)
ok("nothing near", module.closest(lineOf("wtb 2 major mana potion"), "en"), nil)
ok("a recipe we have needs no offer", module.closest(lineOf("wtb major healing potion"), "en"), nil)
ok("the bubble: no real link, no bubble", module.lineLink(lineOf("wtb flask of the titans")), nil)
C_TradeSkillUI.GetRecipeLink = function(id) return "|cffffd000|Henchant:" .. id .. "|h[Alchemy: x]|h|r" end
ok("the bubble: the recipe's link", module.lineLink(lineOf("wtb flask of the titans")), "|cffffd000|Henchant:17635|h[Alchemy: x]|h|r")
ok("in a whisper: amount and link", module.describeChat(lineOf("wtb 2 flasks of the titans"), "en"), "2 x |cffffd000|Henchant:17635|h[Alchemy: x]|h|r")
ok("an offer names it by its link", module.closest(lineOf("wtb superior healing potion"), "en").text, "|cffffd000|Henchant:17556|h[Alchemy: x]|h|r")
C_TradeSkillUI.GetRecipeLink = nil

soft = false
if failed > 0 then error(failed .. " matching checks failed") end
step("Their materials: trade check, craft queue, hand-over")
trade("WTB 2 flask of the titans", "Anna")
ok("a finished item buyer needs a shop supplying the product", ticket("Anna"), nil)
do
	local function matches(text, direct)
		local opts = module.parseOpts()
		opts.direct = direct
		local req = BFF.Parser.parse(text, opts)
		return req and req.lines[1] and req.lines[1].item
	end
	local flask = "171:17635"
	ok("finished flask, customer supplies materials", matches("WTB [Flask of the Titans]"), nil)
	ok("linked flask, customer supplies materials", matches("buying |Hitem:13510|h[Flask of the Titans]|h"), nil)
	ok("direct order still works", matches("WTB Flask of the Titans", true), flask)
	ok("request with fee", matches("WTB Flask of the Titans for mats + fee"), flask)
	ok("shorthand for materials", matches("WTB Flask of the Titans, I have mat"), flask)
	ok("ask for an alchemist", matches("WTB Flask of the Titans, LF alchemist"), flask)
	for _, way in ipairs({ "stock", "mine" }) do
		BFFProfCharDB.way[flask] = way
		ok("finished flask, shop supplies it: " .. way, matches("WTB Flask of the Titans"), flask)
	end
	BFFProfCharDB.way[flask] = nil
end
trade("WTB 2 flask of the titans crafted", "Anna")
local anna = ticket("Anna")
ok("a lead", anna ~= nil and #anna.lines, 1)
ok("their materials by default", X.how(anna.lines[1]), "theirs")
ok("servable", anna.lines[1].state, "ready")
ok("counted as asked", BFFProfCharDB.asked["171:17635"], 1)
BFF.Desk.Accept(anna, true)
join("Anna")
advance(2)
local a = module.step(anna)
ok("first: a trade for the materials", a.kind, "trade")
ok("mats: all to bring", BFF.Mats.AskLine(anna, "en"), "mats to bring: 60x Gromsblood 20x Stonescale Oil 2x Black Lotus 2x Crystal Vial")
do
	local sends = module.chatSends("Anna", anna)
	ok("chat: a book without a whole-book link still offers sections", #sends == 2 and not sends[1].off and type(sends[1].menu), "function")
	ok("chat: the materials icon is still available", sends[2].off, false)
	local n = #sentChat
	sends[1].run()
	ok("no link saved: left-click sends nothing to the customer", #sentChat, n)
	sends[2].run()
	ok("chat: the materials go to her in party chat", sentChat[n + 1] and (sentChat[n + 1].kind .. " " .. sentChat[n + 1].text),
		"PARTY mats to bring: 60x Gromsblood 20x Stonescale Oil 2x Black Lotus 2x Crystal Vial")
end
openTrade("Anna")
theirItems = { { id = 8846, name = "Gromsblood", count = 60 }, { id = 13423, name = "Stonescale Oil", count = 20 }, { id = 2589, name = "Linen Cloth", count = 3 } }
fire("TRADE_TARGET_ITEM_CHANGED", 1)
local chk = X.tradeCheck(anna)
ok("missing materials", X.names(chk.missing), "2 Black Lotus, 2 Crystal Vial")
ok("wrong item", X.names(chk.wrong), "3 Linen Cloth")
theirItems = { { id = 8846, name = "Gromsblood", count = 60 }, { id = 13423, name = "Stonescale Oil", count = 20 },
	{ id = 13468, name = "Black Lotus", count = 2 }, { id = 8925, name = "Crystal Vial", count = 2 } }
fire("TRADE_TARGET_ITEM_CHANGED", 3)
ok("all in", X.tradeCheck(anna).ok, true)
give(8846, 60) give(13423, 20) give(13468, 2) give(8925, 2)
completeTrade("Anna", 0)
theirItems = {}
ok("their materials remembered", anna.matsGot and anna.matsGot[13468], 2)
ok("not the wrong item", anna.matsGot and anna.matsGot[2589], nil)
ok("mats: nothing missing, nothing to ask", BFF.Mats.AskLine(anna, "en"), nil)
a = module.step(anna)
ok("then: craft", a.kind .. " " .. a.count, "craft 2")
ok("queue", #X.queue() .. " " .. X.queue()[1].crafts, "1 2")
open(197, "Tailoring", TAILORING)
BFF.Desk.ClickAction(a)
ok("wrong window: nothing crafted", #crafted, 0)
open(171, "Alchemy", ALCHEMY)
BFF.Desk.ClickAction(a)
ok("crafted from the button click", crafted[1].id .. " x" .. crafted[1].n, "17635 x2")
take(8846) take(13423) take(13468) take(8925)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 17635) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", 17635)
give(13510, 2)
fire("BAG_UPDATE_DELAYED")
ok("made for her", anna.lines[1].made, 2)
ok("her materials are used up", anna.matsGot, nil)
a = module.step(anna)
ok("then: hand over", a.kind, "trade")
openTrade("Anna")
ok("whole stack through the core", #module.tradeItems(anna), 1)
BFF.Trade.Fill()
advance(1)
completeTrade("Anna", 20000)
ok("line done", anna.lines[1].done, true)
ok("counted as done", BFFProfCharDB.done["171:17635"], 2)
ok("flasks left the bags", GetItemCount(13510), 0)
leave("Anna")

step("The materials for more than they ordered: more on the order")
trade("WTB flask of the titans, my mats", "Bea")
local bea = ticket("Bea")
BFF.Desk.Accept(bea, true)
join("Bea")
advance(2)
ok("one flask ordered", bea.lines[1].qty or 1, 1)
openTrade("Bea")
theirItems = { { id = 8846, name = "Gromsblood", count = 60 }, { id = 13423, name = "Stonescale Oil", count = 20 },
	{ id = 13468, name = "Black Lotus", count = 2 }, { id = 8925, name = "Crystal Vial", count = 2 } }
fire("TRADE_TARGET_ITEM_CHANGED", 4)
fire("TRADE_ACCEPT_UPDATE", 0, 1)
give(8846, 60) give(13423, 20) give(13468, 2) give(8925, 2)
completeTrade("Bea", 0)
theirItems = {}
ok("the materials for two: two on the order", bea.lines[1].qty, 2)
ok("the order says so", X.describe(bea.lines[1], "en"), "2 x Flask of the Titans")
ok("nothing more is missing", BFF.Mats.AskLine(bea, "en"), nil)
ok("then: craft two", module.step(bea).count, 2)
-- a whole set more again, a second time: counted once
local qty = bea.lines[1].qty
BFF.Mats.Extra(bea, {})
ok("the same materials looked at again add nothing", bea.lines[1].qty, qty)
take(8846) take(13423) take(13468) take(8925)
BFF.Desk.Dismiss(bea)
leave("Bea")

step("Materials for something they never ordered: found by what it takes")
join("Cora") advance(1)
openTrade("Cora")
theirItems = { { id = 8846, name = "Gromsblood", count = 30 }, { id = 13423, name = "Stonescale Oil", count = 10 },
	{ id = 13468, name = "Black Lotus", count = 1 }, { id = 8925, name = "Crystal Vial", count = 1 } }
fire("TRADE_TARGET_ITEM_CHANGED", 4)
fire("TRADE_ACCEPT_UPDATE", 0, 1)
completeTrade("Cora", 0)
theirItems = {}
advance(1)
local cora = ticket("Cora")
ok("the flask is on their order", cora and cora.lines[1] and X.describe(cora.lines[1], "en"), "Flask of the Titans")
ok("ready to make", cora and cora.stage, "ready")
if cora then BFF.Desk.Dismiss(cora) end
leave("Cora")

step("Stock shelf: a sale from the bags, split to the count")
BFFProfCharDB.way["171:17574"] = "stock"
X.setShelfPrice(13457, 50000)
give(13457, 20)
ok("shelf", X.shelf()[1].e.name .. " x" .. X.shelf()[1].count, "Greater Fire Protection Potion x20")
whisper("5 gfpp pls", "Bob")
local bob = ticket("Bob")
ok("stock order", bob.lines[1].qty .. " " .. X.how(bob.lines[1]) .. " " .. bob.lines[1].state, "5 stock ready")
ok("price of the lot", BFF.Desk.Required(bob), 250000)
BFF.Desk.Accept(bob, true)
join("Bob")
advance(2)
ok("hand over", module.step(bob).kind, "trade")
openTrade("Bob")
ok("a split is ours to place", #module.tradeItems(bob)[1], 0)
X.Place(bob)
advance(1)
ok("five in the trade window", tradeItems[1] and tradeItems[1].count, 5)
fire("TRADE_PLAYER_ITEM_CHANGED", 1)
BFF.Trade.Current().given = { [13457] = 5 }
completeTrade("Bob", 250000)
ok("sold", bob.lines[1].done, true)
ok("the count follows the bags", X.shelf()[1].count, 15)
leave("Bob")

step("Not in the book, by whisper: the nearest is offered, a yes takes it")
local before = #sentChat
whisper("can you make superior healing potion? my mats", "Eli")
advance(3)
local eli = ticket("Eli")
local said = sentChat[before + 1]
ok("one whisper names the nearest", said and said.text, "sorry Eli, I don't have superior healing potion - the closest I have is Major Healing Potion, want that one?")
whisper("yes please", "Eli")
advance(3)
ok("a yes makes it their order", eli and X.entry(eli.lines[1].item).name .. " " .. eli.lines[1].state, "Major Healing Potion ready")

step("My materials, profit")
BFF.db.prices.alchemy = { mode = "own_mats", amount = 10000 }
ok("material cost from Auctionator", X.matCost(X.recipe("171:17574")), 35400)
X.setMatPrice(7068, 20000)
ok("a typed price wins", X.matCost(X.recipe("171:17574")), 25400)
BFFProfCharDB.way["171:17574"] = nil
ok("price: cost + fee", module.priceOf({ service = "alchemy", item = "171:17574", module = "professions" }).amount, 35400)
BFFProfCharDB.price["171:17635"] = 1500000
ok("best margin first", X.ranked(171)[1].e.name, "Flask of the Titans")
ok("profit", X.ranked(171)[1].profit, 1500000 - (30 * 2000 + 10 * 8000 + 600000 + 400))
ok("no stock, no materials", module.verdict({ service = "alchemy", item = "171:17635", module = "professions", qty = 1 }), "materials")

step("Cooldowns")
cooldownOf[17187] = 172800
open(171, "Alchemy", ALCHEMY)
ok("tracked", X.cooldowns()[1].name, "Transmute: Arcanite")
ok("not ready: no token", BFF.Fill("WTS {offer} {cooldowns}", { offer = "x" }), "WTS x")
ok("a transmute on cooldown cannot be served", module.verdict({ service = "alchemy", item = "171:17187", module = "professions", mats = "customer" }), "cooldown")
cooldownOf[17187] = nil
advance(172900)
ok("one local notice", X.checkCooldowns(), 1)
ok("said once", X.checkCooldowns(), 0)
ok("advert token", BFF.Fill("WTS x, {cooldowns}", BFF.Advert.Tokens(locale == "frFR" and "fr" or "en")), "WTS x, Transmute: Arcanite " .. (locale == "frFR" and "prêt" or "ready"))
ok("remembered for the account", BFFProfDB.chars["Testmagus-Market"].cds["171:17187"] ~= nil, true)

step("Batch order with a deposit and a due time")
local order = X.AddOrder("Cara", "171:17574", 20, 100000, 2)
ok("in the queue with the customers' orders", X.queue()[#X.queue()].who, "Cara")
ok("15 on the shelf, 5 to make", X.queue()[#X.queue()].crafts, 5)
ok("materials check before crafting", select(2, X.Craft(X.recipe("171:17574"), 5)), "materials")
ok("left to pay: shelf price of the lot minus the deposit", X.orderRest(order), 20 * 50000 - 100000)
local before = #sentChat
give(13457, 5)
fire("BAG_UPDATE_DELAYED")
ok("pickup whisper is opt-in", #sentChat, before)
order.readySaid = nil
BFF.db.msgOn.profPickup = true
fire("BAG_UPDATE_DELAYED")
advance(3)
ok("pickup whisper once opted in", sentChat[#sentChat].target, "Cara")
openTrade("Cara")
X.PlaceItems({ { item = 13457, qty = 20 } })
advance(2)
fire("UI_INFO_MESSAGE", 1, "Trade complete.")
TradeFrame.shown = false
fire("TRADE_CLOSED")
advance(2)
ok("picked up: the order is closed", #BFFProfCharDB.orders, 0)
tradePartner, tradeItems = nil, {}
for slot, b in pairs(bags) do if b.locked then bags[slot] = nil end end

step("Asked for, not in the book; a recipe learned")
trade("WTB lionheart helm craft", "Dan")
ok("counted with the alt's name", BFFProfCharDB.missed["164:16729"].alt, "Alto")
window.book[17638].learned = nil
local spellInfo = GetSpellInfo
function GetSpellInfo(id) return spellInfo(id) or (ALCHEMY[id] and ALCHEMY[id].name) end
fire("NEW_RECIPE_LEARNED", 17638)
ok("learned without the window", X.recipe("171:17638") ~= nil, true)

step("Two wishes in two messages are two orders")
whisper("flask of the titans pls", "Eve")
whisper("and gfpp pls", "Eve")
ok("both kept", #ticket("Eve").lines, 2)
ok("two different items", ticket("Eve").lines[1].item ~= ticket("Eve").lines[2].item, true)
whisper("gfpp", "Eve")
ok("the same one again is not a third", #ticket("Eve").lines, 2)

step("The tab")
BFF.UI.ShowPage("professions")
BFF.UI.Refresh()
X.page.sel = "171:17574"
X.page.show = "profit"
BFF.UI.Refresh()
X.page.show = "alts"
BFF.UI.Refresh()
ok("the tab drew its rows", #X.page.rows > 0, true)
ok("memory is bounded", #BFFProfCharDB.orders <= X.MAX_ORDERS, true)

step("Real requests: what players wrote, read with the recipes they name")
-- Lines players wrote on the public Blizzard forums (WoW Forever, Classic and others; English and French), kept as
-- written, typos and all, December 2026. Most are thread titles or posts, the nearest thing to a Trade line on record.
-- The second half are look-alikes that are not requests: crafter adverts, sales, groups, guilds, enchanters.
X.page.sel = nil
TAILORING[12065] = { name = "Mageweave Bag", item = 10050, reagents = {} }
TAILORING[18436] = { name = "Robe of Winter Night", item = 14136, reagents = {} }
TAILORING[18454] = { name = "Gloves of Spell Mastery", item = 14146, reagents = {} }
TAILORING[23664] = { name = "Bloodvine Vest", item = 19682, reagents = {} }
open(197, "Tailoring", TAILORING)
open(164, "Blacksmithing", {
	[16729] = { name = "Lionheart Helm", item = 12640, reagents = {} }, [16991] = { name = "Arcanite Reaper", item = 12784, reagents = {} },
	[21161] = { name = "Sulfuron Hammer", item = 17193, reagents = {} }, [23043] = { name = "Nightfall", item = 19169, reagents = {} },
	[16731] = { name = "Enchanted Thorium Breastplate", item = 12618, reagents = {} },
	[24139] = { name = "Dawnbringer Shoulders", item = 19691, reagents = {} }, [16650] = { name = "Thorium Belt", item = 12424, reagents = {} },
	[9811] = { name = "Phantom Blade", item = 7961, reagents = {} } })
open(165, "Leatherworking", {
	[19107] = { name = "Devilsaur Leggings", item = 15062, reagents = {} }, [19084] = { name = "Devilsaur Gauntlets", item = 15063, reagents = {} },
	[19050] = { name = "Red Dragonscale Breastplate", item = 15047, reagents = {} },
	[20855] = { name = "Black Dragonscale Boots", item = 16984, reagents = {} }, [22727] = { name = "Core Armor Kit", item = 18251, reagents = {} },
	[20849] = { name = "Chromatic Gauntlets", item = 16980, reagents = {} }, [99001] = { name = "Sewing Machine", item = 99001, reagents = {} } })
open(202, "Engineering", { [22795] = { name = "Core Marksman Rifle", item = 18282, reagents = {} },
	[12594] = { name = "Fire Goggles", item = 10501, reagents = {} } })
soft = true
for _, r in ipairs({
	{ "LF BS lionheart my mats + tip", "Lionheart Helm [customer]" },
	{ "Looking for a BS alliance pve side that can craft lionheart my mats + tip.", "Lionheart Helm [customer]" },
	{ "LF Blacksmith to make Lionheart helm. My mats + tip", "Lionheart Helm [customer]" },
	{ "Looking for lionheart crafter my mats+tip", "Lionheart Helm [customer]" },
	{ "Looking for Axemaster Blacksmith", "?blacksmithing" },
	{ "Looking for blacksmith (rp pve, horde)", "?blacksmithing" },
	{ "LF Master Axesmith on Horde with Nightfall my mats + nice tip", "Nightfall [customer]" },
	{ "LF Master Axesmith with Nightfall recipe in Classic Era Horde Mankrik server. My mats +69g tip. Whisper Tztokjad-Mankrik. Ty!", "Nightfall [customer]" },
	{ "Looking for someone to craft arcanite reaper with my mats. Will tip.", "Arcanite Reaper [customer]" },
	{ "Any weaponsmiths able to craft an Arcanite Reaper on Nightslayer (h)?", "Arcanite Reaper" },
	{ "(Destromath) LF BS who can craft Sulfuron Hammer", "Sulfuron Hammer" },
	{ "<A> LF BS with Dawnbringer Shoulders and WTB Belt of the Ordained", "Dawnbringer Shoulders" },
	{ "who can make Lionheart Helm, HMU so we can trade in neutral AH", "Lionheart Helm" },
	{ "Looking for someone to craft Lionheart Helm on Pagle Horde. DM me in game Rickas.", "Lionheart Helm" },
	{ "Hi new on Earthfury and wondering if anyone has LionHeart recipe yet?", "Lionheart Helm" },
	{ "LF BS to make Enchanted Thorium Breastplate", "Enchanted Thorium Breastplate" },
	{ "LF Blacksmith", "?blacksmithing" },
	{ "LF BS on Dreadmaul to craft Inflatable Mount Shoes. Have mats.", "?blacksmithing [customer]" },
	{ "LF Blacksmith to upgrade my weapon to 476ilvl I have mats and will tip", "?blacksmithing [customer]" },
	{ "Cherche forgeron lame fantome Sulfuron [A]", "?blacksmithing" },
	{ "je cherche un forgeron sur Sulfuron côté ally pour craft une lame fantome, j'ai les compos. Bien entendu je paie une commission.", "?blacksmithing [customer]" },
	{ "Need Forgeron SVP", "?blacksmithing" },
	{ "Je cherche un forgeron pouvant me craft cette pièce \" Cuirasse en thorium enchanté \" svp.", "Enchanted Thorium Breastplate" },
	{ "Cherche forgeron pour craft [Cuirasse flamboyante du Murloc]", "?blacksmithing" },
	{ "je cherche un forgeron coté horde sachant crafter l'épée Garde noire", "?blacksmithing" },
	{ "Cherche Forgeron HL spé épée sur Finkle", "?blacksmithing" },
	{ "je cherche un forgeron coté alliance capable de crafter la Rapière Flamboyante, épée niveau 51 j'ai les compos et je laisserais une petite commission", "?blacksmithing [customer]" },
	{ "j'ai besoin d'un forgeron avec le craft de la dague amnistie noire. J'ai les compos", "?blacksmithing [customer]" },
	{ "y'a t il un forgeron spé hache ayant le plan de crépuscule sur le serveur svp ?", "?blacksmithing" },
	{ "I am looking for a tailor who is at least 225 skill or preferably 260. I have mats for mageweave and runecloth bags. Will tip for sure. Please hit me up in game Xfk", "Mageweave Bag [customer] + Runecloth Bag [customer]" },
	{ "[A] LF Tailor w/ Pattern: Robe Of Winter Night", "Robe of Winter Night" },
	{ "Does any tailor have gloves of spell mastery yet?", "Gloves of Spell Mastery" },
	{ "[A] LF tailor to make Gloves of Spell Mastery", "Gloves of Spell Mastery" },
	{ "LF Tailor: Stormcloth Vest", "?tailoring" },
	{ "LF a Tailor to craft the Flameheart Vest. Have mats // Will tip!", "?tailoring [customer]" },
	{ "I need a tailor to make two seabreeze saddle blankets. I have the mats and will tip.", "?tailoring [customer]" },
	{ "LF tailor - 262 hands - got mats and tip", "?tailoring [customer]" },
	{ "Cherche couturier pour faire un torse qu'ont peut plus apprendre", "?tailoring" },
	{ "je cherche un couturier qui pourrait me faire le [ Gilet en étoffe-tempête ]", "?tailoring" },
	{ "LF LW With Sewing machine pattern tipping 15g, have mats", "Sewing Machine [customer]" },
	{ "WTB Sewing machine craft 5g Alliance PVE", "Sewing Machine" },
	{ "i need a red dragonscale breastplate made. my mats will tip horde whitemane cluster", "Red Dragonscale Breastplate [customer]" },
	{ "Looking for a Horde Leatherworker that can craft Devilsaur Legs and Gloves", "Devilsaur Leggings + Devilsaur Gauntlets" },
	{ "LF LW w/ Black dragonscale boots", "Black Dragonscale Boots" },
	{ "Looking for a LW to make the leather chest piece from the trolls, have mats and will tip. Pst Grimfate in game", "?leatherworking [customer]" },
	{ "I am looking to have some core leather armor kits crafted. Will tip generously!", "Core Armor Kit" },
	{ "Lf lw and Enchanter, old world recipes", "?leatherworking" },
	{ "I'm looking for a LW capable of crafting Scourged Scales", "?leatherworking" },
	{ "LF LW Magtheridon Alliance to craft rank 4 legendary boots. Got mats. Will tip", "?leatherworking [customer]" },
	{ "Je cherche un travailleur du cuir pouvant craft les Gantelets chromatiques coté Horde.", "?leatherworking" },
	{ "Cherche Tdc côté alliance svp", "?leatherworking" },
	{ "LF TDC Bottes cuir rang 6 ELUNE/VARI", "?leatherworking" },
	{ "Je cherche un crafteur TDC rang 6. Je fourni bien sur les compos + un commission.", "?leatherworking [customer]" },
	{ "Cherche TDC pour R6 Gants en mailles", "?leatherworking" },
	{ "Cherche un tdc spe toxine sur dalaran", "?leatherworking" },
	{ "[H] LF Alchemist - Transmute Arcanite Bars (my mats)", "Transmute: Arcanite [customer]" },
	{ "Need 2x Flask of the Titans crafted (have mats + tip)", "2x Flask of the Titans [customer]" },
	{ "LF ALCH/LF ENCH LINK", "?alchemy" },
	{ "LF Alchemist or LF Mage", "?alchemy" },
	{ "[H] LF alchemist rank 3 flasks", "?alchemy" },
	{ "is there any alchemist who could make me an unbending potion from Legion", "?alchemy" },
	{ "Je cherche un alchimiste pour me fabriquer une Potion d'intelligence draenique. Je peux fournir les compos ou l'acheter à prix raisonnable.", "?alchemy [customer]" },
	{ "Looking for a max engineer", "?engineering" },
	{ "looking for some one that can make or sell plans for Core Marksman Rifle", "Core Marksman Rifle" },
	{ "Cant seem to find engineers in trade chat - Im looking for someone on Bleeding Hollow to make [Khorium Power Core]", "?engineering" },
	{ "Cherche ingénieur pour faire des lunettes standard", "?engineering" },
	{ "J'ai les compos pour des lunettes standard et je recherche donc un ingénieur s'il vous plait.", "?engineering [customer]" },
	{ "LF BS/LW/chanter", "?blacksmithing + ?leatherworking" },
	{ "Leatherworker LFW, free with your mats.", "" },
	{ "Blacksmith LFW 20G payment", "" },
	{ "Come to Farmer Joes Enchanting Emporium!300 enchanter LFW [Enchant Weapon - Crusader] 75g my mats", "" },
	{ "300 JC LFW, pst", "" },
	{ "[Tradeskill] LFW, free your mat", "" },
	{ "/2 LFW [Leatherworking] Meri's Crafts is Open! Mail Boots and Belt ready", "" },
	{ "LFW 225 LW", "" },
	{ "225 Enchanting LFW", "" },
	{ "Armoursmith LFW - Alliance (message me your offer for service charge, your mats) DI Legs DI Bracers DI Chest FC Shoulders LIONHEART HELM", "" },
	{ "[A] Tailor LFW - Gloves of Spell Mastery", "" },
	{ "Horde Engineer with Core Marksman Rifle pattern LFW!", "" },
	{ "Your mats plus a modest crafting fee to be discussed. Arcanite Reaper HOOOOOOOO!!", "" },
	{ "Can craft Arcanite Reaper, Annihilator, and other rare recipes.", "" },
	{ "is now able to craft the Lionheart Helm. Message in game or discord", "" },
	{ "Please contact me here or in game for crafts! No fees, but a tip is always appreciated of course.", "" },
	{ "Crafting Plate Legendaries - your mats, no tips", "" },
	{ "Selling mooncloth bags 27g per bag pst Notahippo", "" },
	{ "wts 4str 4stam leather belt", "" },
	{ "wts Peacebloom 100 stacks, 5k each stack. PST.", "" },
	{ "WTS RFC quest run 7 min 5g PST", "" },
	{ "WTS PORTAL", "" },
	{ "LF1M DPS RFC, pst!", "" },
	{ "LF1M DM No Rouges", "" },
	{ "<GoldenGill> is recruiting! [H] [NA] [PVP] [LGBT Friendly] [Wed-Thurs]", "" },
	{ "Need someone to craft that armor piece quickly? Come join Currently Online!", "" },
	{ "[Uldaman/ Drek'Thar] commerce tout métier, passez vos commandes", "" },
	{ "cherche des travailleur du cuir a qui vendre mon depecage", "" },
	{ "lf enchanter X enchant my mats", "" },
	{ "LF Enchanter", "" },
}) do
	ok("real: " .. r[1], read(r[1]), r[2])
end
soft = false
if failed > 0 then error(failed .. " real-request checks failed") end

step("Share a book or one section in a conversation")
do
	local fr = locale == "frFR"
	local C, chat = C_TradeSkillUI, BFF.ChatWindows
	local function button(w, id)
		for _, b in ipairs(w.sends) do if b.shown and b.send.id == id then return b end end
		error("missing send icon: " .. id)
	end
	local function click(b, which) b.scripts.OnClick(b, which or "LeftButton") end
	local function choose(text)
		assert(BFFMenu:IsShown())
		for _, row in ipairs(frames) do
			if row.shown and row.pick and row.tick and row.text.text == text then click(row) return end
		end
		error("missing menu row: " .. text)
	end
	local function link(id)
		return "|cffffd000|Henchant:" .. id .. "|h[Enchanting: " .. BFFEnchantCharDB.recipes[id].name .. "]|h|r"
	end
	-- A saved book, no order, no open profession window. Include an unticked recipe and several ranks.
	window, party = nil, {}
	BFFEnchantCharDB = { recipes = {
		[7418] = { name = "Enchant Bracer - Inferior Stamina" }, [7457] = { name = "Enchant Bracer - Minor Stamina" },
		[7766] = { name = "Enchant Bracer - Minor Spirit" }, [7779] = { name = "Enchant Bracer - Minor Agility" },
		[7782] = { name = "Enchant Bracer - Minor Strength" }, [20010] = { name = "Enchant Bracer - Superior Strength" },
		[7420] = { name = "Enchant Chest - Inferior Stamina" },
	}, others = { [13939] = { name = "Enchant Bracer - Greater Strength" } }, off = { ["bracer:strength:superior"] = true } }
	local lookups = 0
	C.GetRecipeLink = function(id) lookups = lookups + 1 return link(id) end
	chat.Reset()
	BFF.db.ui.chatWindows, BFF.db.ui.chatLarge = "separate", false
	chat.Add("Nia-Market")
	local w = chat.Windows()[1]
	ok("small chat", w.small, true)
	local book = button(w, "enchBook")
	local prompt = fr and "Chuchotez !ench" or "Whisper !ench"
	local function checkBook(text)
		ok("the command comes before the book", text:sub(1, #prompt), prompt)
		ok("only one command", select(2, text:gsub("!ench", "")), 1)
		ok("the original book link stays whole", text:find(BFFEnchantCharDB.bookLink, 1, true) ~= nil, true)
		ok("book fits one line", #text <= 255, true)
	end
	ok("choice arrow", book.more.shown, true)
	local n = #sentChat
	local menu = book.send.menu
	book.send.menu = nil -- older module, before it offered sections
	click(book, "RightButton")
	ok("a missing menu never sends the whole book", #sentChat, n)
	book.send.menu = function() return {} end
	click(book, "RightButton")
	ok("an empty menu never sends the whole book", #sentChat, n)
	book.send.menu = menu
	click(book, "RightButton")
	ok("opening the book menu sends nothing", #sentChat, n)
	ok("opening the menu needs no links", lookups, 0)
	choose((fr and "Brassards" or "Bracers") .. " (6)")
	ok("the menu closes when picked", BFFMenu:IsShown(), false)
	ok("only the chosen slot is looked up", lookups, 6)
	ok("only the first line goes at once", #sentChat, n + 1)
	for i = 1, 5 do advance(0.61) end
	local parts = {}
	for i = n + 1, #sentChat do
		local msg = sentChat[i]
		ok("whisper to this customer", msg.kind .. " " .. msg.target, "WHISPER Nia-Market")
		ok("fits in a chat line", #msg.text <= 255, true)
		parts[#parts + 1] = msg.text
	end
	ok("long section uses more than one line", #parts > 1, true)
	local complete = table.concat(parts, " ")
	for _, id in ipairs({ 7418, 7457, 7766, 7779, 7782, 20010 }) do
		ok("whole bracer link " .. id, complete:find(link(id), 1, true) ~= nil, true)
	end
	ok("nothing duplicated or from other sections", select(2, complete:gsub("|Henchant:", "")), 6)
	join("Nia")
	chat.Open("Nia-Market")
	w = chat.Windows()[1]
	ok("large chat", w.small, false)
	book = button(w, "enchBook")
	BFFEnchantCharDB.bookLink = "|Htrade:333:300:300|h[Enchanting]|h"
	click(book, "RightButton")
	choose((fr and "Plastron" or "Chest") .. " (1)")
	ok("party receives just the chest link", sentChat[#sentChat].kind .. " " .. sentChat[#sentChat].text, "PARTY " .. link(7420))
	advance(1)
	click(book)
	checkBook(sentChat[#sentChat].text)
	ok("the whole book follows the default party channel", sentChat[#sentChat].kind, "PARTY")
	advance(1)
	BFF.Chats.SetRoute("Nia-Market", "w")
	n = #sentChat
	click(book)
	ok("the book follows the whisper choice even in a group", sentChat[n + 1].kind, "WHISPER")
	ok("only the chosen customer receives the book", sentChat[n + 1].target, "Nia-Market")
	checkBook(sentChat[n + 1].text)
	advance(1)
	ok("no duplicate party message", #sentChat, n + 1)
	local original = BFFEnchantCharDB.bookLink
	local function longLink(bytes)
		return (original:gsub("333", string.rep("3", 3 + bytes - #original)))
	end
	BFFEnchantCharDB.bookLink = longLink(238)
	click(book)
	checkBook(sentChat[#sentChat].text)
	advance(1)
	BFFEnchantCharDB.bookLink = longLink(255)
	n = #sentChat
	click(book)
	advance(1)
	ok("command still sent for a full-length link", sentChat[n + 1].text, prompt)
	ok("full-length link stays intact", sentChat[n + 2].text, BFFEnchantCharDB.bookLink)
	ok("the link follows the same whisper route", sentChat[n + 2].target, "Nia-Market")
	advance(1)
	BFFEnchantCharDB.bookLink = original
	BFFEnchantCharDB.opt.browse = false
	click(book)
	ok("no command when browsing is off", sentChat[#sentChat].text:find("!ench"), nil)
	ok("can still send the link", sentChat[#sentChat].text:find(original, 1, true) ~= nil, true)
	BFFEnchantCharDB.opt.browse = nil
	advance(1)
	click(book, "RightButton")
	choose((fr and "Plastron" or "Chest") .. " (1)")
	ok("whisper chosen for a group member", sentChat[#sentChat].kind, "WHISPER")
	advance(1)
	leave("Nia")
	chat.Reset()
	BFF.db.ui.chatWindows = "tabs"
	chat.Open("Ona-Market")
	n = #sentChat
	click(button(BFFChat, "enchBook"), "RightButton")
	ok("right-click in tabbed chat sends nothing", #sentChat, n)
	choose((fr and "Plastron" or "Chest") .. " (1)")
	ok("tabbed chat sends the selected recipes to this customer", sentChat[n + 1].target .. " " .. sentChat[n + 1].text, "Ona-Market " .. link(7420))
	advance(1)
	chat.Reset()
	BFF.db.ui.chatWindows = "separate"

	-- Fresh and old-style books, with and without a cached whole-book link.
	BFFProfCharDB = {}
	X.forget()
	local bagsTitle = fr and "Sacs" or "Bags"
	local info, asked = C.GetRecipeInfo, 0
	C.GetRecipeInfo = function(id)
		local r = info(id)
		if r and (id == 18405 or id == 18445) then r.categoryID = 55 end
		return r
	end
	C.GetCategoryInfo = function(id) asked = asked + 1 return { name = bagsTitle } end
	C.GetRecipeLink = nil
	open(197, "Tailoring", TAILORING)
	ok("one lookup per heading", asked, 1)
	C.GetCategoryInfo = function() error("data not loaded yet") end
	X.Scan()
	ok("a missing heading does not erase a saved one", X.recipe("197:18405").section, bagsTitle)
	window = nil
	C.GetRecipeLink = function(id) return "|Henchant:" .. id .. "|h[" .. X.recipe("197:" .. id).name .. "]|h" end
	chat.Open("Nova-Market")
	local prof = button(chat.Windows()[1], "profBook")
	click(prof, "RightButton")
	choose(bagsTitle .. " (2)")
	ok("both bag recipes without a whole book", sentChat[#sentChat].text, C.GetRecipeLink(18445) .. " " .. C.GetRecipeLink(18405))
	advance(1)
	TAILORING[18405].learned = false
	open(197, "Tailoring", TAILORING)
	ok("a recipe no longer learned is removed from the section", X.recipe("197:18405"), nil)
	local function whole(pid) return "|Htrade:" .. pid .. "|h[book]|h" end
	C.GetTradeSkillListLink = function() return whole(window.id) end
	open(197, "Tailoring", TAILORING)
	open(171, "Alchemy", ALCHEMY)
	local t = { name = "Nova-Market", key = "nova", lines = { { module = "professions", service = "tailoring" } } }
	prof = module.chatSends(t.name, t)[1]
	prof.run()
	ok("left-click chooses the ordered profession", sentChat[#sentChat].text:find(whole(197), 1, true) ~= nil, true)
	advance(1)
	local menu = prof.menu()
	ok("the order's book still comes first", menu[1].text, L["%s (whole book)"]:format(X.profTitle(197)))
	menu[2].pick()
	ok("can still send the other whole book", sentChat[#sentChat].text:find(whole(171), 1, true) ~= nil, true)
	advance(1)
	local choices = {}
	for _, row in ipairs(menu) do choices[row.text] = row end
	choices[X.profTitle(197) .. " - " .. bagsTitle .. " (1)"].pick()
	ok("profession section excludes an unlearned recipe", sentChat[#sentChat].text, C.GetRecipeLink(18445))
	advance(1)
	window = nil
	GetTradeSkillLine = function() return "Cooking" end
	GetNumTradeSkills = function() return 4 end
	GetTradeSkillInfo = function(i)
		return ({ "Meals", "Roast", "Soups", "Onion Soup" })[i], ({ "header", "easy", "subheader", "easy" })[i]
	end
	GetTradeSkillRecipeLink = function(i) return "|Hspell:" .. i .. "|h[food]|h" end
	X.Scan()
	ok("old list header", X.recipe("185:2").section, "Meals")
	ok("old list subheader", X.recipe("185:4").section, "Soups")
	local soup = GetTradeSkillRecipeLink(4)
	GetNumTradeSkills, GetTradeSkillInfo, GetTradeSkillRecipeLink = nil, nil, nil
	C.GetRecipeLink = nil
	for _, row in ipairs(module.chatSends(t.name, t)[1].menu()) do
		if row.text == X.profTitle(185) .. " - Soups (1)" then row.pick() end
	end
	ok("the old list's link is usable with the window shut", sentChat[#sentChat].text, soup)
	advance(1)

	-- A long list of sections fits on several pages. Navigate both ways through the real menu.
	BFFProfCharDB = { profs = { [171] = { name = "Alchemy", recipes = {} } } }
	for i = 1, 21 do
		BFFProfCharDB.profs[171].recipes[i] = { name = "Test " .. i, section = ("Section %02d"):format(i) }
	end
	X.forget()
	chat.Reset()
	chat.Open("Ona-Market")
	n = #sentChat
	click(button(chat.Windows()[1], "profBook"), "RightButton")
	choose("|cffffd100" .. L["Next page"] .. " >|r")
	choose("|cffffd100< " .. L["Previous page"] .. "|r")
	choose("|cffffd100" .. L["Next page"] .. " >|r")
	ok("paging sends nothing", #sentChat, n)
	choose("Section 21 (1)")
	ok("the last section reaches the right customer", sentChat[n + 1].target .. " " .. sentChat[n + 1].text, "Ona-Market [Test 21]")
end

print(("\nprofessions (%s): all %d checks passed"):format(locale, checks))
