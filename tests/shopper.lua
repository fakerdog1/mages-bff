-- Shopper's BFF (the buyers' addon) against a stand-in for the WoW API, Auctionator and TSM.
-- Run:  lua5.1 tests/shopper.lua [frFR]
local locale = arg and arg[1] or "enUS"
local frames, printed, inserted, made, searched = {}, {}, {}, {}, {}
local clock, combat, bags = 1000, false, {}

local function widget()
	local w = { scripts = {}, events = {}, shown = nil }
	return setmetatable(w, { __index = function(_, k)
		if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
		if k == "RegisterEvent" then return function(self, e) self.events[e] = true end end
		if k == "CreateFontString" or k == "CreateTexture" then return function() return widget() end end
		if k == "IsShown" or k == "IsVisible" then return function(self) return self.shown == true end end
		if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
		if k == "Show" then return function(self) self.shown = true end end
		if k == "Hide" then return function(self) self.shown = false end end
		if k == "SetText" then return function(self, t) self.text = t end end
		if k == "GetText" then return function(self) return self.text end end
		if k == "SetSize" then return function(self, w2, h) self.w, self.h = w2, h end end
		if k == "SetHeight" then return function(self, h) self.h = h end end
		if k == "GetWidth" then return function(self) return self.w or 80 end end
		if k == "GetHeight" then return function(self) return self.h or 20 end end
		if k == "GetStringHeight" then return function() return 12 end end
		if k == "SetEnabled" then return function(self, on) self.enabled = on end end
		if k == "SetTextColor" then return function(self, r, g, b) self.color = { r, g, b } end end
		if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
		if k:match("^[A-Z]") then return function() end end
		return nil
	end })
end
function CreateFrame(kind, name) local f = widget() frames[#frames + 1] = f if name then _G[name] = f end return f end
UIParent, GameTooltip, UISpecialFrames, SlashCmdList = widget(), widget(), {}, {}
GameTooltip.SetHyperlink = function() end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed + 1] = m end }
function GetLocale() return locale end
function UnitName() return "Me" end
function Ambiguate(name) return (name:match("^[^%-]+")) end
function time() return clock end
function InCombatLockdown() return combat end
function IsModifiedClick() return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function wait() local list = timers timers = {} for _, fn in ipairs(list) do fn() end end
C_ChatInfo = { RegisterAddonMessagePrefix = function(p) _G.registered = p end }
local NAMES = locale == "frFR"
	and { [14344] = "Grand éclat brillant", [12811] = "Orbe vertueux", [16204] = "Poussière d'illusion" }
	or { [14344] = "Large Brilliant Shard", [12811] = "Righteous Orb", [16204] = "Illusion Dust" }
