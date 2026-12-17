-- Two independent clients, exchanging only chat and addon whispers. Run with lua5.1 tests/enchantbook.lua [frFR].
local locale, now = arg[1] or "enUS", 1000
local checks, timers = 0, {}
local function eq(got, expected, what)
	checks = checks + 1
	if got ~= expected then error(("%s: expected %s, got %s"):format(what, tostring(expected), tostring(got)), 2) end
end
local function has(text, part)
	eq(text:find(part, 1, true) ~= nil, true, ("'%s' in '%s'"):format(part, text))
end
local function advance(n)
	now = now + n
	for i = #timers, 1, -1 do
		if timers[i].at <= now then table.remove(timers, i).fn() end
	end
end

local function client(name)
	local env = setmetatable({ chat = {}, wire = {}, log = {}, invites = {}, prefixes = {}, frames = {}, bags = {},
		UISpecialFrames = {}, SlashCmdList = {}, BFFCharDB = { on = true } }, { __index = _G })
	env._G = env
	local function widget()
		local w = { shown = true, events = {}, scripts = {}, enabled = true }
		function w:SetScript(k, fn) self.scripts[k] = fn end
		function w:RegisterEvent(k) self.events[k] = true end
		function w:SetSize(x, y) self.w, self.h = x, y end
		function w:GetWidth() return self.w or 800 end
		function w:GetHeight() return self.h or 400 end
		function w:GetStringHeight() return 12 end
		function w:SetText(value)
			self.text = tostring(value)
			if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end
		end
		function w:GetText() return self.text or "" end
		function w:SetEnabled(on) self.enabled = on end
		function w:IsShown() return self.shown end
		function w:Show() self.shown = true end
		function w:Hide() self.shown = false end
		function w:SetShown(on) self.shown = on end
		function w:Click() assert(self.enabled and self.shown) self.scripts.OnClick(self, "LeftButton") end
		w.CreateTexture, w.CreateFontString = widget, widget
		return setmetatable(w, { __index = function(_, k) if k:match("^[A-Z]") then return function() end end end })
	end
	function env.CreateFrame(_, id)
		local f = widget()
		if id then env[id] = f end
		table.insert(env.frames, f)
		return f
	end
	env.UIParent, env.GameTooltip = widget(), widget()
	env.C_Timer = { After = function(d, fn) table.insert(timers, { at = now + d, fn = fn }) end, NewTicker = function() end }
	env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) table.insert(env.log, text) end }
	env.EventRegistry = { RegisterCallback = function(_, event, fn, owner)
		if event == "SetItemRef" then env.openLink = function(link) fn(owner, link, "", "LeftButton") end end
	end }
	env.C_ChatInfo = {
		RegisterAddonMessagePrefix = function(prefix) env.prefixes[prefix] = true end,
		SendAddonMessage = function(prefix, text, channel, target)
			assert(#text <= 255)
			if env.refused then return 3 end
			table.insert(env.wire, { prefix, text, channel, target })
			return 0
		end,
		SendChatMessage = function(text, channel, _, target) table.insert(env.chat, { text, channel, target }) end,
	}
	function env.InviteUnit(target) table.insert(env.invites, target) end
	function env.UnitName(u) if u == "player" then return name end end
	function env.UnitIsAFK() return env.afk end
	function env.UnitClass() return "Mage", "MAGE" end
	function env.UnitLevel() return 60 end
	function env.UnitFactionGroup() return "Alliance" end
	function env.UnitIsGroupLeader() return true end
	function env.IsInGroup() return false end
	function env.IsInRaid() return false end
	function env.GetNumGroupMembers() return 0 end
	function env.GetRealmName() return "Market" end
	function env.Ambiguate(n) return (n:gsub("%-Market$", "")) end
	function env.GetLocale() return locale end
	function env.GetTime() return now end
	function env.time() return 1796600000 + now end
	function env.date() return "2026-12-17" end
	function env.geterrorhandler() return function(e) error(e) end end
	function env.issecretvalue(v) return v == "secret" end
	function env.InCombatLockdown() return false end
	function env.GetItemCount(id) return env.bags[id] or 0 end
	function env.GetItemInfo(id) return ({ [14344] = "Large Brilliant Shard", [12811] = "Righteous Orb" })[id] end
	function env.fire(event, ...)
		for _, f in ipairs(env.frames) do
			if f.events[event] then f.scripts.OnEvent(f, event, ...) end
		end
	end
	function env.load(addon)
		local ns = {}
		for line in io.lines(addon .. "/" .. addon .. ".toc") do
			local path = line:match("^([%w_\\]+%.lua)%s*$")
			if path then
				local fn = assert(loadfile(addon .. "/" .. path:gsub("\\", "/")))
				setfenv(fn, env)(addon, ns)
			end
		end
		env.fire("ADDON_LOADED", addon)
		return ns
	end
	return env
end

local seller, buyer = client("Seller"), client("Buyer")
local bff = seller.load("BFF")
seller.load("BFF_Mage")
local E = seller.load("BFF_Enchanting")
local S = buyer.load("BFFShopper")
local B, d = S.Book, E.db()
for _, r in ipairs(E.CATALOG) do
	d.recipes[r.id] = { name = r.name, link = "|cffffd000|Henchant:" .. r.id .. "|h[" .. r.name .. "]|h|r" }
end
d.recipes[20034].reagents = { { id = 14344, count = 4, name = "Large Brilliant Shard" }, { id = 12811, count = 2, name = "Righteous Orb" } }
d.recipes[20023].reagents = { { id = 16203, count = 8, name = "Greater Eternal Essence" } }
d.recipes[13917].reagents = { { id = 11175, count = 1, name = "Greater Nether Essence" } }
seller.fire("PLAYER_LOGIN")
buyer.fire("PLAYER_LOGIN")
bff.db.open, bff.db.auto = true, 2
eq(buyer.BFF, nil, "standalone buyer")
eq(buyer.prefixes.BFFShop and seller.prefixes.BFFShop, true, "registered on both clients")
eq(#E.known(), 179, "test inventory")
local who, from = "Buyer-Market", "Seller-Market"
local function ask(msg, quiet, name)
	name = name or who
	advance(6)
	local n = #seller.chat
	seller.fire("CHAT_MSG_WHISPER", msg, name)
	eq(#seller.chat, n + (quiet and 0 or 1), msg .. " number of replies")
	if not quiet then
		local m = seller.chat[#seller.chat]
		eq(m[2], "WHISPER", "always private")
		eq(m[3], name, "exact target")
		eq(#m[1] <= 255, true, "fits")
		eq(m[1]:find("!%d+%f[%A]"), nil, "no numeric menu codes")
		return m[1]
	end
end
local function deliver(src, dst, sender, target)
	local m = assert(src.wire[#src.wire], "expected a message")
	eq(m[1], "BFFShop", "Shopper prefix")
	eq(m[3], "WHISPER", "private data")
	eq(m[4], target, "data target")
	dst.fire("CHAT_MSG_ADDON", m[1], m[2], m[3], sender)
	return m[2]
end
local function toBuyer() return deliver(seller, buyer, from, who) end
local function toSeller() return deliver(buyer, seller, who, from) end

-- Run both solo entry points with automatic replies disabled. Compare the output with the actual
-- whisper replies below, including the native link and the shopping quantities.
local preview = {}
local commands = { "!ench", "!boots", "!agi", "!boots agi 7", "!mats boots agi 7", "!popular" }
do
	bff.db.open = false
	local n = #seller.log
	seller.SlashCmdList.BFF("enchtest")
	eq(#seller.log - n, 7, "preview heading and six replies")
	has(seller.log[n + 1], bff.L["Local preview. Live !ench replies are paused."])
	for i, cmd in ipairs(commands) do
		local line = seller.log[n + 1 + i]
		has(line, cmd)
		preview[cmd] = assert(line:match("|r  (.+)$"))
		seller.SlashCmdList.BFF("test " .. cmd)
		eq(seller.log[#seller.log], line, "single preview " .. cmd)
	end
	has(preview["!boots agi 7"], "|Henchant:20023")
	has(preview["!boots agi 7"], "8 Greater Eternal Essence")
	has(preview["!mats boots agi 7"], "8 Greater Eternal Essence")
	n = #seller.log
	seller.SlashCmdList.BFF("enchtest all")
	local all = table.concat(seller.log, "\n", n + 1)
	eq(all:find("!%d+%f[%A]"), nil, "preview never suggests numbered menu selections")
	for _, cmd in ipairs({ "!ench", "!weapon", "!weapon p2", "!2h", "!chest", "!bracers",
		"!gloves", "!boots", "!cloak", "!shield", "!offhand", "!neck", "!popular" }) do
		has(all, cmd .. "|r  ")
	end
	seller.SlashCmdList.BFF("test !chest")
	has(seller.log[#seller.log], "!chest int for ranks")
	seller.SlashCmdList.BFF("test !chest int")
	has(seller.log[#seller.log], "+8 ")
	seller.SlashCmdList.BFF("test !chest int 8")
	has(seller.log[#seller.log], "1 Greater Nether Essence")
	seller.SlashCmdList.BFF("test !bottes")
	has(seller.log[#seller.log], "agilité")
	E.BuildViews(seller.UIParent, { views = {} })
	local button
	for _, f in ipairs(seller.frames) do
		if f.text == bff.L["Preview whisper replies"] then button = f break end
	end
	n = #seller.log
	assert(button, "preview button"):Click()
	eq(#seller.log - n, 7, "button previews the same six replies")
	has(seller.log[#seller.log], preview["!popular"])
	eq(#seller.chat + #seller.wire + #seller.invites + #bff.queue.tickets, 0, "previews stay local")
	eq(next(d.asked), nil, "preview leaves request statistics untouched")
	eq(bff.db.open, false, "preview leaves shop closed")
	eq(E.opt("browse"), nil, "preview leaves automatic replies off")
	bff.db.open = true
end

ask("!boots agi", true)
ask("!1 8", true)
eq(#bff.queue.tickets, 0, "disabled search is never an order")
eq(#seller.wire, 0, "disabled search sends no book")
d.opt.browse = true
for _, cmd in ipairs(commands) do
	eq(ask(cmd), preview[cmd], "preview matches the live reply for " .. cmd)
end
has(preview["!ench"], "!boots")
has(bff.modules.enchanting.offer("en"), "!ench")
do
	local link = "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r"
	d.bookLink = link
	local hint = "Book won't open? Whisper !ench"
	has(E.BookText("en"), hint)
	has(bff.Enchanting.offer("en"), hint)
	local vars = bff.Enchanting.tokens("en")
	eq(vars.book, link, "raw link unchanged")
	vars.offer = bff.Enchanting.offer("en")
	for _, key in ipairs({ "whatEnchant", "whatEnchantParty" }) do
		has(bff.Fill(bff.Msg(key, "en"), vars), hint)
		has(bff.Fill(bff.Msg(key, "fr"), bff.Enchanting.tokens("fr")), "Chuchotez !ench")
	end
	for _, template in ipairs({ "{offer} {book}", "{book} {book}", "Try !ench {book}", "{book} {offer}" }) do
		local _, count = bff.Fill(template, vars):gsub("!ench", "")
		eq(count, 1, "one hint for " .. template)
	end
	eq(bff.Fill("custom message", vars), "custom message", "irrelevant template untouched")
	local full = string.rep("a", 254 - #link)
	eq(bff.Fill(full .. " {book}", vars), full .. " " .. link, "never split a long template for a hint")
	local inserted
	seller.ChatFrame_OpenChat = function(text) inserted = text end
	E.LinkBook()
	has(inserted, link)
	has(inserted, "!ench")
	d.opt.browse = false
	E.LinkBook()
	eq(inserted, link, "no prompt when browsing is off")
	eq(bff.Fill("{book}", bff.Enchanting.tokens("en")), link, "disabled template stays raw")
	eq(E.BookText("en"):find("!ench"), nil, "disabled manual book")
	d.opt.browse, d.bookLink = true, nil
	E.LinkBook()
	has(inserted, "!ench")
	has(bff.Fill("{book}", bff.Enchanting.tokens("en")), "!ench")
	seller.ChatFrame_OpenChat = nil
end
do
	local chest = ask("!chest")
	has(chest, "intellect +2/3/4/6/8/10")
	has(chest, "!chest int for ranks, !chest int 10 for recipe + mats")
	local ranks = ask("!chest int")
	for _, value in ipairs({ 10, 8, 6, 4, 3, 2 }) do has(ranks, "+" .. value .. " ") end
	has(ranks, "!chest int 10")
	eq(ranks:find("stamina"), nil, "only the requested stat")
	eq(ranks:find(" p2"), nil, "all ranks fit with complete links or names")
	has(ask("!1 8"), "!ench")
	local exact = ask("!chest int 8", false, "Buyer-OtherRealm")
	has(exact, "|Henchant:13917")
	has(exact, "(+8) - 1 Greater Nether Essence")
	has(ask("!mats chest int 8"), "1 Greater Nether Essence")
	has(ask("!mats chest int"), "!mats chest int 10")
	has(ask("!chest 8"), "!chest int 8, !chest stam 8")
	has(ask("!boots agi 7"), "|Henchant:20023")
	advance(301)
	eq(ask("!chest int 8"), exact, "commands work across searches and after a wait")
	local key = E.recipeOf("chest:intellect:superior").key
	d.off[key] = true
	has(ask("!chest int 8"), "don't offer")
	eq(ask("!chest int"):find("+8 ", 1, true), nil, "hidden rank omitted")
	d.off[key] = nil
	eq(ask("!chest 8 int"), exact, "bonus first still works")
	eq(ask("!chest intellect +8"), exact, "full stat and plus sign")
	eq(ask("!8 int"), exact, "named stat still works")
	eq(ask("!" .. d.recipes[13917].link), exact, "Shift-clicking a linked recipe after !")
	has(ask("!plastron"), "intelligence")
	has(ask("!plastron intel"), "!plastron intel 10")
	has(ask("!plastron intel 8"), "|Henchant:13917")
	local link = d.recipes[13917].link
	d.recipes[13917].link = nil
	local fallback = ask("!chest 8 int")
	has(fallback, "Enchant Chest - Superior Intellect (+8)")
	has(fallback, "1 Greater Nether Essence")
	d.recipes[13917].link = link
	local only = {}
	for _, r in ipairs(E.known()) do
		if r.slot == "chest" and (r.amount or 0) <= 8 and (r.effect == "intellect" or r.effect == "stamina") then
			only[#only + 1] = r
		end
	end
	local inventory = E.Browse.Inventory
	E.Browse.Inventory = function() return only end
	local sample = ask("!chest")
	has(sample, "!chest int for ranks, !chest int 8 for recipe + mats")
	has(sample, link)
	has(sample, "1 Greater Nether Essence")
	E.Browse.Inventory = inventory
	local reagent = E.recipeOf(key).reagents[1]
	local original = reagent.name
	reagent.name = string.rep("a", 220)
	local long = ask("!chest 8 int")
	has(long, link)
	has(long, "!mats chest int 8")
	has(ask("!mats chest 8 int"), "1 " .. reagent.name)
	reagent.name = original
	local sameBonus = ask("!bracers 3 int")
	has(sameBonus, "!bracers lesser intellect (+3)")
	has(sameBonus, "!bracers minor intellect (+3)")
	has(ask("!bracers lesser intellect"), "|Henchant:13622")
	has(ask("!bracers minor intellect"), "|Henchant:1248458")
end
has(ask("!boots"), "agility +3/4/5/7")
has(ask("!agi"), "boots +3/4/5/7")
has(ask("!boots 7 agi"), "|Henchant:20023")
has(ask("!ench Enchant Boots - Agility"), "|Henchant:13935")
has(ask("!mats Enchant Weapon - Crusader"), "2 Righteous Orb")
has(ask("!2h crusader"), "|Henchant:20034")
has(ask("!crusader"), "|Henchant:20034")
has(ask("!mats crusader"), "4 Large Brilliant Shard, 2 Righteous Orb")
has(ask("!mats boots agi"), "Narrow down")
has(ask("!weapon"), "!weapon p2")
has(ask("!weapon p2"), "Revelation")
has(ask("!bottes"), "agilité")
has(ask("!compos croisé"), "Croisé")
has(ask("!ench 65 sp"), "1219580")
has(ask("!popular"), "No requests")
eq(next(d.asked), nil, "search does not modify popularity")
eq(#bff.queue.tickets + #seller.invites, 0, "no leads or invitations")

local crusader, agi = "weapon:crusader:", "boots:agility:greater"
d.asked[crusader], d.asked[agi] = 8, 2
seller.SlashCmdList.BFF("test !popular")
has(seller.log[#seller.log], "!weapon Crusader, !boots agi 7")
has(ask("!popular"), "!weapon Crusader, !boots agi 7")
has(ask("!boots agi 7"), "|Henchant:20023")
d.off[crusader] = true
seller.SlashCmdList.BFF("test !crusader")
has(seller.log[#seller.log], "don't offer")
has(ask("!crusader"), "don't offer")
eq(ask("!mats"):find("crusader"), nil, "examples omit unavailable recipes")
eq(ask("!popular"):find("Crusader"), nil, "switched off doesn't appear in popular")
d.off[crusader] = nil
bff.db.replyLang = "fr"
seller.SlashCmdList.BFF("test !ench")
has(seller.log[#seller.log], "!bottes")
has(ask("!ench"), "!bottes")
bff.db.replyLang = nil
bff.db.open = false
ask("!ench", true)
bff.db.open, bff.db.auto = true, 1
ask("!agi", true)
bff.db.auto, seller.afk = 2, true
ask("!mats crusader", true)
seller.afk, bff.db.ignore.buyer = false, true
ask("!ench", true)
bff.db.ignore.buyer, bff.db.sell.enchant = nil, false
ask("!ench", true)
bff.db.sell.enchant, bff.db.listen.whisper = true, false
ask("!ench", true)
bff.db.listen.whisper = true
ask("!ench", true, from)
d.opt.castNow = true
has(ask("!ench"), "No enchants")
seller.bags[14344], seller.bags[12811] = 4, 2
has(ask("!ench"), "(1)")
d.opt.castNow = nil
local n = #seller.chat
seller.fire("CHAT_MSG_PARTY", "!boots agi", who)
seller.fire("CHAT_MSG_SAY", "!boots agi", who)
eq(#seller.chat, n, "no group or public replies")
eq(#bff.queue.tickets, 0, "no public or disabled browse tickets")
local dataCount = #seller.wire
for _ = 1, 15 do seller.SlashCmdList.BFF("test !ench") end
eq(#seller.wire, dataCount, "enabled preview doesn't send a Shopper book")
eq(#seller.chat, n, "enabled preview stays local")
has(seller.log[#seller.log - 1], bff.L["Local preview. Live !ench replies are enabled."])
has(ask("!ench"), "!boots")
n = #seller.chat
seller.fire("CHAT_MSG_WHISPER", "!ench", who)
seller.fire("CHAT_MSG_WHISPER", "!boots agi", who)
eq(#seller.chat, n, "flood controlled")
eq(#bff.queue.tickets, 0, "throttled requests never become orders")
eq(#seller.wire, 4, "only menu searches send books")
local envelope = toBuyer()
eq(#envelope:match("^E1;%d+;([^;]+);"), 30, "179 enchants in 30 characters")
eq(#B.recent, 1, "one book")
eq(#S.Lists(), 0, "a book is not a shopping list")
eq(buyer.BFFShopperBookFrame, nil, "no surprise window")
local link = buyer.log[#buyer.log]:match("|H([^|]+)|h")
has(link, "addon:BFFShopper:book:")
buyer.openLink("item:999")
eq(buyer.BFFShopperBookFrame, nil, "does not handle other links")
buyer.openLink(link)
local win, book = buyer.BFFShopperBookFrame, B.recent[1]
eq(win.shown, true, "click opens book")
eq(#book.all, #E.known(), "all 179 spells present")
for _, r in ipairs(E.known()) do eq(book.byID[r.id].fallback, r.name, "recipe mapping " .. r.id) end
eq(win.order.enabled, false, "select before ordering")
eq(#buyer.chat + #buyer.wire, 0, "no chat and no requests on open")
win.more:Click()
has(win.page.text, "2 /")
win.back:Click()
win.slots[7]:Click()
eq(win.rows[1].recipe.slot, 6, "boots only")
win.search:SetText("7 agi")
eq(win.rows[1].recipe.id, 20023, "boots +7")
eq(win.rows[2].shown, false, "only one match")
win.slots[1]:Click()
win.search:SetText("65 sp")
eq(win.rows[1].recipe.id, 1219580, "alternate effect")
win.search:SetText("croisé")
eq(win.rows[1].shown, true, "accent folded")
win.search:SetText("weapon crusader")
eq(#buyer.wire, 0, "search is local")
eq(win.rows[1].recipe.id, 20034, "Crusader is first")
win.rows[1]:Click()
eq(#buyer.wire, 1, "detail lookup on click")
eq(win.order.enabled, false, "no order during lookup")
local q = buyer.wire[1][2]
has(q, "D1;")
local before = #seller.wire
for _, m in ipairs({ { q, "GUILD", who }, { q, "WHISPER", "Buyer-Other" }, { q, "WHISPER", "secret" },
	{ q, "secret", who }, { "D1;1;20034", "WHISPER", who }, { q .. "9", "WHISPER", who }, { "D1;invalid", "WHISPER", who } }) do
	seller.fire("CHAT_MSG_ADDON", "BFFShop", unpack(m))
end
eq(#seller.wire, before, "only the right buyer, session and spell can request details")
d.fee[crusader], d.opt.twoOffers, d.price[crusader] = 5000, true, 45000
d.matPrice[14344], d.matPrice[12811] = 4000, 10000
toSeller()
local answer = seller.wire[#seller.wire][2]
has(answer, "mats_fee:5000,fixed:45000;14344:4,12811:2")
buyer.fire("CHAT_MSG_ADDON", "BFFShop", answer, "WHISPER", "Seller-Other")
buyer.fire("CHAT_MSG_ADDON", "BFFShop", answer, "PARTY", from)
buyer.fire("CHAT_MSG_ADDON", "BFFShop", answer:gsub("12811:2", "12811:0"), "WHISPER", from)
eq(win.order.enabled, false, "discard forged, public and malformed details")
toBuyer()
eq(win.order.enabled, true, "order enabled")
has(win.quotes[1].text.text, locale == "frFR" and "50pa" or "50s")
has(win.quotes[2].text.text, locale == "frFR" and "4po 50pa" or "4g 50s")
eq(win.items[1].count.text, "0 / 4", "buyer bags")
buyer.bags[14344] = 3
buyer.fire("BAG_UPDATE_DELAYED")
advance(0.25)
eq(win.items[1].count.text, "3 / 4", "live bags")
eq(#S.Lists() + #buyer.chat, 0, "inspecting prices has no side effects")
win.list:Click()
eq(#S.Lists(), 1, "explicit shopping list")
eq(S.Lists()[1].spells[1], 20034, "list spell")
eq(S.Lists()[1].items[2].count, 2, "list amount")
buyer.SlashCmdList.BFFSHOPPER("book")
win.search:SetText("crusader")
win.rows[1]:Click()
eq(#buyer.wire, 1, "cached for a minute")
win.quotes[2]:Click()
eq(#buyer.chat, 0, "price choice does not place order")
win.order:Click()
eq(#buyer.chat, 1, "one visible order")
eq(buyer.chat[1][2], "WHISPER", "order whispered")
eq(buyer.chat[1][3], from, "order to correct seller")
eq(win.order.enabled, false, "double clicks suppressed")
has(buyer.chat[1][1], "Enchant Weapon - Crusader")
seller.fire("CHAT_MSG_WHISPER", buyer.chat[1][1], who)
local ticket = assert(bff.queue:find("buyer"), "the order reached the desk")
eq(#ticket.lines, 1, "one order line")
eq(ticket.lines[1].item, crusader, "exact enchant")
eq(ticket.lines[1].mats, "seller", "seller's mats")
advance(2)
local invitations = #seller.invites
ask("!mats boots agi")
ask("!ench agi")
eq(#ticket.lines, 1, "browsing during an order leaves it intact")
eq(d.asked[crusader], 9, "one actual request counted")
eq(#seller.invites, invitations, "no further invite")

-- Expiry, rejected sends, stale queries, manual sending and disabled recipes.
advance(61)
eq(win.order.enabled, false, "refresh after one minute")
eq(B.Order(book, book.byID[20034], 1), false, "stale price rejected in model")
win.retry:Click()
toSeller()
toBuyer()
eq(win.order.enabled, true, "refreshed")
advance(1)
d.off[crusader] = true
win.retry:Click()
toSeller()
has(toBuyer(), "X1;")
eq(win.order.enabled, false, "no longer offered")
eq(win.list.enabled, false, "removed materials are not offered")
advance(1)
d.off[crusader], d.opt.browse = nil, false
win.retry:Click()
toSeller()
has(toBuyer(), "X1;")
advance(1)
local chatCount = #seller.chat
local options = E.ChatSends(who)[1].menu()
options[#options].pick()
eq(#seller.chat, chatCount, "manual Shopper-only send stays private")
toBuyer()
buyer.SlashCmdList.BFFSHOPPER("book")
win.search:SetText("crusader")
win.rows[1]:Click()
toSeller()
has(toBuyer(), "R1;")
eq(win.order.enabled, true, "manual copy works while automatic browsing is off")
local newer = B.recent[1]
eq(B.Valid(book), false, "a new copy invalidates the old one")
advance(1)
buyer.refused = true
win.retry:Click()
eq(win.order.enabled, false, "game refused the addon message")
eq(win.retry.enabled, true, "can retry immediately")
buyer.refused = nil
advance(1)
win.retry:Click()
advance(6)
eq(win.order.enabled, false, "no response")
eq(win.retry.enabled, true, "can retry on timeout")
win.retry:Click()
toSeller()
toBuyer()
eq(win.order.enabled, true, "working after retry")
local function requote()
	advance(1)
	win.retry:Click()
	toSeller()
	return toBuyer()
end
local original = bff.db.prices.enchant
d.fee[crusader], d.price[crusader] = nil, nil
bff.db.prices.enchant = { mode = "own_mats", amount = 10000 }
has(requote(), "mats_tip:0,fixed:46000;")
eq(bff.Desk.PriceOf(E.line(crusader, "customer")).mode, "mats_tip", "first offer on seller's pricing")
bff.Customers.SetTag("buyer", "Buyer", "regular", true)
bff.Tags.SetDeal("regular", "percent", 10)
has(requote(), "mats_tip:0,fixed:41400;")
bff.Customers.SetTag("buyer", "Buyer", "free", true)
has(requote(), ";free:0;")
eq(win.quotes[2].shown, false, "customer tagged free gets one quote")
bff.Customers.SetTag("buyer", "Buyer", "free", false)
bff.Tags.SetDeal("regular", nil)
d.matPrice[14344] = nil
has(requote(), ";own_mats:10000;")
has(win.quotes[1].text.text, locale == "frFR" and "Prix des compos" or "Material cost")
bff.db.prices.enchant, d.opt.twoOffers = original, false
has(requote(), ";mats_tip:0;")
advance(901)
eq(win.order.enabled, false, "expired")
eq(B.Valid(newer), false, "expired in model")
toSeller()
has(toBuyer(), "X1;")
seller.refused = true
eq(E.ShareBook(who), false, "seller sees transport rejection")
seller.refused = nil
local old = #buyer.wire + #buyer.chat
buyer.SlashCmdList.BFFSHOPPER("booktest")
eq(win.order.enabled, false, "test book has no order target")
win.search:SetText("4% speed")
eq(win.rows[1].recipe.id, 13890, "search by scanned percentage")
win.search:SetText("agi")
win.rows[1]:Click()
eq(win.items[1].shown, true, "test book includes materials")
eq(old, #buyer.wire + #buyer.chat, "sample works fully offline")
local count = #buyer.log
for _, text in ipairs({ "E1;1;", "E2;1;" .. string.rep("A", 30) .. ";", "E1;1;" .. string.rep("A", 29) .. "_;",
	"E1;1;" .. string.rep("A", 30) .. ";", "E1;1;" .. string.rep("A", 30) .. ";20034",
	"E1;1;" .. string.rep("A", 30) .. ";904,904", envelope .. "1,", envelope .. "|cffffffff", string.rep("E", 256) }) do
	buyer.fire("CHAT_MSG_ADDON", "BFFShop", text, "WHISPER", from)
end
buyer.fire("CHAT_MSG_ADDON", "BFFShop", envelope, "GUILD", from)
buyer.fire("CHAT_MSG_ADDON", "BFFShop", envelope, "WHISPER", "secret")
buyer.fire("CHAT_MSG_ADDON", "BFFShop", envelope, "WHISPER", "Eve|h")
eq(#buyer.log, count, "invalid and unrelated packets are silent")

local known = E.known()
-- A command printed for a recipe must select it without relying on a previous slot
-- search. This includes duplicate bonuses, special weapon names and the 2H slot.
do
	local lang = locale == "frFR" and "fr" or "en"
	local before = #seller.wire + #seller.chat + #bff.queue.tickets + #seller.invites
	for _, r in ipairs(known) do
		local cmd = E.Browse.Command(r, lang)
		eq(cmd:find("^!%d+%f[%A]"), nil, "named command for " .. r.id)
		local n = #seller.log
		seller.SlashCmdList.BFF("test " .. cmd)
		eq(#seller.log - n, 2, "one local reply to " .. cmd)
		local line = seller.log[#seller.log]:match("|r  (.*)$")
		eq(line:match("^|c%x+|Henchant:(%d+)|"), tostring(r.id), "exact recipe for " .. cmd)
		eq(line:find("!%d+%f[%A]"), nil, "no numeric command in " .. cmd)
	end
	eq(#seller.wire + #seller.chat + #bff.queue.tickets + #seller.invites, before, "all previews stayed local")
end
-- All positions individually. A full bitset alone would not reveal a different order at the two ends.
for _, r in ipairs(known) do
	advance(2)
	local sent = E.ShareBook(who, { r })
	eq(sent, true, "share " .. r.id)
	toBuyer()
	local b = B.recent[1]
	eq(b.ids[r.id], true, "same bit maps to " .. r.id)
	eq(next(b.ids, r.id), nil, "one spell only")
end
eq(#B.recent, 1, "same seller, one current copy")
local speed = E.recipeOf("boots:speed:minor")
speed.amount, speed.percent = 4, true
advance(2)
E.ShareBook(who, { speed })
has(toBuyer(), ";13890:4p")
eq(B.Search(B.recent[1], "4% speed")[1].id, speed.id, "live numbers take priority")
speed.amount, speed.percent = nil, nil
advance(2)
E.ShareBook(who, { { id = 999998, key = "test" } })
toBuyer()
eq(B.Search(B.recent[1])[1].id, 999998, "IDs outside the base dictionary")
d.off[agi] = true
advance(2)
E.ShareBook(who)
toBuyer()
local current = B.recent[1]
eq(current.ids[20023], nil, "off is not in the snapshot")
eq(#B.Search(current, "", nil), 178, "no unlearned or disabled recipes")
d.off[agi] = nil
advance(2)
E.ShareBook(who)
toBuyer()
current = B.recent[1]
B.Search(current)
-- Round-trip every order both through a real spell link and the name fallback. The receiver uses its
-- normal parser, including the unrelated Mage module and whichever material option the buyer chose.
for _, linked in ipairs({ false, true }) do
	buyer.GetSpellLink = linked and function(id) return "|Hspell:" .. id .. "|h[" .. d.recipes[id].name .. "]|h" end or nil
	for i, r in ipairs(known) do
		local row = current.byID[r.id]
		row.detail, row.sent = { at = now, quotes = { {}, {} } }, nil
		local choice = i % 2 + 1
		eq(B.Order(current, row, choice), true, "order " .. r.id)
		local msg = buyer.chat[#buyer.chat][1]
		local req = bff.Radar.Read(msg, true)
		eq(req and #req.lines, 1, "one enchant ordered with " .. msg)
		eq(req.lines[1].item, r.key, msg)
		eq(req.lines[1].mats, choice == 2 and "seller" or "customer", msg .. " materials")
	end
end
-- On the same character, booktest reads the whole scan locally, even with no customers,
-- a closed shop, and a recipe switched off. Reopening it reflects subsequent changes.
do
	local mine = seller.load("BFFShopper")
	local show, own = mine.Book.Show
	mine.Book.Show = function(b) own = b return show(b) end
	local function outgoing()
		return #seller.wire + #seller.chat + #bff.queue.tickets + #seller.invites
	end
	local before = outgoing()
	bff.db.open, d.opt.browse, d.off[agi] = false, false, true
	d.fee[crusader], d.opt.twoOffers, d.price[crusader], d.matPrice[14344] = 5000, true, 45000, 4000
	speed.amount, speed.percent = 4, true
	seller.SlashCmdList.BFFSHOPPER("booktest")
	local window = seller.BFFShopperBookFrame
	has(window.title.text, mine.L["My book (preview)"])
	eq(#own.all, #known, "entire scanned inventory")
	eq(own.demo, true, "local demo")
	eq(own.token, nil, "no live session")
	eq(own.byID[20023].hidden, true, "off enchant still visible locally")
	eq(own.byID[20034].detail.quotes[1].amount, 5000, "configured fee")
	eq(own.byID[20034].detail.quotes[2].amount, 45000, "configured seller price")
	eq(mine.Book.Search(own, "4% speed")[1].id, speed.id, "real scan value")
	for _, r in ipairs(known) do
		local row = own.byID[r.id]
		eq(#row.detail.items, #r.reagents, "material lines for " .. r.id)
		eq(mine.Book.Order(own, row, 1), false, "local order blocked")
		mine.Book.Request(own, row, true)
		eq(row.pending, nil, "local price requests blocked")
	end
	window.search:SetText("chest 8 int")
	eq(window.rows[1].recipe.id, 13917, "own book search")
	window.rows[1]:Click()
	eq(window.items[1].name.text, "Greater Nether Essence", "scan supplies uncached reagent name")
	eq(window.items[1].item.count, 1, "own scan quantity")
	eq(window.order.enabled, false, "local order disabled")
	eq(window.retry.enabled, false, "local refresh disabled")
	window.search:SetText("boots 7 agi")
	window.rows[1]:Click()
	eq(window.status.text, mine.L["Preview only. Hidden from customers."], "visible warning")
	d.off[agi] = nil
	E.BuildViews(seller.UIParent, { views = {} })
	local clicked = {}
	for _, f in ipairs(seller.frames) do
		if f.text == bff.L["My book"] or f.text == bff.L["Preview all slots"] then
			f:Click()
			clicked[f.text] = true
		end
	end
	eq(clicked[bff.L["My book"]] and clicked[bff.L["Preview all slots"]], true, "both preview buttons")
	eq(own.byID[20023].hidden, false, "reopened book reflects changes")
	eq(#mine.Book.recent + #mine.Lists(), 0, "preview never replaces a real book or list")
	eq(outgoing(), before, "no activity on the enchanter")
end
print(("enchantbook (%s), %d checks passed"):format(locale, checks))