local loaded = { [14344] = true, [12811] = true, [16204] = true }
local function linkOf(id, name) return "|cff1eff00|Hitem:" .. id .. "::::::::60:::::|h[" .. name .. "]|h|r" end
function GetItemInfo(id) if loaded[id] then return NAMES[id], linkOf(id, NAMES[id]) end end
function GetItemIcon() return "Interface\\Icons\\INV_Enchant_ShardBrilliantLarge" end
function GetItemCount(id) return bags[id] or 0 end
function GetSpellInfo(id) return id == 20034 and "Enchant Weapon - Crusader" or nil end
function ChatEdit_InsertLink(link) inserted[#inserted + 1] = link return true end
Auctionator = { API = { v1 = {
	ConvertToSearchString = function(_, term)
		return table.concat({ term.isExact and ('"' .. term.searchString .. '"') or term.searchString, "", "", "", "", "", "", "", "", "", "",
			"#", "", tostring(term.quantity or "") }, ";")
	end,
	CreateShoppingList = function(_, name, strings) made[#made + 1] = { name = name, strings = strings } end,
	MultiSearchAdvanced = function(_, terms) searched[#searched + 1] = terms end,
} } }
TSM_API = {}
AuctionFrame = widget()

local ns = {}
for line in io.lines("BFFShopper/BFFShopper.toc") do
	line = line:gsub("\r", "")
	if line:match("%.lua$") then assert(loadfile("BFFShopper/" .. line))("BFFShopper", ns) end
end
local S = ns
local function fire(event, ...)
	for _, f in ipairs(frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end
local function check(what, got, want)
	if got ~= want then error(("%s: got %s, want %s"):format(what, tostring(got), tostring(want)), 2) end
end
local function step(title) print("== " .. title) end
local function win() return BFFShopperFrame end
local function rowsText()
	local out = {}
	for _, r in ipairs(win().rows) do
		if r.shown then out[#out + 1] = (r.name.text or "") .. " " .. (r.count.text or "") .. (r.tick.shown and " ok" or "") end
	end
	return table.concat(out, " | ")
end

fire("ADDON_LOADED", "BFFShopper")
fire("PLAYER_LOGIN")
check("listens for BFF's messages", _G.registered, "BFFShop")

step("Every English line has its French")
do
	local src = ""
	for _, f in ipairs({ "Window", "Main", "Bridges", "Lists", "Book", "Cart", "BookWindow" }) do src = src .. io.open("BFFShopper/" .. f .. ".lua"):read("*a") end
	local missing = {}
	for key in src:gmatch('L%["(.-)"%]') do
		key = key:gsub('\\"', '"')
		if not S.FR[key] then missing[#missing + 1] = key end
	end
	check("missing French: " .. table.concat(missing, " / "), #missing, 0)
end

step("The hidden message from BFF")
check("refused: not a list", S.ParsePayload("hello"), nil)
check("refused: a newer format", S.ParsePayload("L2;1;2:3"), nil)
check("refused: nothing to buy", S.ParsePayload("L1;;14344:0"), nil)
local items, spells = S.ParsePayload("L1;20034;14344:4,12811:2")
check("read", #items .. " " .. items[1].id .. "x" .. items[1].count .. " " .. items[2].id .. "x" .. items[2].count .. " " .. spells[1], "2 14344x4 12811x2 20034")
fire("CHAT_MSG_ADDON", "BFFShop", "L1;20034;14344:4,12811:2", "WHISPER", "Testmagus-Market")
check("one list", #S.Lists(), 1)
check("the window opens", win().shown, true)
check("says who and what for", win().sub.text, (locale == "frFR" and "De Testmagus, pour " or "From Testmagus, for ") .. "Enchant Weapon - Crusader")
check("rows in this game's language, with the amounts", rowsText(),
	linkOf(14344, NAMES[14344]) .. " 0 / 4 | " .. linkOf(12811, NAMES[12811]) .. " 0 / 2")
check("a line in chat", printed[#printed]:find("Testmagus", 1, true) ~= nil, true)
check("Auctionator button", win().auc.shown, true)
check("TSM button", win().tsm.shown, true)

step("The same list as a chat line (BFF sends both): one list, no second window")
local n = #printed
fire("CHAT_MSG_WHISPER", "mats to bring: 4x" .. linkOf(14344, "Large Brilliant Shard") .. " 2x" .. linkOf(12811, "Righteous Orb"), "Testmagus-Market")
wait()
check("still one list", #S.Lists(), 1)
check("nothing printed again", #printed, n)
check("still says what for", S.Title(S.Lists()[1]), "Enchant Weapon - Crusader")

step("Bags: counted, ticked, and a tick stays after the trade")
bags[14344] = 3
fire("BAG_UPDATE_DELAYED") wait()
check("3 of 4", win().rows[1].count.text, "3 / 4")
bags[14344] = 4
fire("BAG_UPDATE_DELAYED") wait()
check("ticked", win().rows[1].tick.shown, true)
bags[14344] = 0 -- handed over to the enchanter
fire("BAG_UPDATE_DELAYED") wait()
check("stays ticked", win().rows[1].tick.shown, true)
check("one left to buy", S.Left(S.Lists()[1]), 1)

step("Auctionator: only what is still to buy, exact names, amounts")
win().auc.scripts.OnClick(win().auc)
check("made", #made, 1)
check("named after the seller", made[1].name, "BFF: Testmagus")
check("one item: the ticked one is left out", #made[1].strings, 1)
check("exact name and amount", made[1].strings[1], '"' .. NAMES[12811] .. '";;;;;;;;;;;#;;2')
check("told in the window", (win().msg.text or ""):find("BFF: Testmagus", 1, true) ~= nil, true)
bags[12811] = 1
local open = AuctionFrame.shown
AuctionFrame.shown = false
local before = #searched
S.ToAuctionator(S.Lists()[1])
check("away from the auction house: a list, no search", #searched, before)
AuctionFrame.shown = true
S.ToAuctionator(S.Lists()[1])
check("at the auction house: searched too, so its tab opens", #searched, before + 1)
check("for the item still to buy", searched[#searched][1].searchString .. " " .. searched[#searched][1].quantity, NAMES[12811] .. " 1")
AuctionFrame.shown = open
check("amount is what is still missing", ({ S.ToAuctionator(S.Lists()[1]) })[1] and made[#made].strings[1], '"' .. NAMES[12811] .. '";;;;;;;;;;;#;;1')
bags[12811] = 2
check("all bought: nothing made", select(2, S.ToAuctionator(S.Lists()[1])), "none")

step("TSM: the search ready to copy")
bags[12811] = 0
S.Lists()[1].got[12811] = nil
check("search", S.TSMText(S.Lists()[1]), NAMES[12811] .. "/exact/x2")
win().tsm.scripts.OnClick(win().tsm)
check("copy box shows it", win().copy.shown and win().copy.text, NAMES[12811] .. "/exact/x2")

step("At the auction house: a click searches the item")
win().rows[2].scripts.OnClick(win().rows[2])
check("nothing away from the auction house", #inserted, 0)
AuctionFrame.shown = true
win().rows[2].scripts.OnClick(win().rows[2])
check("handed to the auction house like a shift-click", inserted[1], linkOf(12811, NAMES[12811]))
win().shown = false
fire("AUCTION_HOUSE_SHOW")
check("opening the auction house shows the unfinished list", win().shown, true)
AuctionFrame.shown = false

step("Lists from any seller's whisper")
check("no amount: not a list", S.ReadChat("wts " .. linkOf(16204, "Illusion Dust") .. " 5g"), nil)
local r = S.ReadChat(linkOf(14344, "Large Brilliant Shard") .. "x2 " .. linkOf(16204, "Illusion Dust"))
check("[A]x2 [B]: B is one, not two", r[1].count .. " " .. r[2].count, "2 1")
r = S.ReadChat("need 6 " .. linkOf(16204, "Illusion Dust") .. " and 2 x " .. linkOf(12811, "Righteous Orb"))
check("6 [A] and 2 x [B]", r[1].count .. " " .. r[2].count, "6 2")
r = S.ReadChat("2" .. "\195\151" .. linkOf(12811, "Righteous Orb") .. " 2x" .. linkOf(12811, "Righteous Orb"))
check("the same item twice is added up", #r .. " " .. r[1].count, "1 4")
fire("CHAT_MSG_PARTY", "for " .. "|cff71d5ff|Henchant:20034|h[Enchant Weapon - Crusader]|h|r" .. " i still need: 6x" .. linkOf(16204, "Illusion Dust"), "Anna-Market")
check("waits a moment for the rest of the line", #S.Lists(), 1)
fire("CHAT_MSG_PARTY", "2x" .. linkOf(12811, "Righteous Orb"), "Anna-Market")
wait()
check("a second seller, a second list", #S.Lists(), 2)
check("the two pieces of a long line make one list", #S.Lists()[1].items, 2)
check("newest on view", S.Lists()[1].from, "Anna")
check("arrows to switch", win().next.shown, true)
fire("CHAT_MSG_WHISPER", "6x" .. linkOf(16204, "Illusion Dust"), "Me-Market")
wait()
check("my own lines are not lists", #S.Lists(), 2)
SlashCmdList.BFFSHOPPER("chat")
fire("CHAT_MSG_WHISPER", "3x" .. linkOf(16204, "Illusion Dust"), "Bob")
wait()
check("reading chat switched off", #S.Lists(), 2)
SlashCmdList.BFFSHOPPER("chat")
-- a seller on BFF: the chat line, then the hidden list, which wins; their later chat lines are left alone
fire("CHAT_MSG_WHISPER", "mats: 4x" .. linkOf(14344, "Large Brilliant Shard"), "Dex")
fire("CHAT_MSG_ADDON", "BFFShop", "L1;20034;14344:4,12811:2", "WHISPER", "Dex")
wait()
check("one list from them, BFF's", #S.Lists()[1].items .. " " .. tostring(S.Title(S.Lists()[1])), "2 Enchant Weapon - Crusader")
fire("CHAT_MSG_WHISPER", "9x" .. linkOf(16204, "Illusion Dust"), "Dex")
wait()
check("their chat lines no longer read", #S.Lists()[1].items, 2)

step("In a fight the window waits")
win().shown = false
combat = true
fire("CHAT_MSG_ADDON", "BFFShop", "L1;;16204:4", "WHISPER", "Cleo")
check("not shown in combat", win().shown, false)
combat = false
fire("PLAYER_REGEN_ENABLED")
check("shown after", win().shown, true)

step("Item names still loading: Auctionator waits for them")
loaded[16204] = nil
local ok, why = S.ToAuctionator(S.Lists()[1])
check("waits", tostring(ok) .. " " .. tostring(why), "false names")
loaded[16204] = true

step("At most five lists, a day kept, remove")
for i = 1, 6 do fire("CHAT_MSG_ADDON", "BFFShop", "L1;;16204:" .. i, "WHISPER", "Seller" .. i) end
check("five kept", #S.Lists(), 5)
win().remove.scripts.OnClick(win().remove)
check("removed", #S.Lists(), 4)
clock = clock + 25 * 3600
S.Expire()
check("old lists go", #S.Lists(), 0)
SlashCmdList.BFFSHOPPER("test")
check("a sample list for trying it", #S.Lists() == 1 and #S.Lists()[1].items, 2)
SlashCmdList.BFFSHOPPER("clear")
check("cleared", #S.Lists(), 0)
check("empty window says so", (win().sub.text or ""):len() > 20, true)

print("shopper ok (" .. locale .. ")")
