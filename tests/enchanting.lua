-- Offline tests for BFF_Enchanting. Run from the project folder:  lua5.1 tests/enchanting.lua
-- Part 1: the pure matching (Data.lua, Words.lua).  Part 2: Module.lua against a few stand-ins for the game.
local function load(path, name, ns)
	local chunk = assert(loadfile(path))
	chunk(name, ns)
end
local core, mage, E = {}, {}, {}
for _, f in ipairs({ "NS", "Text", "Parser" }) do load("BFF/Core/" .. f .. ".lua", "BFF", core) end
load("BFF/Locales/Words.lua", "BFF", core)
load("BFF/Core/Pricing.lua", "BFF", core)
-- the mage matcher is loaded too: both read every line in the game
for _, f in ipairs({ "Data", "Words", "Availability" }) do load("BFF_Mage/" .. f .. ".lua", "BFF_Mage", mage) end
for _, f in ipairs({ "Data", "Words" }) do load("BFF_Enchanting/" .. f .. ".lua", "BFF_Enchanting", E) end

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

local P, T = core.Parser, core.Text

-- ---- the book of the test enchanter: real vanilla recipe names
local BOOK = {
	"Enchant Bracer - Inferior Stamina", "Enchant Bracer - Minor Stamina", "Enchant Bracer - Lesser Stamina",
	"Enchant Bracer - Stamina", "Enchant Bracer - Greater Stamina", "Enchant Bracer - Lesser Strength",
	"Enchant Bracer - Strength", "Enchant Bracer - Greater Strength", "Enchant Bracer - Greater Intellect",
	"Enchant Bracer - Superior Spirit", "Enchant Bracer - Deflection", "Enchant Bracer - Healing Power",
	"Enchant Chest - Minor Stats", "Enchant Chest - Lesser Stats", "Enchant Chest - Stats", "Enchant Chest - Greater Stats",
	"Enchant Chest - Major Stamina", "Enchant Chest - Major Intellect", "Enchant Chest - Superior Stamina",
	"Enchant Cloak - Greater Resistance", "Enchant Cloak - Superior Defense", "Enchant Cloak - Lesser Agility",
	"Enchant Cloak - Fire Resistance", "Enchant Cloak - Greater Fire Resistance",
	"Enchant Boots - Minor Speed", "Enchant Boots - Greater Stamina", "Enchant Boots - Greater Agility", "Enchant Boots - Spirit",
	"Enchant Gloves - Greater Agility", "Enchant Gloves - Greater Strength", "Enchant Gloves - Riding Skill",
	"Enchant Gloves - Fire Power", "Enchant Gloves - Healing Power",
	"Enchant Shield - Greater Stamina", "Enchant Shield - Superior Spirit", "Enchant Shield - Lesser Block",
	"Enchant Weapon - Crusader", "Enchant Weapon - Fiery Weapon", "Enchant Weapon - Lifestealing", "Enchant Weapon - Icy Chill",
	"Enchant Weapon - Demonslaying", "Enchant Weapon - Lesser Beastslayer", "Enchant Weapon - Superior Striking",
	"Enchant Weapon - Greater Striking", "Enchant Weapon - Spell Power", "Enchant Weapon - Healing Power",
	"Enchant Weapon - Agility",
	"Enchant 2H Weapon - Superior Impact", "Enchant 2H Weapon - Greater Impact", "Enchant 2H Weapon - Major Intellect",
	"Enchant 2H Weapon - Agility",
	-- in the book, but not something to sell as an enchant
	"Runed Arcanite Rod", "Lesser Magic Wand", "Enchanted Thorium", "Brilliant Mana Oil",
}
local known = E.recipes(BOOK)
local byKey = {}
for _, r in ipairs(known) do byKey[r.key] = r end

-- "Enchant Bracer - Greater Strength" for a public line, "-" for nothing; "~" in front marks a guess,
-- "!key" a wish that is not in the book; " [my]" / " [your]" who brings the materials
local function read(msg, opts)
	opts = opts or {}
	opts.enchants = opts.enchants or known
	local r = P.parse(msg, opts)
	if not r then return "-" end
	local out = {}
	for _, l in ipairs(r.lines) do
		if l.service ~= "enchant" then out[#out + 1] = l.service
		else
			local mine
			for _, k in ipairs(opts.enchants) do mine = mine or (k.key == l.item and k) end
			local name = l.item == nil and "?" or (mine and mine.name:gsub("^Enchant ", "") or ("!" .. l.item))
			out[#out + 1] = (l.guess and "~" or "") .. name .. (l.mats == "customer" and " [my]" or l.mats == "seller" and " [your]" or "")
		end
	end
	if #out == 0 then return "-" end
	return table.concat(out, " + ") .. " (" .. r.lang .. ")"
end
local function whisper(msg, known_, book) return read(msg, { direct = true, known = known_, enchants = book and E.recipes(book) }) end

do
	-- Resolving a quantity must discard the slots computed for a strength.
	eq("quantity on named enchant", read("LF enchanter 2 fiery"), "Weapon - Fiery Weapon (en)")
	local w = E.readAll("LF enchanter crusader")[1]
	w.effect, w.slot = "changed", "boots"
	eq("cached wishes are private", E.readAll("LF enchanter crusader")[1].effect, "crusader")
	local changes = E.recipes({ "Enchant Weapon - Crusader" })
	changes[1].id = 12345
	E.IndexBook(changes)
	local link = "LF enchanter |Henchant:12345|h[Enchant Weapon]|h"
	eq("index link by ID", read(link, { enchants = changes }), "Weapon - Crusader (en)")
	changes[1] = E.parseName("Enchant Weapon - Fiery Weapon")
	changes[1].id = 12345
	E.IndexBook(changes)
	eq("rescan replaces an ID at the same size", read(link, { enchants = changes }), "Weapon - Fiery Weapon (en)")
	eq("rescan drops previous effect", #E.of(changes, "crusader"), 0)
	local ranks = {
		{ slot = "boots", effect = "agi", amount = 5, tier = "greater" },
		{ slot = "boots", effect = "agi", amount = 7, tier = "superior" },
		{ slot = "boots", effect = "agi", amount = 7, tier = "major" },
	}
	local best, guess = E.resolve({ slot = "boots", effect = "agi", amount = 6 }, ranks)
	eq("nearest tie takes strongest", { best == ranks[3], guess }, { true, true })
	best, guess = E.resolve({ slot = "boots", effect = "agi", amount = 7 }, ranks)
	eq("exact tie keeps book order", { best == ranks[2], guess }, { true, true })
end

-- ---- the catalog: every vanilla name reads into its own key
do
	local seen, dup, unread = {}, {}, {}
	for _, c in ipairs(E.CATALOG_NAMES) do
		local e = E.parseName(c[1])
		if not e or e.effect:find("^x_") then unread[#unread + 1] = c[1]
		elseif seen[e.key] then dup[#dup + 1] = c[1] .. " = " .. seen[e.key]
		else seen[e.key] = c[1] end
	end
	eq("catalog: every name is read", unread, {})
	eq("catalog: no two names share a key", dup, {})
	eq("book: rods, wands and oils are left out", #known, #BOOK - 4)
end

-- ---- reading recipe names
local function nameKey(n, d) local e = E.parseName(n, d) return e and e.key or "-" end
eq("name bracer", nameKey("Enchant Bracer - Greater Strength"), "bracer:strength:greater")
eq("name base tier", nameKey("Enchant Chest - Stats"), "chest:stats:")
eq("name 2h", nameKey("Enchant 2H Weapon - Superior Impact"), "2h:damage:superior")
-- the game's own description of a fire enchant says "resistance to fire": not all resistances as a second meaning
do
	local e = E.parseName("Enchant Cloak - Lesser Fire Resistance", "Permanently enchant a cloak so that it increases resistance to fire by 10.")
	eq("fire resistance, described", { e.key, e.amount, e.alt and e.alt.effect or "-" }, { "cloak:fireres:lesser", 10, "-" })
end
eq("another enchanter offering", read("I can enchant +7 agi bracers for you if you bring mats"), "-")
eq("talk about enchants", read("what enchant is best for a warrior weapon, crusader or fiery?"), "-")
eq("name fiery", nameKey("Enchant Weapon - Fiery Weapon"), "weapon:fiery:")
eq("name cloak defense is armor", nameKey("Enchant Cloak - Superior Defense"), "cloak:armor:superior")
eq("name deflect", nameKey("Enchant Bracer - Minor Deflect"), "bracer:defense:minor")
eq("name winter's might", nameKey("Enchant Weapon - Winter's Might"), "weapon:wintersmight:")
eq("name rod", nameKey("Runed Arcanite Rod"), "-")
eq("name unknown effect kept", nameKey("Enchant Cloak - Moonlight Veil"), "cloak:x_moonlight_veil:")
eq("name french", nameKey("Enchantement de brassards (Force supérieure)"), "bracer:strength:greater")
eq("name french 2h", nameKey("Enchantement d'arme 2M (Impact excellent)"), "2h:damage:superior")
eq("name french named", nameKey("Enchantement d'arme (Croisé)"), "weapon:crusader:")

-- ---- names of items with the word of an enchant, a city or water in them (a real wrong invite: "WTB fiery war axe")
for _, n in ipairs({ "Fiery War Axe", "Fiery Plate Gauntlets", "Fiery Cord", "Fiery Gloves", "Fiery Cloak", "Fiery Core", "Robes of Fiery Devastation", "Staff of Fiery Wrath",
	"Tome of Fiery Arcana", "Crusader's Chain Helm", "Crusader's Silvered Chain Leggings", "Crusader's Gloves", "Crusader's Knapsack", "Gauntlets of the Scarlet Crusader",
	"Hammer of the Grand Crusader", "Girdle of Insight", "Fist of Revelation", "Drape of Recovery", "Elixir of Demonslaying", "Big Bag of Enchantment",
	"Wall of Water", "Globe of Water", "Stratholme Holy Water", "Elixir of Water Breathing", "Bread Knife", "Ironfoe", "Ironforge Breastplate", "Stormwind Tabard" }) do
	for _, f in ipairs({ "WTB %s", "LF %s pls", "anyone selling %s?", "WTB |cff0070dd|Hitem:870::::|h[%s]|h|r 30g" }) do
		eq("an item: " .. n, read((f:gsub("%%s", function() return n end))), "-")
	end
	eq("an item, whispered: " .. n, (whisper("do you have " .. n .. "?")):gsub(" %(%a+%)$", ""), "-")
end
eq("the enchant, on that axe", read("LF fiery on my fiery war axe"), "Weapon - Fiery Weapon (en)")
eq("the enchant, on a linked axe", read("LF enchanter crusader on |cff0070dd|Hitem:870::::|h[Fiery War Axe]|h|r"), "Weapon - Crusader (en)")
eq("the axe to be enchanted, not said with what", read("LF enchanter for my fiery war axe"), "? (en)")
eq("fiery sword: the enchant or a sword", read("WTB fiery sword"), "~Weapon - Fiery Weapon (en)")
eq("with materials it is the enchant", read("WTB fiery sword my mats"), "Weapon - Fiery Weapon [my] (en)")
eq("with an enchanter too", read("LF enchanter fiery dagger"), "Weapon - Fiery Weapon (en)")
eq("a tailor's gloves", read("LF tailor fiery gloves my mats"), "-")
eq("two-handed", read("LF crusader 2h sword"), "Weapon - Crusader (en)")
eq("the mage's own water by its link", read("WTB |cffffffff|Hitem:8079::::|h[Conjured Crystal Water]|h|r"), "water (en)")
eq("the city stays a city", read("LF port to ironforge"), "portal (en)")
-- which one: said in a word we do not know
local function unread(msg) local r = P.parse(msg, { enchants = known }) return r and r.lines[1] and r.lines[1].unread or "-" end
for _, m in ipairs({ "LF enchanter", "LF enchanter in IF bank, will tip", "any enchanter around pls my mats", "LF enchanter sw ah lvl 60 paying well", "cherche enchanteur à Forgefer svp", "LF mage for port" }) do
	eq("nothing named: " .. m, unread(m), "-")
end
eq("named, not known", unread("LF enchanter mongoose"), "mongoose")
eq("named, not known: a piece with it", unread("LF enchanter assault gloves"), "assault")

-- ---- public requests, English
eq("lf enchanter str bracer", read("LF enchanter +5 str bracer"), "Bracer - Strength (en)")
eq("exact stat and slot without enchant", read("need +5 str bracer"), "Bracer - Strength (en)")
eq("wtb crusader", read("WTB crusader"), "Weapon - Crusader (en)")
eq("2h dmg my mats", read("need ench 2h weapon +9 dmg my mats"), "2H Weapon - Superior Impact [my] (en)")
eq("lf fiery weapon", read("lf fiery weapon"), "Weapon - Fiery Weapon (en)")
eq("no ask word, short", read("ench chest +4 stats"), "Chest - Greater Stats (en)")
eq("number after the stat", read("LF enchanter bracers 7 stam pls"), "Bracer - Greater Stamina (en)")
eq("glued number", read("WTB enchant +7str bracers"), "Bracer - Greater Strength (en)")
eq("tier word", read("looking for an enchanter: greater stats to chest"), "Chest - Greater Stats (en)")
eq("tier word lesser", read("any enchanter for lesser stats chest?"), "Chest - Lesser Stats (en)")
eq("chest stamina", read("LF ench +10 stam chest, your mats"), "Chest - Major Stamina [your] (en)")
eq("chest intellect", read("need enchanter 10 int chest"), "Chest - Major Intellect (en)")
eq("chest health is not a Forever enchant", read("need enchanter 100 hp chest"), "~!chest:health:+100 (en)")
eq("resistance", read("LF enchanter cloak +5 all res"), "Cloak - Greater Resistance (en)")
eq("fire resistance", read("LF enchanter 12 fire res cloak"), "Cloak - Fire Resistance (en)")
eq("armor on cloak", read("LF enchanter +70 armor cloak"), "Cloak - Superior Defense (en)")
eq("defense bracer", read("need ench +7 def bracers"), "Bracer - Deflection (en)")
eq("spell power", read("WTB enchant 30 spell power wep, have mats"), "Weapon - Spell Power [my] (en)")
eq("healing weapon", read("LF enchanter +55 healing weapon"), "Weapon - Healing Power (en)")
eq("healing gloves", read("LF enchanter +35 healing gloves"), "Gloves - Healing Power (en)")
eq("agi 2h", read("LF enchanter +25 agi 2h"), "2H Weapon - Agility (en)")
eq("agi weapon", read("LF enchanter +15 agi weapon"), "Weapon - Agility (en)")
do
	local msg = "i search for enchant, clok agility +5, +25 agy weapon and agy +10 gloves, do you have ??"
	local complete = { "Enchant Cloak - Agility", "Enchant Weapon - Agility", "Enchant 2H Weapon - Agility", "Enchant Gloves - Greater Agility" }
	local expected = "Cloak - Agility + ~2H Weapon - Agility + Gloves - Greater Agility (en)"
	eq("all three agility enchants in chat", read(msg, { enchants = E.recipes(complete) }), expected)
	eq("all three agility enchants in a whisper", whisper(msg, false, complete), expected)
	local partial = { "Enchant Cloak - Lesser Agility", "Enchant Boots - Agility", "Enchant Gloves - Greater Agility" }
	eq("missing ranks keep their requested pieces", whisper(msg, false, partial),
		"!cloak:agility: + ~!2h:agility: + Gloves - Greater Agility (en)")
	eq("clok and agy by themselves", whisper("clok agy +5", false, complete), "Cloak - Agility (en)")
	eq("agy does not turn an item purchase into an enchant", read("WTB boots of agy"), "-")
end
eq("named, with slot", read("LF ench crusader on my 2h sword"), "Weapon - Crusader (en)")
eq("lifesteal", read("anyone do lifestealing? got mats"), "Weapon - Lifestealing [my] (en)")
eq("icy chill", read("WTB icy chill enchant"), "Weapon - Icy Chill (en)")
eq("demonslaying", read("need demonslaying on my sword"), "Weapon - Demonslaying (en)")
eq("beastslayer", read("LF enchanter beastslayer"), "Weapon - Lesser Beastslayer (en)")
eq("riding", read("LF enchanter riding skill gloves"), "Gloves - Riding Skill (en)")
eq("boots speed", read("LF ench boots minor speed"), "Boots - Minor Speed (en)")
eq("link in chat", read("WTB |cffffffff|Henchant:20034|h[Enchant Weapon - Crusader]|h|r"), "Weapon - Crusader (en)")
eq("tips are not an advert here", read("LF enchanter crusader, my mats + tips"), "Weapon - Crusader [my] (en)")
eq("level is not the number", read("lvl 40 LF enchanter str bracer +7"), "Bracer - Greater Strength (en)")
eq("money is not the number", read("LF enchanter crusader 5g tip"), "Weapon - Crusader (en)")
eq("enchanter only", read("LF enchanter"), "? (en)")
eq("with a mage order", read("LF mage port to SW and an enchanter for crusader"), "portal + Weapon - Crusader (en)")

-- a real whisper nobody answered (2026-12-14): "would like" asks, "yooo" is a greeting, two enchants in five words
eq("whisper: would like, drawn-out greeting", whisper("yooo i would like fiery weapon and movement speed on boots (8%) got mats"),
	"Weapon - Fiery Weapon [my] + ~Boots - Minor Speed [my] (en)")
eq("whisper: two enchants, one by name", whisper("fiery weapon and movement speed on boots"), "Weapon - Fiery Weapon + !boots:speed: (en)")
eq("whisper: would like, one", whisper("yooo i would like fiery weapon got mats"), "Weapon - Fiery Weapon [my] (en)")
eq("whisper: fr aimerais", whisper("salut j'aimerais arme flamboyante"), "Weapon - Fiery Weapon (fr)")
eq("whisper: talk stays talk", whisper("nice fiery and that speed on boots"), "-")
eq("whisper: would like to chat", whisper("i would like to know if you had fun"), "-")
-- ---- guesses
-- a stat that several pieces carry, and no piece: they are asked which ("half": what is known so far)
local function halfOf(msg, direct, half, names)
	local r = P.parse(msg, { enchants = names and E.recipes(names) or known, direct = direct, known = half ~= nil, half = half })
	local out = {}
	for _, l in ipairs(r and r.lines or {}) do
		local h = l.half
		out[#out + 1] = h and ("which piece: " .. (h.tier and h.tier .. " " or "") .. h.effect .. (h.amount and " " .. h.amount or "") .. " [" .. table.concat(h.pieces, " ") .. "]" .. (h.all and " all" or ""))
			or tostring(l.item) .. (l.guess and "?" or "")
	end
	return #out > 0 and table.concat(out, " + ") or "-"
end
eq("no slot: several fit", read("LF enchanter +7 stam"), "? (en)")
eq("no slot: what is asked", halfOf("LF enchanter +7 stam"):match("^which piece: stamina 7") ~= nil, true)
-- the piece and the stat as they said them, and we have it in several strengths: an order, for our best (linked)
eq("no number: the best we have", read("LF enchanter str to bracer"), "Bracer - Greater Strength (en)")
eq("no number, a name that is an item too", read("WTB beastslayer", { enchants = E.CATALOG }):sub(1, 1), "~")
eq("a piece without a stat, then a whole enchant (a real whisper)", whisper("i need chest +8 and bracers +7 str"), "Bracer - Greater Strength (en)")
eq("the same on two pieces", read("LF enchanter agi on gloves and boots", { enchants = E.CATALOG }):gsub("~", "#"), "Gloves - Superior Agility + Boots - Greater Agility (en)")
eq("no number, one recipe", read("LF enchanter int bracer"), "Bracer - Greater Intellect (en)")
eq("dmg on 'weapon' may be a 2h", read("LF enchanter +9 dmg weapon"), "~2H Weapon - Superior Impact (en)")
eq("a number nobody has: nearest", read("LF enchanter +6 stats chest"), "~Chest - Greater Stats (en)")
eq("percent speed, vanilla book", read("LF enchanter 4% speed boots"), "~Boots - Minor Speed (en)")

-- ---- what is not in the book
eq("not learned: exact vanilla one", read("LF enchanter +9 str bracer"), "!bracer:strength:superior (en)")
eq("not learned: named", read("WTB unholy weapon enchant"), "!weapon:unholy: (en)")
eq("not learned: no such enchant", read("LF enchanter +12 crit gloves"), "~!gloves:crit:+12 (en)")
eq("no book at all", read("WTB crusader", { enchants = {} }), "!weapon:crusader: (en)")

-- ---- public lines that are not for us
eq("no strength specified", read("need str bracer"), "-")
eq("ordinary chat", read("anyone have a spare shield for my alt?"), "-")
eq("group search", read("LFM strat live need tank and healer"), "-")
eq("stats talk", read("is 7 stam better than 7 str on bracers?"), "-")
eq("seller advert", read("WTS enchants: crusader, +15 agi, +4 stats, your mats"), "-")
eq("free enchant advert", read("Free [enchant] tips what you want"), "-")
eq("free enchant advert with a singular tip", read("FREE Enchants - tip what u can!"), "-")
eq("free enchant with tips appreciated", read("Free Enchant Weapon - Crusader, tips appreciated"), "-")
eq("buyer asking about availability", read("Free to enchant crusader? Will tip"), "Weapon - Crusader (en)")
eq("buyer offering a tip", read("LF enchant crusader, will tip what you want"), "Weapon - Crusader (en)")
eq("buyer asking for a free enchant", read("LF free enchant crusader, my mats"), "Weapon - Crusader [my] (en)")
eq("enchanter lfw", read("Enchanter LFW, crusader fiery +9 str, pst"), "-")
eq("enchanter here", read("300 enchanter here, can do +4 stats"), "-")
eq("formula", read("WTB Formula: Enchant Weapon - Crusader"), "-")
eq("enchanting mats", read("WTB enchanting mats, large brilliant shards"), "-")
eq("righteous orb", read("WTB righteous orb for crusader"), "-")
eq("trainer", read("where is the enchanting trainer?"), "-")
eq("disenchant", read("can anyone disenchant this for me?"), "-")
eq("enchanted thorium", read("WTB enchanted thorium bars"), "-")
eq("guild recruiting", read("guild recruiting, we need an enchanter"), "-")
eq("no ask, long talk", read("my last ench was a waste of a good shield and stam"), "-")
eq("a mage order stays a mage order", read("LF port to SW"), "portal (en)")
eq("water", read("WTB 2 stacks water"), "water (en)")

-- ---- French
eq("fr bracer", read("cherche enchanteur +7 force brassards"), "Bracer - Greater Strength (fr)")
eq("fr my mats", read("besoin d'un enchanteur pour +4 caracs plastron, mes compos"), "Chest - Greater Stats [my] (fr)")
eq("fr your mats", read("recherche enchanteur +7 endurance bottes avec tes compos"), "Boots - Greater Stamina [your] (fr)")
eq("fr crusader", read("cherche enchanteur pour croisé sur mon arme"), "Weapon - Crusader (fr)")
eq("fr fiery", read("qqn pour arme flamboyante ?"), "Weapon - Fiery Weapon (fr)")
eq("fr 2h", read("cherche enchantement arme 2m +9 dégâts"), "2H Weapon - Superior Impact (fr)")
eq("fr cloak", read("cherche enchanteur cape +5 résistances svp"), "Cloak - Greater Resistance (fr)")
eq("fr tier", read("cherche enchanteur caractéristiques supérieures plastron"), "Chest - Greater Stats (fr)")
eq("fr gloves", read("besoin enchanteur +10 agilité gants"), "Gloves - Greater Agility (fr)")
eq("fr advert", read("vends enchantements croisé, +4 caracs"), "-")
eq("fr no enchanting word", read("cherche groupe pour scholo, besoin d'un bouclier"), "-")
eq("fr mage", read("cherche portail pour hurlevent"), "portal (fr)")

-- ---- whispers
eq("w order", whisper("can you ench my bracers +7 str?"), "Bracer - Greater Strength (en)")
eq("w named, short", whisper("crusader"), "Weapon - Crusader (en)")
eq("w named, talk", whisper("my crusader procs all the time on this boss lol"), "-")
eq("w talk", whisper("nice enchant bro"), "-")
eq("w answer from a customer", whisper("+7 str bracer", true), "Bracer - Greater Strength (en)")
-- a stranger whispering a piece, a stat and how strong is ordering it (it used to wait for a word like "enchant")
eq("w same from a stranger", whisper("+7 str bracer"), "Bracer - Greater Strength (en)")
eq("w a stranger, tier and piece", whisper("superior stam chest"), "Chest - Superior Stamina (en)")
eq("w a stranger, talk about a piece", whisper("my chest has superior stam already"), "-")
-- dressed up: the greeting, where they stand, their materials and the tip do not make it too long ("yo fiery, im at if", missed in game on 12 Dec)
for _, o in ipairs({ { "fiery", "Weapon - Fiery Weapon" }, { "crusader", "Weapon - Crusader" }, { "+7 str bracer", "Bracer - Greater Strength" } }) do
	for _, a in ipairs({ "", "yo ", "hey ", "hi man ", "hello friend, ", "yo dude " }) do
		for _, b in ipairs({ "", ", im at if", " im in sw bank", ", im at ironforge ah", " im here", " near the bank", ", 5g tip", " ill tip", " ty" }) do
			eq("w " .. a .. o[1] .. b, whisper(a .. o[1] .. b), o[2] .. " (en)")
		end
		eq("w with mats: " .. a .. o[1], whisper(a .. o[1] .. ", i have mats im in if"), o[2] .. " [my] (en)")
	end
end
for _, m in ipairs({ "nice fiery on that axe", "i already have fiery on my weapon", "got fiery from another guy", "is fiery better than crusader for warrior", "my fiery procs so much lol",
	"dude that crusader enchant is sick", "bought crusader already", "im at the bank now", "yo man im in sw", "im back", "brb back in 5", "ill be back" }) do
	eq("w talk: " .. m, (whisper(m)):gsub(" %(%a+%)$", ""), "-")
end
eq("w two pieces at once", whisper("+7 str bracer and 4 stats chest"), "Bracer - Greater Strength + Chest - Greater Stats (en)")
eq("w time is no strength", whisper("fiery pls, be back in 2 min"), "Weapon - Fiery Weapon (en)")
-- other words for the same: dex is agility, back is the cloak, wrist the bracers
local function keyOf(msg, direct) local r = P.parse(msg, { enchants = known, direct = direct }) return r and r.lines[1] and tostring(r.lines[1].item):gsub(":[^:]*$", "") or "-" end
for _, p in ipairs({ { "7 dex gloves", "7 agi gloves" }, { "dexterity on boots", "agility on boots" }, { "3 dex back", "3 agi cloak" }, { "3 agi to back", "3 agi to cloak" }, { "5 res on my back", "5 res on my cloak" },
	{ "armor for back", "armor for cloak" }, { "7 str wrist", "7 str bracer" }, { "7 str on my wrists", "7 str on my bracers" }, { "7 str wristguards", "7 str bracers" }, { "7 agi hands", "7 agi gloves" } }) do
	local want = keyOf("LF enchanter " .. p[2])
	eq("there is an answer: " .. p[2], want ~= "-" and want ~= "nil", true)
	eq("LF enchanter " .. p[1], keyOf("LF enchanter " .. p[1]), want)
	eq("w " .. p[1], keyOf(p[1] .. ", im at if", true), want)
end
eq("back home", read("LF port back to ironforge"), "portal (en)")
eq("im back is no cloak", keyOf("im back, 7 agi gloves pls", true), "gloves:agility")
eq("back in town is no cloak", read("LF enchanter, back in org"), "? (en)")
eq("w a stranger, a piece and a stat but no strength", whisper("mining gloves"), "!gloves:mining: (en)")
-- long, two enchants, no "enchant" anywhere: what was missed in game on 11 Dec
eq("w two enchants in a long whisper", read("poly, can i get superior stam for chest, advanced mining for gloves? ive got the mats",
	{ direct = true, enchants = E.recipes({ "Enchant Chest - Superior Stamina", "Enchant Gloves - Advanced Mining" }) }),
	"Chest - Superior Stamina [my] + Gloves - Advanced Mining [my] (en)")
eq("w a stranger who asks for a stat on a piece", whisper("want +7 str on bracers"), "Bracer - Greater Strength (en)")
eq("w the same, another stat and piece", whisper("want +10 int on chest"), "Chest - Major Intellect (en)")
eq("w a piece no enchanter works on", whisper("want +5 str ring"), "-")
-- "do you have +65 sp" (a real whisper, 2026-12-10): asking whether we have it, a stat and its number, no piece
-- +65 spell power is Spellblasting, a two-hander enchant of Forever: that one, whether we have it or not
eq("w do you have, a number one enchant has", whisper("do you have +65 sp"), "!2h:spellblasting: (en)")
eq("w the same, the piece named", whisper("need +65 sp on 2h weapon"), "!2h:spellblasting: (en)")
eq("w do you have, a number no enchant has", whisper("do you have +70 sp"), "!:spellpower:+70 (en)")
-- no number, nothing of ours on that piece: sure we cannot, whichever they meant
eq("w a stat on a piece, none of ours", whisper("can you do spell power on 2h?", false, {}), "!2h:spellpower: (en)")
-- a weapon enchant of ours fits a two-hander too: our guess, left to the user
eq("w a stat on a piece, a weapon one of ours", whisper("can you do spell power on 2h?"), "~Weapon - Spell Power (en)")
-- +7 strength is on bracers and on gloves: ours is only a guess, and a guess is never invited for on its own
eq("w do you have, a number two pieces have", whisper("do you have +7 str"), "? (en)")
-- a stat on one piece only, no piece named: that piece
eq("w do you have, a number one piece has", whisper("do you have +9 str"), "!bracer:strength:superior (en)")
-- no piece, no number: spell power is on six pieces, our one necklace is a guess (a real whisper, 2026-12-10)
eq("w any spell power, one of ours", whisper("any spell power enchants?", false, { { "Enchant Necklace - Spell Power",
	"Permanently enchant a necklace to increase spell damage and healing by up to 6." } }), "? (en)")
-- "hey, can you do supewrior impact? your mats" (a real whisper, 2026-12-12, no answer): called by the name the game
-- gives it, without the piece, and misspelt
do
	local I = { "Enchant 2H Weapon - Lesser Impact", "Enchant 2H Weapon - Greater Impact", "Enchant 2H Weapon - Impact", "Enchant Chest - Superior Stamina", "Enchant Bracer - Superior Stamina" }
	for _, m in ipairs({ "hey, can you do supewrior impact? your mats", "superior impact", "yo superior impact, im at if", "do you have superior impact", "sup impact on my weapon?", "superiour impact pls" }) do
		eq("w " .. m, halfOf(m, true, nil, I), "2h:damage:superior")
	end
	eq("public, no word of enchanting", halfOf("WTB superior impact", false, nil, I), "2h:damage:superior")
	eq("greater impact, misspelt", halfOf("can you do grater impact", true, nil, I), "2h:damage:greater")
	eq("superior striking is for one-handers", halfOf("superior striking", true, nil, I), "weapon:damage:superior")
	eq("several pieces have it: which one", halfOf("superior stamina", true, nil, I), "which piece: superior stamina [chest bracer]")
	local h = { effect = "stamina", tier = "superior" }
	eq("the piece alone is the answer", halfOf("chest", true, h, I), "chest:stamina:superior")
	eq("with words around it", halfOf("for my wrists pls, im in if", true, h, I), "bracer:stamina:superior")
	eq("both", halfOf("chest and bracers", true, h, I), "chest:stamina:superior + bracer:stamina:superior")
	eq("something else instead", halfOf("superior impact then", true, h, I), "2h:damage:superior")
	eq("a strength we have for no piece: a plain no", halfOf("greater agility", true, nil, I), ":agility:greater")
	for _, m in ipairs({ "greater healing potion", "do you have superior mana pots", "major healing potion pls", "greater agility elixir", "scroll of stamina", "can i get int pls", "any speed?", "can you heal me", "sup man", "sup bro u there", "great stats on that chest", "im a minor league player" }) do
		eq("w not for an enchanter: " .. m, halfOf(m, true, nil, I), "-")
	end
	-- every name in the game's list gets an answer when it is whispered, unless it is an everyday word
	local quiet = {}
	for _, e in ipairs(E.CATALOG_NAMES) do
		local what = e[1]:match(" %- (.+)$")
		if what and halfOf("can you do " .. what:lower() .. "?", true, nil, I) == "-" then quiet[what] = true end
	end
	local list = {} for w in pairs(quiet) do list[#list + 1] = w end table.sort(list)
	eq("no answer to these only", table.concat(list, ", "), "Defense, Dodge, Fishing, Herbalism, Intellect, Mining, Resistance, Skinning, Speed, Spirit, Wisdom")
end
eq("w u got, by name", whisper("u got crusader"), "Weapon - Crusader (en)")
eq("w the same in French", whisper("tu as +65 puissance des sorts"), "!2h:spellblasting: (fr)")
eq("w do you have, nothing of ours", whisper("do you have time"), "-")
eq("w do you have, a stat without a number", whisper("do you have a lot of stamina"), "-")
eq("public: u got is said to someone else", read("nice ench u got there"), "-")
-- "LFW [Tailoring] [Enchanting]": another crafter looking for work, never an order, even whispered to us (2026-12-10)
do
	local tl = "|cffffd000|Htrade:Player-6940-0ABCDEF0:3908:197|h[Tailoring]|h|r"
	local el = "|cffffd000|Htrade:Player-6940-0ABCDEF0:7411:333|h[Enchanting]|h|r"
	eq("LFW whispered, an enchant listed", whisper("LFW " .. tl .. " " .. el .. " - can do crusader"), "-")
	eq("LFW whispered, several listed", whisper("LFW " .. tl .. " " .. el .. " - mooncloth bags, crusader, fiery - pst"), "-")
	eq("LFW whispered, asking who needs", whisper("LFW " .. el .. " who needs enchants?"), "-")
	eq("looking for work, in public", read("looking for work " .. el .. " any enchant, your mats"), "-")
	eq("LF work, French", whisper("je cherche du travail " .. el .. " crusader"), "-")
	eq("LF an enchanter is still a request", whisper("LF enchanter for crusader"), "Weapon - Crusader (en)")
end
-- the addon's own words read back as the same enchant (a sweep of the whole catalogue, 2026-12-10)
eq("mana per 5s is mp5", whisper("need +4 mana per 5s on bracer", false, {}), "!bracer:mp5: (en)")
eq("frost damage +15 on a weapon is Winter's Might", whisper("need +15 frost damage on weapon", false, {}), "!weapon:wintersmight: (en)")
eq("hate is not haste", whisper("i hate enchanting"), "-")
eq("hate mineure is", whisper("je veux hâte mineure sur gants", false, {}), "!gloves:haste:minor (fr)")
eq("public: you have, chatter", read("lol you got +7 agi on cloak"), "-")
eq("w asking about gear, no stat", whisper("can you look at my chest"), "-")
eq("w customer talk", whisper("that shield of yours has a lot of stam on it, where did you get it", true), "-")
eq("w fr", whisper("tu peux enchanter mes brassards +7 force ? j'ai les compos"), "Bracer - Greater Strength [my] (fr)")
eq("w sell me", whisper("can you sell me a crusader enchant"), "Weapon - Crusader (en)")
-- the recipe as the game names it is that recipe, not "any strength": we only have Lesser Agility for cloaks
eq("w recipe name, not ours", whisper("Enchant Cloak - Agility"), "!cloak:agility: (en)")
eq("w recipe name asked", whisper("can you do Enchant Cloak - Agility?"), "!cloak:agility: (en)")
eq("w recipe name no spaces", whisper("enchant cloak-agility pls"), "!cloak:agility: (en)")
eq("w recipe name, ours", whisper("Enchant Bracer - Strength"), "Bracer - Strength (en)")
eq("w recipe names, a list", whisper("hey can you do. Enchant Necklace - Agility,Enchant Cloak - Agility,Enchant Bracer - Superior Agility,Enchant Gloves - Greater Agility, Enchant Boots - Greater Agility"),
	"!neck:agility: + !cloak:agility: + !bracer:agility:superior + Gloves - Greater Agility + Boots - Greater Agility (en)")
eq("w loose words stay any strength", whisper("enchant cloak agility"), "Cloak - Lesser Agility (en)")
eq("w loose words stay any strength 2", whisper("cloak agility pls"), "Cloak - Lesser Agility (en)")
-- WoW Forever's own enchants are known by their name too, without an enchanting word (a real whisper, 2026-12-10)
do
	local fbook = E.recipes({ "Enchant Weapon - Insight", "Enchant Weapon - Recovery", "Enchant Gloves - Lotus Claw",
		"Enchant Off-Hand - Wisdom", "Enchant Weapon - Crusader" })
	local function fw(msg) return read(msg, { direct = true, enchants = fbook }) end
	eq("w forever: insight", fw("hey need Insight pls"), "Weapon - Insight (en)")
	eq("w forever: recovery", fw("recovery?"), "Weapon - Recovery (en)")
	eq("w forever: lotus claw", fw("can u do lotus claw"), "Gloves - Lotus Claw (en)")
	eq("w forever: french", fw("clairvoyance stp"), "Weapon - Insight (fr)")
	eq("w forever: talk", fw("my insight proc keeps my mana up all fight, love it"), "-")
	eq("w forever: wisdom needs an enchanting word", fw("need wisdom"), "-")
	eq("w forever: wisdom with one", fw("need wisdom enchant on my offhand"), "Off-Hand - Wisdom (en)")
	eq("w forever: the orb is an item", fw("wtb orb of mystic insight"), "-")
	eq("forever public: wtb insight", read("WTB insight", { enchants = fbook }), "Weapon - Insight (en)")
end

-- ---- describing
eq("describe en", E.describe("bracer:strength:greater", "en"), "bracer +7 strength")
eq("describe fr", E.describe("bracer:strength:greater", "fr"), "brassards +7 force")
eq("describe named", E.describe("weapon:crusader:", "en"), "weapon Crusader")
eq("describe named fr", E.describe("weapon:crusader:", "fr"), "arme Croisé")
eq("describe 2h", E.describe("2h:damage:superior", "en"), "2H weapon +9 damage")
eq("describe stats fr", E.describe("chest:stats:greater", "fr"), "plastron +4 toutes caractéristiques")
eq("describe no number", E.describe("shield:block:lesser", "en"), "shield lesser block")
eq("describe no number fr", E.describe("shield:block:lesser", "fr"), "bouclier blocage inférieur")
eq("describe wish", E.describe("gloves:crit:+12", "en"), "gloves +12 crit")
eq("describe nothing", E.describe(nil, "fr"), "un enchantement")
eq("describe own number", E.describe("boots:speed:minor", "en", 4, true), "boots +4% run speed")

-- ---- who brings the materials
eq("mats mine", E.mats(T.normalize("I have mats")), "customer")
eq("mats yours", E.mats(T.normalize("with your mats please")), "seller")
eq("mats none", E.mats(T.normalize("I don't have mats")), "seller")
eq("mats unsaid", E.mats(T.normalize("crusader pls")), nil)

-- ---- descriptions: what the recipe says it does. The names here are NOT in the vanilla list on purpose.
local FOREVER = E.recipes({
	{ "Enchant Boots - Minor Speed", "Permanently enchant boots to give a slight movement speed increase." },
	{ "Enchant Boots - Swiftness", "Permanently enchant boots to increase movement speed by 4%." },
	{ "Enchant Boots - Greater Stamina", "Permanently enchant boots to increase Stamina by 7." },
	{ "Enchant Bracer - Greater Strength", "Permanently enchant bracers to increase Strength by 9." },
	{ "Enchant Bracer - Strength", "Permanently enchant bracers to increase Strength by 5." },
	{ "Enchant Chest - Titan's Blessing", "Permanently enchant a piece of chest armor to increase all stats by 5." },
	{ "Enchant Cloak - Flameward", "Permanently enchant a cloak to increase Fire resistance by 7." },
	{ "Enchant Gloves - Precision", "Permanently enchant gloves to increase your chance to hit by 1%." },
	{ "Enchant Gloves - Sharp Eye", "Permanently enchant gloves to increase critical strike chance by 1%." },
	{ "Enchant Gloves - Minor Haste", "Permanently enchant gloves to increase attack speed by 1%." },
	{ "Enchant Weapon - Spell Power", "Permanently enchant a melee weapon to increase damage and healing done by magical spells and effects by up to 30." },
	{ "Enchant 2H Weapon - Agility", "Permanently enchant a two-handed melee weapon to increase Agility by 15." },
	{ "Enchant Weapon - Crusader", "Permanently enchant a melee weapon so that often when attacking in melee it heals for 75 to 125 and increases Strength by 100 for 15 sec." },
	{ "Enchant Cloak - Dodge", "Permanently enchant a cloak to increase dodge by 1%." },
	{ "Enchant Shield - Bulwark", "Permanently enchant a shield to give 120 additional armor." },
	{ "Ironhide Rune", "Permanently enchant a shield to increase Stamina by 12." },
	{ "Runed Truesilver Rod", "Needed by an enchanter to make more difficult enchantments." },
	{ "Minor Wizard Oil", "While applied to target weapon it increases spell damage by up to 8." },
})
local fKey = {}
for _, r in ipairs(FOREVER) do fKey[r.key] = r end
local function fread(msg)
	local r = P.parse(msg, { enchants = FOREVER })
	local l = r and r.lines[1]
	if not l then return "-" end
	return (l.guess and "~" or "") .. (fKey[l.item] and fKey[l.item].name:gsub("^Enchant ", "") or ("!" .. tostring(l.item)))
end
eq("desc: rods and oils left out", #FOREVER, 16)
eq("desc: number from the text", fKey["boots:speed:+4"] and fKey["boots:speed:+4"].amount, 4)
eq("desc: percent seen", fKey["boots:speed:+4"] and fKey["boots:speed:+4"].percent, true)
eq("desc: slot from the text", nameKey("Ironhide Rune", "Permanently enchant a shield to increase Stamina by 12."), "shield:stamina:+12")
eq("desc: chest armor is the slot", nameKey("Enchant Chest - Titan's Blessing", "Permanently enchant a piece of chest armor to increase all stats by 5."), "chest:stats:+5")
eq("desc: server number wins", fKey["bracer:strength:greater"].amount, 9)
eq("desc: a proc's numbers are ignored", fKey["weapon:crusader:"].amount, nil)
eq("desc: 4% speed", fread("LF enchanter 4% speed"), "Boots - Swiftness")
eq("desc: boots speed is the game's Boots - Speed, which this book lacks", fread("LF enchanter boots speed"), "!boots:speed:")
eq("desc: movement wording", fread("WTB ench +4 movement speed boots"), "Boots - Swiftness")
eq("desc: 5 all stats chest", fread("LF enchanter 5 all stats chest"), "Chest - Titan's Blessing")
eq("desc: 7 fire res cloak", fread("LF ench 7 fire res cloak"), "Cloak - Flameward")
eq("desc: +15 agi 2h", fread("LF enchanter +15 agi 2h"), "2H Weapon - Agility")
eq("desc: 30 spell power wep", fread("LF enchanter 30 spell power wep"), "Weapon - Spell Power")
eq("desc: hit", fread("LF enchanter 1% hit gloves"), "Gloves - Precision")
eq("desc: crit", fread("LF enchanter +1 crit gloves"), "Gloves - Sharp Eye")
eq("desc: haste", fread("LF enchanter gloves haste"), "Gloves - Minor Haste")
eq("desc: dodge", fread("LF enchanter 1% dodge cloak"), "Cloak - Dodge")
eq("desc: armor", fread("LF enchanter +120 armor shield"), "Shield - Bulwark")
eq("desc: name without 'Enchant'", fread("LF enchanter 12 stam shield"), "Ironhide Rune")
eq("desc: +9 str is our Greater here", fread("LF enchanter +9 str bracer"), "Bracer - Greater Strength")
eq("desc: +7 str is nobody's here", fread("LF enchanter +7 str bracer"), "~Bracer - Greater Strength")
eq("desc: asked by its own name", fread("LF enchanter titan s blessing"), "Chest - Titan's Blessing")
eq("desc: crusader still by name", fread("WTB crusader"), "Weapon - Crusader")
eq("desc: hit is a word too", fread("LF enchanter, hit me up, need +5 str bracer"), "Bracer - Strength")

-- ---- search, for the order picker
local function names(list)
	local out = {}
	for i, r in ipairs(list) do out[i] = (r.name:gsub("^Enchant ", "")) end
	return table.concat(out, " | ")
end
eq("search slot + stat", names(E.search("bracer str", known, 2)), "Bracer - Lesser Strength | Bracer - Strength")
eq("search number", names(E.search("7 str", known, 2)), "Bracer - Greater Strength | Bracer - Lesser Strength")
eq("search typed name", names(E.search("crus", known, 3)), "Weapon - Crusader")
eq("search description", names(E.search("movement 4%", FOREVER, 1)), "Boots - Swiftness")
eq("search description word", names(E.search("magical", FOREVER, 3)), "Weapon - Spell Power")
eq("search slot only", #E.search("shield", known), 3)
eq("search empty gives all", #E.search("", known), #known)
eq("search max", #E.search("", known, 5), 5)
eq("search nothing", #E.search("zzzz", known), 0)
eq("line", E.line("bracer:strength:greater", "customer"),
	{ service = "enchant", item = "bracer:strength:greater", module = "enchanting", mats = "customer", slot = "bracer" })

-- ---- misreads found on 2026-12-16 by running the same whispers through another addon
-- short "inferior" and "lesser": the weakest was read as no strength at all, and the strongest was offered
eq("inf: whispered", whisper("i need inf stam bracers"), "Bracer - Inferior Stamina (en)")
eq("inf: no asking word", whisper("inf stam bracers"), "Bracer - Inferior Stamina (en)")
eq("inf: public", read("LF enchanter inf stam bracers, have mats"), "Bracer - Inferior Stamina [my] (en)")
eq("inf: not in the book", read("LF enchanter inf stam chest"), "!chest:stamina:inferior (en)")
eq("inf: after the piece", whisper("chest inf stam?"), "!chest:stamina:inferior (en)")
eq("inf: french, where it is Lesser", whisper("besoin endu inf brassards svp"), "Bracer - Lesser Stamina (fr)")
eq("inf: french, last word", whisper("brassards endu inf svp"), "Bracer - Lesser Stamina (fr)")
eq("lsr", whisper("lsr stam bracers pls"), "Bracer - Lesser Stamina (en)")
-- "4" for "for"
eq("mats 4: a strength follows", whisper("what mats 4 inf stam bracers"), "Bracer - Inferior Stamina (en)")
eq("much 4: a number follows", whisper("how much 4 9 stam bracers"), whisper("how much for 9 stam bracers"))
eq("much 4: a name follows", whisper("how much 4 fiery"), "Weapon - Fiery Weapon (en)")
eq("mats, 4 stam: the number stays", whisper("got mats 4 stam bracers pls"), whisper("4 stam bracers pls, got mats"))
-- the price of an enchant, asked without a question mark, is a question about that enchant
eq("price of one", whisper("how much for stats chest"), whisper("how much for stats chest?"))
eq("price of one, with its number", whisper("how much for +3 stats chest"), whisper("how much for +3 stats chest?"))
eq("price of one is read", whisper("how much for +3 stats chest") ~= "-", true)
eq("price, french", whisper("combien pour agi sur les bottes"), whisper("combien pour agi sur les bottes ?"))
eq("price of nothing named", whisper("how much for the chest"), "-")
eq("price of an item", whisper("how much for the Fiery War Axe"), "-")
eq("price in public is talk", read("how much do people pay for stats chest"), "-")
-- names written wrongly
for _, m in ipairs({ "crusdaer", "crusade", "can you do crusdaer", "crusade pls", "how much for crusade" }) do eq("crusader: " .. m, whisper(m), "Weapon - Crusader (en)") end
for _, m in ipairs({ "firy", "feiry", "firy wep how mch", "ur price for feiry", "feiry weapon pls" }) do eq("fiery: " .. m, whisper(m), "Weapon - Fiery Weapon (en)") end
-- "fairy" for "fiery" (seen by the user): an ordinary word too
for _, m in ipairs({ "fairy", "fairy pls", "can you do fairy", "fairy how much", "fairy weapon?", "hi i need fairy" }) do eq("fiery: " .. m, whisper(m), "Weapon - Fiery Weapon (en)") end
eq("fairy, with an enchanter", read("LF enchanter fairy my mats"), "Weapon - Fiery Weapon [my] (en)")
eq("fairy weapon, public", read("LF fairy weapon"), "Weapon - Fiery Weapon (en)")
for _, m in ipairs({ "WTB fairy dust", "anyone selling fairy dragon pet?", "any fairy around?", "LF fairy wings" }) do eq("a fairy: " .. m, read(m), "-") end
for _, m in ipairs({ "do you have the fairy dragon pet?", "wtb fairy dust", "how much for the fairy wings" }) do eq("a fairy, whispered: " .. m, whisper(m), "-") end
for _, m in ipairs({ "life stealing?", "life steal pls" }) do eq("lifestealing: " .. m, whisper(m), "Weapon - Lifestealing (en)") end
eq("crusdaer, public", read("LF crusdaer my mats"), "Weapon - Crusader [my] (en)")
eq("crusade, with an enchanter", read("LF enchanter crusade on 2h"), "Weapon - Crusader (en)")
for _, m in ipairs({ "any crusade guild around?", "LF group scarlet crusade quests", "anyone know where the crusade camp is?", "need help with Scarlet Crusade pls" }) do eq("crusade, the people: " .. m, read(m), "-") end
for _, m in ipairs({ "want to do scarlet crusade quests?", "are you in the argent crusade" }) do eq("crusade, the people, whispered: " .. m, whisper(m), "-") end
-- "boots of agility" to buy is an item
for _, m in ipairs({ "wtb boots of agility", "wtb cloak of stamina pls", "buying bracers of strength", "wtb gloves of the agility" }) do eq("an item by its suffix: " .. m, whisper(m), "-") end
eq("not an item: on boots", whisper("wtb agility on boots"), "Boots - Greater Agility (en)")
eq("not an item: an enchant said", whisper("wtb enchant boots of agility"), "Boots - Greater Agility (en)")
eq("not an item: my mats", whisper("wtb boots of agility my mats"), "Boots - Greater Agility [my] (en)")
eq("not an item: can you do", whisper("can you do boots of agility"), "Boots - Greater Agility (en)")

-- ---------------------------------------------------------------------------------------------
-- Part 2: Module.lua with stand-ins for the few game calls it needs.
local prices, bags, printed = {}, {}, {}
local shards = { [20725] = "Nexus Crystal", [14344] = "Large Brilliant Shard", [12811] = "Righteous Orb", [16204] = "Illusion Dust" }
core.db = { prices = prices, sell = {} }
core.Print = function(msg) printed[#printed + 1] = msg end
core.Desk = {
	Price = function(service) return prices[service] or { mode = "tips" } end,
	PriceOf = function(line) return core.modules[line.module].priceOf(line) or E.price() end,
	Sells = function(service) return core.db.sell[service] ~= false end,
	Open = function(t)
		local out = {}
		for _, l in ipairs(t.lines) do
			if l.state == "ready" and not l.done then out[#out + 1] = l end
		end
		return out
	end,
}
local RECIPES = {
	[20034] = { name = "Enchant Weapon - Crusader", desc = "Permanently enchant a melee weapon to often heal and increase Strength.",
		reagents = { { 14344, 4 }, { 12811, 2 } } },
	[20010] = { name = "Enchant Bracer - Superior Strength", desc = "Permanently enchant bracers to increase Strength by 9.",
		reagents = { { 16204, 6 }, { 14344, 2 } } },
	[13890] = { name = "Enchant Boots - Minor Speed", desc = "Permanently enchant boots to give a slight movement speed increase.",
		reagents = { { 14344, 1 } } },
	[20051] = { name = "Runed Arcanite Rod", desc = "Needed by an enchanter.", reagents = {} },
}
local open = { professionID = 333 }
C_TradeSkillUI = {
	GetBaseProfessionInfo = function() return open end,
	GetAllRecipeIDs = function() return { 20034, 20010, 13890, 20051 } end,
	GetRecipeInfo = function(id) return { name = RECIPES[id].name, learned = true } end,
	GetRecipeDescription = function(id) return RECIPES[id].desc end,
	GetRecipeNumReagents = function(id) return #RECIPES[id].reagents end,
	GetRecipeReagentInfo = function(id, i) local r = RECIPES[id].reagents[i] return shards[r[1]], "icon", r[2], 0 end,
	GetRecipeReagentItemLink = function(id, i) return "|cff0070dd|Hitem:" .. RECIPES[id].reagents[i][1] .. ":0:0:0|h[x]|h|r" end,
}
GetItemCount = function(id) return bags[id] or 0 end
IsPlayerSpell = function() return false end
load("BFF/Core/Mats.lua", "BFF", core)
load("BFF_Enchanting/Module.lua", "BFF_Enchanting", E)
local mod = core.modules.enchanting
eq("module registered", mod ~= nil and mod.id, "enchanting")
eq("module: global handle", core.Enchanting == mod, true)
eq("module: service", { mod.services[1].id, mod.services[1].price.mode, table.concat(mod.services[1].modes, ",") },
	{ "enchant", "mats_tip", "mats_tip,mats_fee,own_mats,free" })
eq("module: not usable before the book is read", mod.usable(), false)
eq("module: verdict before the book is read", mod.verdict({ service = "enchant", item = "weapon:crusader:" }), "unknown")

open = { professionID = 171 } -- Alchemy is open: nothing is read
eq("scan: another profession", E.Scan(), 0)
open = { professionID = 333 }
eq("scan: enchants read", E.Scan(), 3)
eq("scan: saved", { BFFEnchantCharDB.recipes[20034].name, BFFEnchantCharDB.recipes[20034].reagents[2].id,
	BFFEnchantCharDB.recipes[20034].reagents[2].count, BFFEnchantCharDB.recipes[20051] == nil,
	BFFEnchantCharDB.recipes[13890].desc ~= nil }, { "Enchant Weapon - Crusader", 12811, 2, true, true })
eq("scan: said once", #printed, 1)
E.Scan()
eq("scan: silent the second time", #printed, 1)
-- Opening the same book again (a macro that links it, every few minutes) changes nothing and rebuilds nothing:
-- rebuilding read 680 recipes, a freeze in the game. Descriptions of recipes not learned are asked for once.
do
	local list = E.known()
	local _, changed = E.Scan()
	eq("scan: the same book changes nothing", changed, false)
	eq("scan: the same book keeps the list", E.known() == list, true)
	local C, asked = C_TradeSkillUI, 0
	local ids, info, desc = C.GetAllRecipeIDs, C.GetRecipeInfo, C.GetRecipeDescription
	C.GetAllRecipeIDs = function() return { 20034, 20010, 13890, 20051, 1248757 } end
	C.GetRecipeInfo = function(id)
		if id == 1248757 then return { name = "Enchant Weapon - Insight", learned = false } end
		return info(id)
	end
	C.GetRecipeDescription = function(id)
		if id == 1248757 then asked = asked + 1 return "Permanently enchant a Melee Weapon to have a chance to grant Insight." end
		return desc(id)
	end
	_, changed = E.Scan()
	eq("scan: a recipe not learned is new", { changed, asked }, { true, 1 })
	_, changed = E.Scan()
	eq("scan: its description is not asked again", { changed, asked }, { false, 1 })
	RECIPES[20010].desc = "Permanently enchant bracers to increase Strength by 10."
	list = E.known()
	_, changed = E.Scan()
	eq("scan: a new description is a change", { changed, E.known() ~= list, mod.describe({ item = "bracer:strength:superior" }, "en") },
		{ true, true, "bracer +10 strength" })
	RECIPES[20010].desc = "Permanently enchant bracers to increase Strength by 9."
	E.Scan()
	-- a recipe the game does not call learned is never ours; one saved as ours by mistake is taken out again
	C.GetAllRecipeIDs = function() return { 20034, 20010, 13890, 20051, 1248757, 27837, 23800 } end
	C.GetRecipeInfo = function(id)
		if id == 1248757 then return { name = "Enchant Weapon - Insight", learned = false } end
		if id == 27837 then return { name = "Enchant 2H Weapon - Agility" } end -- nothing said about it
		if id == 23800 then return { name = "Enchant Weapon - Agility", learned = false } end
		return info(id)
	end
	BFFEnchantCharDB.recipes[23800] = { name = "Enchant Weapon - Agility", reagents = {} } -- saved by mistake
	E.Scan()
	eq("scan: not called learned, not ours", { mod.verdict({ service = "enchant", item = "2h:agility:" }), BFFEnchantCharDB.recipes[27837] == nil }, { "unknown", true })
	eq("scan: saved by mistake, taken out", { mod.verdict({ service = "enchant", item = "weapon:agility:" }), BFFEnchantCharDB.recipes[23800] == nil }, { "unknown", true })
	BFFEnchantCharDB.others[27837], BFFEnchantCharDB.others[23800] = nil, nil
	-- somebody else's linked book, and the moment the window changes hands: nothing is read
	do
		local before = #E.known()
		C.GetRecipeInfo = function(id) return { name = id == 27837 and "Enchant 2H Weapon - Agility" or id == 23800 and "Enchant Weapon - Agility" or (info(id) or {}).name, learned = true } end
		C.IsTradeSkillLinked = function() return true, "Other" end
		eq("scan: a linked book is not ours", { E.Scan(), BFFEnchantCharDB.recipes[27837] == nil }, { 0, true })
		C.IsTradeSkillLinked = nil
		E.BookSwapping(true)
		eq("scan: not while the window changes hands", { E.Scan(), BFFEnchantCharDB.recipes[27837] == nil }, { 0, true })
		E.BookSwapping(false)
		eq("scan: the book is as it was", #E.known(), before)
	end
	C.GetAllRecipeIDs, C.GetRecipeInfo, C.GetRecipeDescription = ids, info, desc
	BFFEnchantCharDB.others[1248757] = nil
end
eq("module: usable once read", mod.usable(), true)

local function ask(msg, opts)
	opts = opts or {}
	for k, v in pairs(mod.parseOpts()) do opts[k] = v end
	local r = P.parse(msg, opts)
	local l = r and r.lines[1]
	if l then l.state = mod.verdict(l) end
	return l
end
local l = ask("WTB crusader")
eq("module: line", { l.item, l.state }, { "weapon:crusader:", "ready" })
eq("module: describe", { mod.describe(l, "en"), mod.describe(l, "fr") }, { "weapon Crusader", "arme Croisé" })
eq("module: short", select(2, mod.short(l, "en")), "Weapon Crusader")
eq("module: short of a guess", select(2, mod.short(ask("LF enchanter 4% speed boots"), "en")), "Boots minor run speed ?")
eq("module: describe with number", mod.describe(ask("cherche enchanteur +9 force brassards"), "fr"), "brassards +9 force")
eq("module: not in the book", ask("LF enchanter +4 stats chest").state, "unknown")
eq("module: enchanter only", ask("LF enchanter").state, "ready")
eq("module: offer", { mod.offer("en"), mod.offer("fr") },
	{ "enchants (your mats, tips welcome)", "enchantements (vos compos, pourboire bienvenu)" })

-- our own materials: the bags decide
prices.enchant = { mode = "own_mats", amount = 10000 }
eq("module: own mats, none in bags", ask("WTB crusader").state, "materials")
eq("module: customer says my mats", ask("WTB crusader my mats").state, "ready")
bags[14344], bags[12811] = 4, 2
eq("module: own mats, in bags", ask("WTB crusader").state, "ready")
prices.enchant = { mode = "mats_tip" }
bags = {}
eq("module: customer wants our mats, none in bags", ask("WTB crusader your mats").state, "materials")

-- a ticket: trade first, never a cast
local t = { key = "anna", short = "Anna", lines = { ask("WTB crusader") } }
local a = mod.step(t)
eq("step: trade", { a.kind, a.spell, a.text }, { "trade", nil, "Open trade with Anna  -  weapon Crusader" })
eq("step: nothing for a mage ticket", mod.step({ key = "bob", short = "Bob", lines = { { service = "water", module = "mage", state = "ready" } } }), nil)
TradeFrame = { IsShown = function() return true end }
eq("step: trade already open", mod.step(t).kind, "idle")
E.OnTradeShow()
E.OnCast("player", "cast-1", 20034)
E.OnCast("target", "cast-2", 20010)
mod.onTradeGiven(t, {})
eq("trade done: the enchant cast is served", t.lines[1].done, true)
TradeFrame = nil
eq("step: nothing left", mod.step(t), nil)
local t2 = { key = "carl", short = "Carl", lines = { ask("LF enchanter 4% speed boots") } }
mod.onTradeGiven(t2, {})
eq("trade done without a cast: still open", t2.lines[1].done, nil)
E.OnTradeShow()
E.OnCast("player", "cast-3", 20010) -- they wanted something else than our guess
mod.onTradeGiven(t2, {})
eq("trade done: another enchant than guessed", { t2.lines[1].done, t2.lines[1].item, t2.lines[1].guess },
	{ true, "bracer:strength:superior", nil })

-- the picker API
local found = mod.Search("9 str bracer", 5)
eq("api: search", { #found, found[1].key, found[1].name, found[1].slot, found[1].label, #found[1].reagents, found[1].description },
	{ 1, "bracer:strength:superior", "Enchant Bracer - Superior Strength", "bracer", "Bracer +9 strength", 2,
		"Permanently enchant bracers to increase Strength by 9." })
eq("api: search by description", mod.Search("movement")[1].key, "boots:speed:minor")
local all, order = mod.All()
eq("api: all, by slot", { #all, all[1].slot, all[2].slot, all[3].slot, order[1] }, { 3, "weapon", "bracer", "boots", "weapon" })
eq("api: line", mod.Line("weapon:crusader:", "customer"),
	{ service = "enchant", item = "weapon:crusader:", module = "enchanting", mats = "customer", slot = "weapon", state = "ready" })
eq("api: line we cannot do", mod.Line("chest:stats:greater").state, "unknown")
eq("tokens", mod.tokens("fr", t2).enchants, "3")
eq("page status", mod.pageStatus(), "3 enchants read from your Enchanting book.")

-- learning a recipe with the book closed
if E.Learned then
	local before = #E.known()
	local oldName = C_Spell and C_Spell.GetSpellName
	GetSpellInfo = function(id) if id == 777001 then return "Enchant Gloves - Greater Agility" end end
	if C_Spell then C_Spell.GetSpellName = function(id) if id == 777001 then return "Enchant Gloves - Greater Agility" end return oldName and oldName(id) end end
	-- only on the game's own word: an event about a recipe it does not call learned adds nothing
	local realInfo = C_TradeSkillUI.GetRecipeInfo
	C_TradeSkillUI.GetRecipeInfo = function(id) if id == 777001 then return { name = "Enchant Gloves - Greater Agility", learned = false } end return realInfo(id) end
	E.Learned(777001)
	eq("a recipe the game does not call learned is not added", #E.known(), before)
	C_TradeSkillUI.GetRecipeInfo = function(id) if id == 777001 then return { name = "Enchant Gloves - Greater Agility", learned = true } end return realInfo(id) end
	E.Learned(777001)
	eq("new recipe is sold at once", #E.known(), before + 1)
	C_TradeSkillUI.GetRecipeInfo = realInfo
end

-- several enchants in one message, and linked enchants
eq("two with a plus", read("LF enchanter crusader + 7 str bracer"), "Weapon - Crusader + Bracer - Greater Strength (en)")
eq("two, slot first", read("LF enchanter bracer 7 str chest 4 stats"), "Bracer - Greater Strength + Chest - Greater Stats (en)")
eq("two, number first", read("WTB enchants 7 str bracer 4 stats chest"), "Bracer - Greater Strength + Chest - Greater Stats (en)")
eq("number goes with what follows", read("LF enchanter crusader 15 agi"), "Weapon - Crusader + Weapon - Agility (en)")
eq("slot carries over", read("need enchanter: boots minor speed and stam"), "Boots - Minor Speed + Boots - Greater Stamina (en)")
-- a number before an enchant that has no number is how many they want
eq("two of an enchant without a number", read("hey can i get 2 fiery", { direct = true }), read("fiery weapon", { direct = true }))
eq("two crusaders", read("LF enchanter need 2 crusader"), "Weapon - Crusader (en)")
eq("a number that is a strength stays one", read("LF enchanter 2h weapon 9 dmg"), "2H Weapon - Superior Impact (en)")
eq("one is still one", read("LF enchanter 2h weapon 9 dmg"), "2H Weapon - Superior Impact (en)")
eq("links", read("LF enchanter |cff71d5ff|Henchant:20034|h[Enchant Weapon - Crusader]|h|r and |cff71d5ff|Henchant:13939|h[Enchant Bracer - Greater Strength]|h|r"),
	"Weapon - Crusader + Bracer - Greater Strength (en)")
eq("link and words", read("LF enchanter |cff71d5ff|Henchant:20034|h[Enchant Weapon - Crusader]|h|r + 4 stats chest"), "Weapon - Crusader + Chest - Greater Stats (en)")

-- ---------------------------------------------------------------------------------------------
-- Part 3: matching polish, linked formulas, towns (pure), then the sums and buttons of Mats.lua / Bar.lua.
eq("OH is a weapon", read("LF enchanter crusader OH"), "Weapon - Crusader (en)")
eq("off hand is a weapon", read("LF enchanter 15 agi off hand"), "Weapon - Agility (en)")
eq("offhand is a weapon", read("LF enchanter 15 agi offhand"), "Weapon - Agility (en)")
eq("gr is greater", read("LF enchanter gr str bracer"), "Bracer - Greater Strength (en)")
eq("gtr is greater", read("LF enchanter gtr stam bracer"), "Bracer - Greater Stamina (en)")
eq("sup is superior", read("LF ench sup striking wep"), "Weapon - Superior Striking (en)")
eq("min is minor", read("LF enchanter min stam bracer"), "Bracer - Minor Stamina (en)")
eq("sup as a greeting is not a tier", read("sup, LF enchanter 7 str bracer"), "Bracer - Greater Strength (en)")
eq("5 min is not minor", read("LF enchanter 7 str bracer, back in 5 min"), "Bracer - Greater Strength (en)")
eq("typo: enchnater crusder", read("LF enchnater crusder"), "Weapon - Crusader (en)")
eq("typo: crusador", read("WTB crusador"), "Weapon - Crusader (en)")
eq("typo: strenght", read("LF enchanter 7 strenght bracer"), "Bracer - Greater Strength (en)")
local FORMULA = "|cffffffff|Hitem:16252:0:0:0:0:0:0:0|h[Formula: Enchant Weapon - Crusader]|h|r"
eq("linked formula with an enchanter word", read("any enchanter with " .. FORMULA .. " ?"), "Weapon - Crusader (en)")
eq("linked formula in a whisper", read(FORMULA, { direct = true }), "Weapon - Crusader (en)")
eq("linked formula wanted itself", read("WTB " .. FORMULA), "-")
eq("linked formula for sale", read("WTS " .. FORMULA), "-")
eq("linked formula and words", read("LF enchanter " .. FORMULA .. " + 7 str bracer"), "Weapon - Crusader + Bracer - Greater Strength (en)")

core.AddStrings = core.AddStrings or function() end
core.On, core.Listen = core.On or function() end, core.Listen or function() end
load("BFF/Core/Where.lua", "BFF", core) -- where a customer is: the core's, for every service
local function away(msg, zone)
	local named, here = core.Where.TownsIn(T.normalize(msg)), core.Where.PlaceOfName(zone)
	return named ~= nil and here ~= nil and not named[here]
end
eq("town: IF from Stormwind", away("LF enchanter in IF", "Stormwind City"), true)
eq("town: IF from Ironforge", away("LF enchanter in IF", "Ironforge"), false)
eq("town: last word", away("LF enchanter crusader SW", "Ironforge"), true)
eq("town: 'if' the word", away("what if i need an enchanter", "Stormwind City"), false)
eq("town: French", away("cherche enchanteur à Forgefer", "Hurlevent"), true)
eq("town: French, there", away("cherche enchanteur à Hurlevent", "Hurlevent"), false)
eq("town: a portal's destination is not where they are", away("LF enchanter and port to IF", "Stormwind City"), false)
eq("town: none named", away("LF enchanter crusader", "Stormwind City"), false)
eq("town: from the wild", away("LF enchanter in orgrimmar", "Tanaris"), true)
eq("town: zone unknown", away("LF enchanter in IF", nil), false)
local function parsed(msg, opts)
	opts.enchants = opts.enchants or known
	local r = P.parse(msg, opts)
	return r and r.lines[1] or {}
end

-- ---- the module's sums
for _, f in ipairs({ "Mats", "Views", "Bar" }) do load("BFF_Enchanting/" .. f .. ".lua", "BFF_Enchanting", E) end
local said = {}
core.Whisper = function(name, text) said[#said + 1] = "w:" .. name .. ":" .. text end
core.GroupSay = function(text) said[#said + 1] = "p:" .. text end
core.FirstName = function(n) return n end
core.KeyOf = function(n) return n and n:lower() end
core.IsMe = function() return false end
local grouped = {}
core.Group = { UnitFor = function(key) return grouped[key] end, Invite = function(name) said[#said + 1] = "i:" .. name return true end,
	InviteClicked = function(name) said[#said + 1] = "i:" .. name return true end }
prices.enchant = { mode = "mats_tip" }
bags = {}
local function lines(...)
	local out = {}
	for i, key in ipairs({ ... }) do out[i] = mod.Line(key) end
	return out
end
local CRUS, BRACER, BOOTS = "weapon:crusader:", "bracer:strength:superior", "boots:speed:minor"

-- 1. material maths per order
local windowItems = {}
GetTradeTargetItemLink = function(i) return windowItems[i] and ("|Hitem:" .. windowItems[i][1] .. "::|h[x]|h") or nil end
GetTradeTargetItemInfo = function(i) if windowItems[i] then return "x", "icon", windowItems[i][2] end end
local t3 = { key = "dora", name = "Dora", short = "Dora", lang = "en", lines = lines(CRUS, BRACER) }
core.Trade = { Current = function() return { ticket = t3 } end }
eq("mats: all to bring", E.AskLine(t3, "en"), "mats to bring: 6x Large Brilliant Shard 2x Righteous Orb 6x Illusion Dust")
eq("mats: in French", E.AskLine(t3, "fr"), "compos à apporter : 6x Large Brilliant Shard 2x Righteous Orb 6x Illusion Dust")
E.OnTradeShow()
windowItems = { { 14344, 4 }, { 9999, 1 } }
E.OnTradeItems()
local m = E.OrderMats(t3)
eq("mats: the trade window counts", { m.lines[t3.lines[1]].short[1].id, #m.lines[t3.lines[1]].short, E.MatsText(m.short) },
	{ 12811, 1, "2 Righteous Orb, 6 Illusion Dust, 2 Large Brilliant Shard" })
E.OnTradeItems(true)
windowItems = {}
E.OnTradeItems()
mod.onTradeGiven(t3, {})
eq("mats: received in the trade, only what the order uses", { t3.matsGot[14344], t3.matsGot[9999] }, { 4, nil })
eq("mats: only what is still short", E.AskLine(t3, "en"), "still missing: 2x Righteous Orb 6x Illusion Dust 2x Large Brilliant Shard")
-- the same list goes to their Shopper's BFF as a hidden addon message (core ShopList.lua)
local shop = {}
core.Secret = core.Secret or function() return false end
C_ChatInfo = { SendAddonMessage = function(prefix, text, kind, target) shop[#shop + 1] = { prefix = prefix, text = text, kind = kind, target = target } end }
load("BFF/Core/ShopList.lua", "BFF", core)
eq("mats: asked by whisper when not in the group", { select(2, E.AskMats(t3)), said[#said] },
	{ "whisper", "w:Dora:still missing: 2x Righteous Orb 6x Illusion Dust 2x Large Brilliant Shard" })
eq("shopping list: sent with it, to them", { #shop, shop[1].prefix, shop[1].kind, shop[1].target }, { 1, "BFFShop", "WHISPER", "Dora" })
eq("shopping list: the same items and amounts", shop[1].text:match(";([%d:,]+)$"), "12811:2,16204:6,14344:2")
eq("shopping list: names the recipes", shop[1].text:match("^L1;([%d,]*);") ~= "", true)
grouped.dora = "party1"
eq("mats: asked in party chat when in the group", { select(2, E.AskMats(t3)), said[#said] },
	{ "party", "p:still missing: 2x Righteous Orb 6x Illusion Dust 2x Large Brilliant Shard" })
t3.matsGot = { [14344] = 6, [12811] = 2, [16204] = 6 }
local before = #said
eq("mats: nothing short, nothing sent", { E.AskMats(t3), #said }, { nil, before })
-- the two send icons of the conversation window
do
	local sends = mod.chatSends("Dora", t3)
	eq("chat: a book icon and a materials icon", { #sends, sends[1].off, sends[2].off }, { 2, nil, false })
	sends[2].run()
	eq("chat: nothing short, the whole list is sent (party, they are in the group)", said[#said],
		"p:mats: 6x Large Brilliant Shard 2x Righteous Orb 6x Illusion Dust")
	eq("shopping list: the send icon sends it too", shop[#shop].text:match(";([%d:,]+)$"), "14344:6,12811:2,16204:6")
	t3.matsGot = { [14344] = 4 }
	sends[2].run()
	eq("chat: part arrived, only what is missing", said[#said], "p:still missing: 2x Righteous Orb 6x Illusion Dust 2x Large Brilliant Shard")
	t3.matsGot = { [14344] = 6, [12811] = 2, [16204] = 6 }
	grouped.dora = nil
	sends[1].run()
	eq("chat: the book goes by whisper when they are not in the group", said[#said]:sub(1, 7), "w:Dora:")
	grouped.dora = "party1"
	-- one enchant only, from the right-click list
	local menu = sends[2].menu()
	eq("chat: the list names all and each enchant", { #menu, menu[1].text, menu[2].text, menu[3].text },
		{ 3, "All of it (2)", "Weapon Crusader", "Bracer +9 strength" })
	menu[2].pick()
	eq("chat: one enchant, all it takes", said[#said], "p:mats for weapon Crusader: 4x Large Brilliant Shard 2x Righteous Orb")
	eq("shopping list: one enchant, its recipe and its materials", { shop[#shop].text:match("^L1;(%d+);"), shop[#shop].text:match(";([%d:,]+)$") },
		{ "20034", "14344:4,12811:2" })
	t3.matsGot = { [14344] = 3 }
	menu[2].pick()
	eq("chat: one enchant, what is still missing for it", said[#said], "p:still missing for weapon Crusader: 1x Large Brilliant Shard 2x Righteous Orb")
	t3.matsGot = { [14344] = 6, [12811] = 2, [16204] = 6 }
	local one = mod.chatSends("Dora", { key = "dora", name = "Dora", short = "Dora", lang = "en", lines = lines(CRUS) })
	eq("chat: a single enchant has no list", one[2].menu, nil)
	local none = mod.chatSends("Zoe", nil)
	local n = #said
	eq("chat: no order, the materials icon is off", none[2].off, true)
	none[2].run()
	eq("chat: and sends nothing", #said, n)
end
E.OnTradeShow()
E.OnCast("player", "cast-9", 20034)
mod.onTradeGiven(t3, {})
eq("mats: a cast uses them up", { t3.lines[1].done, t3.matsGot[14344], t3.matsGot[12811], t3.matsGot[16204] }, { true, 2, nil, 6 })
-- one enchant ordered and the materials for two handed over: the enchant is on the order twice
do
	core.Lang = core.Lang or function() return "en" end
	local Extra = core.Mats.Extra
	local t9 = { key = "mo", name = "Mo", short = "Mo", lang = "en", lines = { mod.Line(CRUS, "customer") } }
	local added = Extra(t9, { [14344] = 8, [12811] = 4 })
	eq("more: two sets for one Crusader, it is on the order twice", { #added, added[1] and added[1].n, #t9.lines, t9.lines[2].item,
		t9.lines[2].more, t9.lines[2].mats, t9.lines[1].more }, { 1, 1, 2, CRUS, true, "customer", nil })
	eq("more: the seller is told", printed[#printed], "Mo handed over the materials for more: 2 x weapon Crusader on their order now. A tip? Remove it in their window.")
	t9.matsGot = { [14344] = 8, [12811] = 4 }
	eq("more: the same materials looked at again add nothing", { #Extra(t9, {}), #t9.lines }, { 0, 2 })
	local t10 = { key = "mo", name = "Mo", short = "Mo", lang = "en", lines = { mod.Line(CRUS, "customer") } }
	eq("more: not a whole second set, nothing added", { #Extra(t10, { [14344] = 8, [12811] = 3 }), #t10.lines }, { 0, 1 })
	eq("more: at most three more", { Extra(t10, { [14344] = 40, [12811] = 20 })[1].n, #t10.lines }, { 3, 4 })
	local t11 = { key = "lu", name = "Lu", short = "Lu", lang = "en", lines = { mod.Line(BOOTS, "customer") } }
	eq("more: one material, a heap of it is a tip", { #Extra(t11, { [14344] = 5 }), #t11.lines }, { 0, 1 })
	eq("more: one material, exactly twice is two", { #Extra(t11, { [14344] = 2 }), #t11.lines }, { 1, 2 })
	local t12 = { key = "ra", name = "Ra", short = "Ra", lang = "en", lines = { mod.Line(CRUS, "seller") } }
	eq("more: on our materials, what they hand over is no order", { #Extra(t12, { [14344] = 8, [12811] = 4 }), #t12.lines }, { 0, 1 })
	-- each cast closes one of them
	E.OnTradeShow()
	E.OnCast("player", "cast-11", 20034)
	mod.onTradeGiven(t9, {})
	eq("more: one cast closes one", { t9.lines[1].done, t9.lines[2].done }, { true, nil })
end
prices.enchant = { mode = "own_mats", amount = 0 }
bags[14344] = 5
local t6 = { key = "eve", name = "Eve", short = "Eve", lang = "en", lines = lines(CRUS, BOOTS) }
m = E.OrderMats(t6)
eq("mats: our bags are shared out over the lines", { #m.lines[t6.lines[1]].short, m.lines[t6.lines[1]].short[1].id,
	#m.lines[t6.lines[2]].short, #m.short }, { 1, 12811, 0, 0 })
prices.enchant = { mode = "mats_tip" }
bags = {}

-- for the core's materials, and the cost of our own materials for Earnings
local theirs = mod.matsFor(mod.Line(CRUS, "customer"))
eq("matsFor: their materials", { theirs.reagents, theirs.theirs, theirs.spell, theirs.say("en") },
	{ { { id = 14344, count = 4, name = "Large Brilliant Shard" }, { id = 12811, count = 2, name = "Righteous Orb" } }, true, 20034, "weapon Crusader" })
eq("matsFor: our materials, or no enchant named", { mod.matsFor(mod.Line(CRUS, "seller")).theirs, mod.matsFor({ service = "enchant" }) }, { false, nil })
local spent = {}
core.Customers = { Cost = function(copper, what) spent[#spent + 1] = what .. ":" .. copper end }
local t8 = { key = "ivy", short = "Ivy", lines = { mod.Line(BOOTS, "seller"), mod.Line(BOOTS, "customer") } }
E.OnTradeShow()
E.OnCast("player", "cast-10", 13890)
mod.onTradeGiven(t8, {})
eq("cost: unknown price, nothing booked", { t8.lines[1].done, #spent }, { true, 0 })
BFFEnchantCharDB.matPrice[14344] = 5000
t8.lines[1].done = nil
E.OnTradeShow()
E.OnCast("player", "cast-11", 13890)
mod.onTradeGiven(t8, {})
eq("cost: our materials are booked", spent, { "materials:5000" })
E.OnTradeShow()
E.OnCast("player", "cast-12", 13890)
mod.onTradeGiven(t8, {})
eq("cost: their materials cost us nothing", { t8.lines[2].done, #spent }, { true, 1 })
BFFEnchantCharDB.matPrice[14344] = nil
core.Customers = nil

-- 2. partial answers
local t4 = { key = "finn", name = "Finn", short = "Finn", lang = "en", lines = lines(CRUS, "chest:stats:greater", BOOTS) }
eq("partial: en", mod.partial(t4, "en"), "I can do the weapon Crusader and the boots minor run speed, not the chest +4 all stats")
eq("partial: fr", mod.partial(t4, "fr"), "je peux faire arme Croisé et bottes vitesse de déplacement mineur, pas plastron +4 toutes caractéristiques")
eq("partial: all possible", mod.partial(t3, "en"), nil)
-- a real whisper nobody answered (2026-12-14): 8% asked, 4% in the book
local t4b = { key = "gus", name = "Gus", short = "Gus", lang = "en", lines = lines(CRUS, BRACER) }
t4b.lines[2].guess, t4b.lines[2].amount = true, 7
eq("partial: another number than ours is said", { mod.partial(t4b, "en"), mod.partial(t4b, "fr") },
	{ "I can do the weapon Crusader, not the bracer +7 strength (I have bracer +9 strength)", "je peux faire arme Croisé, pas brassards +7 force (j'ai brassards +9 force)" })
t4b.lines[2].amount = nil
eq("partial: a guess with no number is not promised either way", mod.partial(t4b, "en"), nil)
eq("partial: token", { mod.tokens("en", t4).partial, mod.tokens("en", t3).partial }, { mod.partial(t4, "en"), "" })

-- 6. material prices
local crus = E.recipeOf(CRUS)
eq("cost: unknown without prices", E.Cost(crus), nil)
E.SetPrice(14344, 5000)
E.SetPrice(12811, 100000)
eq("cost: typed prices", E.Cost(crus), 220000)
eq("cost: per order, on our materials", E.OrderMats({ lines = { mod.Line(CRUS, "seller") } }).cost, 220000)
local ah = { [14344] = 4000 }
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id) assert(caller == "BFF_Enchanting") return ah[id] end } } }
eq("cost: Auctionator first, typed for what it does not know", { E.HasAuctionator(), E.Cost(crus), select(2, E.PriceOf(14344)),
	select(2, E.PriceOf(12811)) }, { true, 216000, "ah", "typed" })
Auctionator.API.v1.GetAuctionPriceByItemID = function() error("another version") end
eq("cost: a broken Auctionator changes nothing", E.Cost(crus), 220000)
Auctionator = nil
for id = 1, 120 do E.SetPrice(900000 + id, 1) end
local nPrices = 0
for _ in pairs(BFFEnchantCharDB.matPrice) do nPrices = nPrices + 1 end
eq("cost: typed prices are bounded, the book's own kept", { nPrices <= 80, BFFEnchantCharDB.matPrice[14344], BFFEnchantCharDB.matPrice[12811] },
	{ true, 5000, 100000 })
eq("price: our materials at cost", mod.priceOf(mod.Line(CRUS, "seller")), { mode = "fixed", amount = 220000, placed = true })
BFFEnchantCharDB.opt.ownFee = 5000
eq("price: our materials at cost plus fee", mod.priceOf(mod.Line(CRUS, "seller")).amount, 225000)
eq("price: their materials unchanged", mod.priceOf(mod.Line(CRUS, "customer")), nil)

-- 7. two offers at once
local t5 = { key = "gil", name = "Gil", short = "Gil", lang = "en", lines = lines(CRUS) }
eq("both ways: off by default", { mod.bothWays(t5, "en"), mod.tokens("en", t5).price }, { nil, nil })
BFFEnchantCharDB.opt.twoOffers = true
local both = "your mats, tips welcome. my mats: " .. core.Pricing.money(225000, "en")
eq("both ways: en", mod.bothWays(t5, "en"), both)
eq("both ways: fr", mod.bothWays(t5, "fr"), "vos compos, pourboire bienvenu. mes compos: " .. core.Pricing.money(225000, "fr"))
eq("both ways: tokens", { mod.tokens("en", t5).price, mod.tokens("en", t5).bothways }, { both, both })
BFFEnchantCharDB.fee[CRUS] = 10000
eq("both ways: with a fee on their materials", mod.bothWays(t5, "en"),
	"your mats + " .. core.Pricing.money(10000, "en") .. ". my mats: " .. core.Pricing.money(225000, "en"))
BFFEnchantCharDB.fee[CRUS] = nil
eq("both ways: they said whose materials", mod.bothWays({ lines = { mod.Line(CRUS, "customer") } }, "en"), nil)
eq("both ways: a cost is missing", mod.bothWays({ lines = lines(BRACER) }, "en"), nil)
BFFEnchantCharDB.opt.twoOffers, BFFEnchantCharDB.opt.ownFee = nil, nil

-- 8. shopping list
eq("shopping: empty", #E.Shopping(), 0)
E.Want(CRUS, 2)
E.Want(BOOTS, 1)
bags[14344] = 3
local buy, total, wanted = E.Shopping()
eq("shopping: needs minus bags", { #buy, buy[1].name, buy[1].need, buy[1].have, buy[1].buy, buy[2].name, buy[2].buy, total, wanted },
	{ 2, "Large Brilliant Shard", 9, 3, 6, "Righteous Orb", 4, 6 * 5000 + 4 * 100000, 3 })
eq("shopping: no auction house", E.SearchAH({ "Righteous Orb" }), nil)
local searched
AuctionHouseFrame = { IsShown = function() return true end }
Auctionator = { API = { v1 = { MultiSearchExact = function(caller, names) searched = caller .. ":" .. table.concat(names, "+") end } } }
eq("shopping: Auctionator search", { E.SearchAH({ "Large Brilliant Shard", "Righteous Orb" }), searched },
	{ "auctionator", "BFF_Enchanting:Large Brilliant Shard+Righteous Orb" })
Auctionator, AuctionHouseFrame = nil, nil
local typedBox
AuctionFrame = { IsShown = function() return true end }
BrowseName = { SetText = function(_, text) typedBox = text end }
eq("shopping: the browse box without Auctionator", { E.SearchAH({ "Righteous Orb" }), typedBox }, { "browse", "Righteous Orb" })
AuctionFrame, BrowseName = nil, nil
E.Want(CRUS, 0)
E.Want(BOOTS, 0)
eq("shopping: wants cleared", { #E.Shopping(), next(BFFEnchantCharDB.want) }, { 0, nil })
bags = {}

-- 4. the book link
eq("book: no link in this client", { E.BookLink(), E.LinkBook() }, { nil, false })
C_TradeSkillUI.GetTradeSkillListLink = function() return "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r" end
eq("book: link", E.BookLink(), "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r")
C_TradeSkillUI.GetTradeSkillListLink = nil
eq("book: kept with the window closed", E.BookLink(), "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r")
E.SendBook("Zed")
eq("book: sent in a whisper", said[#said], "w:Zed:my enchants: |cffffd000|Htrade:333:300:300|h[Enchanting]|h|r")

-- 11. advertise only what can be cast now
BFFEnchantCharDB.star[BOOTS] = true
eq("cast now: off, the advert is as before", { mod.offer("en"), mod.tokens("en").featured }, { "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r (your mats, tips welcome)", "[Enchant Boots - Minor Speed]" })
BFFEnchantCharDB.opt.linkBook = false
eq("book link switched off: the plain word", mod.offer("en"), "enchants (your mats, tips welcome)")
BFFEnchantCharDB.opt.linkBook = nil
eq("{book} token", mod.tokens("en").book, "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r")
BFFEnchantCharDB.opt.castNow = true
eq("cast now: no materials, nothing advertised", { mod.offer("en"), mod.tokens("en").featured }, { "", "" })
bags[14344] = 1
eq("cast now: materials for one", { mod.offer("en"), mod.tokens("en").featured }, { "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r (your mats, tips welcome)", "[Enchant Boots - Minor Speed]" })
BFFEnchantCharDB.opt.castNow = nil
bags = {}

-- 5. only starred enchants invite on their own
local function public(msg, opts)
	opts = opts or {}
	for k, v in pairs(mod.parseOpts()) do opts[k] = v end
	local l = P.parse(msg, opts).lines[1]
	l.state = mod.verdict(l)
	return l
end
eq("star only: off", { public("LF enchanter 9 str bracer").state, public("LF enchanter 9 str bracer").manual }, { "ready", nil })
BFFEnchantCharDB.opt.starOnly = true
local held = public("LF enchanter 9 str bracer")
eq("star only: without a star it is only listed", { held.state, held.noAuto, held.manual }, { "ready", true, true })
eq("star only: a starred one invites", public("LF enchanter minor speed boots").noAuto, nil)
eq("star only: a whisper is answered", public("can you enchant 9 str bracer?", { direct = true }).noAuto, nil)
core.Signal("CUSTOMER_ACCEPTED", { lines = { held } })
eq("star only: accepted by hand, it is an order", { held.state, held.noAuto }, { "ready", nil })
BFFEnchantCharDB.opt.starOnly = nil
BFFEnchantCharDB.star[BOOTS] = nil

-- 3. the fast-enchant bar: what it lists, in which order
local EQUIPLOC = { ["item:1"] = "INVTYPE_WRIST", ["item:2"] = "INVTYPE_2HWEAPON", ["item:3"] = "INVTYPE_TRINKET" }
C_Item = { GetItemInfoInstant = function(link) return 1, "Armor", "Misc", EQUIPLOC[link:match("item:%d+")] end }
eq("bar: slot of an item", { E.SlotOfItem("|Hitem:1::|h[Bracers]|h"), E.SlotOfItem("|Hitem:2::|h[Staff]|h"), E.SlotOfItem("|Hitem:3::|h[Trinket]|h"),
	E.SlotOfItem(nil) }, { "bracer", "2h", nil, nil })
local function barKeys(t, slot)
	local out = {}
	for i, it in ipairs(E.BarList(t, slot)) do out[i] = it.why .. " " .. it.recipe.key end
	return table.concat(out, " | ")
end
local t7 = { key = "hal", short = "Hal", lines = lines(CRUS) }
eq("bar: the order alone, no item yet", barKeys(t7, nil), "ordered " .. CRUS)
eq("bar: the order, then the item's slot", barKeys(t7, "bracer"), "ordered " .. CRUS .. " | slot " .. BRACER)
bags[16204], bags[14344] = 6, 2
eq("bar: materials in bags come first", barKeys({ lines = {} }, "bracer"), "can " .. BRACER)
eq("bar: a weapon enchant fits a two-hander", barKeys(nil, "2h"), "slot " .. CRUS)
eq("bar: nothing for no order and no item", barKeys(nil, nil), "")
windowItems = { [7] = { 1, 1 } }
eq("bar: the slot that is not traded", (E.TradeSlot()), "bracer")
-- 4. the button inside the trade: the enchant to do, for the item they put in the bottom slot
do
	local tt = { key = "ivo", short = "Ivo", lines = lines(CRUS, BRACER) }
	local function step() local a = mod.tradeStep(tt) return a and (a.kind .. " " .. (a.item or a.text)) or "-" end
	EQUIPLOC["item:4"], EQUIPLOC["item:5"] = "", "INVTYPE_WEAPONOFFHAND"
	E.OnTradeShow()
	windowItems, bags = {}, {}
	eq("trade: first trade, their materials still to come: nothing to cast yet", step(), "-")
	bags[14344], bags[12811] = 4, 2 -- the materials of the Crusader arrived in that trade
	local a = mod.tradeStep(tt)
	eq("trade: second trade, no item yet: the enchant is the next click", { a.kind, a.item, a.macro, a.text:find("once it is in the bottom slot", 1, true) ~= nil },
		{ "cast", CRUS, "/cast Enchant Weapon - Crusader", true })
	windowItems = { [7] = { 1, 1 } }
	eq("trade: their bracers: the bracer enchant", step(), "cast " .. BRACER)
	eq("trade: with the item there, no waiting words", mod.tradeStep(tt).text:find("once it", 1, true), nil)
	windowItems = { [7] = { 2, 1 } }
	eq("trade: a two-hander takes the weapon enchant", step(), "cast " .. CRUS)
	windowItems = { [7] = { 5, 1 } }
	eq("trade: an off-hand weapon too", step(), "cast " .. CRUS)
	windowItems = { [7] = { 3, 1 } }
	eq("trade: a trinket fits nothing they ordered: said, not guessed", step(),
		"idle Their other item fits nothing they ordered (weapon Crusader, bracer +9 strength): pick an enchant on the bar beside the trade.")
	windowItems = { [7] = { 4, 1 } }
	eq("trade: a lockbox is not ours to answer", step(), "-")
	windowItems = { [7] = { 9, 1 } }
	eq("trade: an item the game has not described yet: their first enchant", step(), "cast " .. CRUS)
	windowItems = { [7] = { 1, 1 } }
	E.OnCast("player", nil, 20010)
	eq("trade: cast: accept the trade (one item per trade)", step(), "idle Enchanted: now accept the trade with Ivo")
	tt.lines[2].done = true -- the trade completed
	E.OnTradeShow()
	windowItems = {}
	eq("trade: the next trade: the next enchant at once", step(), "cast " .. CRUS)
	bags = {}
	eq("trade: without its materials: nothing to cast yet", step(), "-")
	tt.lines[1].done = true
	eq("trade: all done: nothing", step(), "-")
	EQUIPLOC["item:4"], EQUIPLOC["item:5"] = nil, nil
end
windowItems, bags = {}, {}
eq("bar: no trade window, nothing shown", E.BarRefresh(), false)

-- 10. the right-click menu of a player
local hooks, entries = {}, {}
Menu = { ModifyMenu = function(tag, fn) hooks[tag] = fn end }
E.HookMenus()
local root = { CreateDivider = function() end, CreateButton = function(_, text, fn) entries[#entries + 1] = { text, fn } end }
hooks.MENU_UNIT_FRIEND(nil, root, { name = "Zed" })
eq("menu: five entries on a player name", { #entries, entries[1][1], entries[2][1], entries[3][1], entries[4][1], entries[5][1],
	hooks.MENU_UNIT_PLAYER ~= nil, hooks.MENU_UNIT_PARTY ~= nil, hooks.MENU_UNIT_TARGET ~= nil },
	{ 5, "BFF: start order", "BFF: invite", "BFF: send my book", "BFF: ignore", "BFF: open chat", true, true, true })
do -- the portrait of your target, of a group member: their conversation window
	local opened
	BFF.ChatWindows = BFF.ChatWindows or {}
	local real = BFF.ChatWindows.Open
	BFF.ChatWindows.Open = function(name) opened = name end
	entries[5][2]()
	eq("menu: open chat", opened, "Zed")
	BFF.ChatWindows.Open = real
end
entries[3][2]()
eq("menu: send my book", said[#said], "w:Zed:my enchants: |cffffd000|Htrade:333:300:300|h[Enchanting]|h|r")
entries[2][2]()
eq("menu: invite", said[#said], "i:Zed")
local picked
core.Picker = { Open = function(name) picked = name end }
entries[1][2]()
eq("menu: start order", picked, "Zed")
core.db.ignore = {}
entries[4][2]()
eq("menu: ignore", core.db.ignore.zed, true)
local n = #entries
hooks.MENU_UNIT_FRIEND(nil, root, {})
hooks.MENU_UNIT_FRIEND(nil, nil, { name = "Zed" })
eq("menu: no name or a broken menu adds nothing and throws nothing", #entries, n)
Menu = nil

-- ---- the frames, against a widget that takes any call: the bar, the own-gear button, the two extra views
local named, combat = {}, false
local function widget(name)
	local w = { scripts = {}, attrs = {} }
	if name then named[name] = w end
	return setmetatable(w, { __index = function(_, k)
		if k == "SetScript" then return function(self, n, fn) self.scripts[n] = fn end end
		if k == "SetAttribute" then return function(self, n, v) assert(not combat, "attribute set in combat") self.attrs[n] = v end end
		if k == "IsShown" then return function(self) return rawget(self, "shown") or false end end
		if k == "Show" then return function(self) self.shown = true end end
		if k == "Hide" then return function(self) self.shown = false end end
		if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
		if k == "SetText" then return function(self, s) self.said = s end end
		if k == "CreateFontString" or k == "CreateTexture" then return function() return widget() end end
		if type(k) == "string" and k:match("^%u") then return function() end end
	end })
end
CreateFrame = function(_, name) return widget(name) end
UIParent, GameTooltip, TradeFrame = widget(), widget(), widget()
InCombatLockdown = function() return combat end
core.Coins = function(c) return tostring(c) .. "c" end
core.UI = { Section = function(_, _, y) return y - 24 end, Row = function() return widget() end, Refresh = function() end,
	MoneyBox = function() return widget() end, MoneyButton = function() return widget() end }
load("BFF_Enchanting/Views.lua", "BFF_Enchanting", E)
local viewPage = { views = {} }
E.Want(CRUS, 2)
eq("views: built and drawn", { pcall(function()
	E.BuildViews(widget(), viewPage)
	E.RefreshView("shop")
	E.RefreshView("prices")
end) }, { true })
eq("views: both there", { viewPage.views.shop ~= nil, viewPage.views.prices ~= nil }, { true, true })
E.Want(CRUS, 0)

core.Trade = { Current = function() return { ticket = t7 } end }
windowItems = { [7] = { 1, 1 } }
eq("bar: hidden while no trade is open", E.BarRefresh(), false)
TradeFrame.shown = true
eq("bar: shown with the trade", { E.BarRefresh(), named.BFFEnchantBar.shown, named.BFFEnchantBarButton1.attrs.type,
	named.BFFEnchantBarButton1.attrs.macrotext, named.BFFEnchantBarButton2.attrs.macrotext, named.BFFEnchantBarButton2.shown,
	named.BFFEnchantBarButton3.shown }, { true, true, "macro", "/cast Enchant Weapon - Crusader", "/cast Enchant Bracer - Superior Strength", true, false })
combat = true
TradeFrame.shown = false
E.OnTradeClosed()
eq("bar: nothing is touched in combat", { E.BarRefresh(), named.BFFEnchantBar.shown }, { false, true })
eq("own gear: not in combat", E.ArmSelfCast(E.recipeOf(BOOTS)), false)
combat = false
E.OnCalm()
eq("bar: put away once combat ends", named.BFFEnchantBar.shown, false)
eq("own gear: the button casts the enchant", { E.ArmSelfCast(E.recipeOf(BOOTS)), named.BFFEnchantSelf.shown,
	named.BFFEnchantSelfButton.attrs.macrotext }, { true, true, "/cast Enchant Boots - Minor Speed" })
local crafted = {}
C_TradeSkillUI.CraftRecipe = function(id) crafted[#crafted + 1] = id end
local selfButton = named.BFFEnchantSelfButton
-- without the materials nothing is crafted: what is missing is said instead (E.SayMissing, tested below)
local realMissing, told = E.SayMissing, 0
E.SayMissing = function() told = told + 1 end
selfButton.scripts.PostClick(selfButton, "LeftButton", false)
eq("cast: no materials, nothing crafted, the customer is told", { #crafted, told }, { 0, 1 })
E.SayMissing = realMissing
local realShort = E.missing
E.missing = function() return {} end
selfButton.scripts.PostClick(selfButton, "LeftButton", true)
eq("cast: nothing on the way down", #crafted, 0)
SpellIsTargeting = function() return true end
selfButton.scripts.PostClick(selfButton, "LeftButton", false)
eq("cast: the macro worked, the recipe is not asked twice", #crafted, 0)
SpellIsTargeting = function() return false end
selfButton.scripts.PostClick(selfButton, "LeftButton", false)
eq("cast: the macro did nothing, the recipe is asked by ID", crafted, { 13890 })
-- the Forever client: with the book closed the macro does nothing and the enchant is asked for by ID
local enchanted = {}
C_TradeSkillUI.CraftEnchant = function(id, n) enchanted[#enchanted + 1] = { id, n } end
selfButton.scripts.PostClick(selfButton, "LeftButton", false)
eq("cast: book closed, CraftEnchant is used and CraftRecipe is left alone", { enchanted, #crafted }, { { { 13890, 1 } }, 1 })
C_TradeSkillUI.CraftEnchant = function() error("refused") end
selfButton.scripts.PostClick(selfButton, "LeftButton", false)
eq("cast: CraftEnchant refused, the recipe is asked the old way", #crafted, 2)
C_TradeSkillUI.CraftEnchant = nil
CreateFrame, TradeFrame, windowItems = nil, nil, {}
E.missing = realShort

-- ---- a piece no enchanter works on, misspellings, and enchants that come in several strengths
eq("necklace: +5 str on a neck is not +5 str on bracers", read("WTB Enchants : Crusader / +5 STR Neck"),
	"Weapon - Crusader + !neck:strength: (en)")
eq("necklace: ours when we know it", read("WTB +5 str neck enchant", { enchants = E.recipes({ "Enchant Necklace - Strength",
	"Enchant Bracer - Strength" }) }), "Necklace - Strength (en)")
eq("off-hand: its own enchants", read("LF enchanter 9 int offhand", { enchants = E.recipes({ "Enchant Off-Hand - Superior Intellect",
	"Enchant Weapon - Mighty Intellect" }) }), "Off-Hand - Superior Intellect (en)")
eq("forever: grand crusader is not crusader", read("WTB grand crusader"), "!weapon:grandcrusader: (en)")
eq("forever: named enchants", read("LF enchanter lotus claw gloves and living stats chest", { enchants = E.recipes({
	"Enchant Gloves - Lotus Claw", "Enchant Chest - Living Stats", "Enchant Chest - Stats" }) }), "Gloves - Lotus Claw + Chest - Living Stats (en)")
eq("forever: every catalog entry has its spell", #E.CATALOG, 179)
eq("a clear ask we do not have: boots speed is not minor speed", read("WTB enchant boots - speed"), "!boots:speed: (en)")
eq("a clear ask we do not have: minor speed still ours", read("LF enchanter minor speed boots"), "Boots - Minor Speed (en)")
eq("a clear ask we have", read("LF enchanter boots speed", { enchants = E.recipes({ "Enchant Boots - Speed",
	"Enchant Boots - Minor Speed" }) }), "Boots - Speed (en)")
eq("a clear ask we do not have: chest absorption", read("LF enchanter chest absorption", { enchants = E.recipes({
	"Enchant Chest - Minor Absorption" }) }), "!chest:absorption: (en)")
eq("other slot: alone", read("WTB +5 str ring enchant"), "~!other:strength:+5 (en)")
eq("other slot: a ring", read("LF enchanter 4 stats ring"), "~!other:stats:+4 (en)")
eq("other slot: the same number on bracers still reads", read("WTB +5 str bracer enchant"), "Bracer - Strength (en)")
do
	local l = ask("WTB +5 str ring enchant")
	eq("other slot: nothing we can do", { l.item, l.state }, { "other:strength:+5", "unknown" })
	eq("other slot: described", mod.describe(l, "en"), "other item +5 strength")
	l = ask("WTB +5 str neck enchant")
	eq("necklace: not in our book, nobody invited", { l.item, l.state, mod.describe(l, "fr") },
		{ "neck:strength:", "unknown", "collier +5 force" })
end
eq("distance: one letter dropped", E.distance("strenth", "strength", 2), 1)
eq("distance: two letters dropped", E.distance("agily", "agility", 2), 2)
eq("distance: neighbours swapped", E.distance("glvoes", "gloves", 2), 1)
eq("misspelt effect: agily", read("NEED CLOAK AGILY ENCHANT"), "Cloak - Lesser Agility (en)")
eq("misspelt effect: strenth", read("LF enchanter 7 strenth bracer"), "Bracer - Greater Strength (en)")
eq("misspelt slot: braser", read("LF enchanter 7 str braser"), "Bracer - Greater Strength (en)")
eq("misspelt both", read("any enchanter? 7 strenght bracor"), "Bracer - Greater Strength (en)")
eq("misspelling: an ordinary line stays a plain request", read("LF enchanter, paying well"), "? (en)")
eq("misspelling: a word every list knows is left alone", read("LF enchanter chest stats"), "Chest - Greater Stats (en)")
do
	local r = P.parse("NEED CLOAK AGILY ENCHANT", { enchants = known })
	eq("several strengths: marked", { r.lines[1].item, r.lines[1].vague }, { "cloak:agility:lesser", true })
	r = P.parse("WTB crusader", { enchants = known })
	eq("one strength: not marked", r.lines[1].vague, nil)
	r = P.parse("LF enchanter 3 agi cloak", { enchants = known })
	eq("a number named: not marked", r.lines[1].vague, nil)
	GetSpellLink = function(id) return "|cffffd000|Henchant:" .. id .. "|h[Enchant Weapon - Crusader]|h|r" end
	eq("several strengths: the invite links the one we have", mod.describe({ service = "enchant", item = CRUS, vague = true }, "en"),
		"weapon Crusader |cffffd000|Henchant:20034|h[Enchant Weapon - Crusader]|h|r")
	eq("named exactly: no link", mod.describe({ service = "enchant", item = CRUS }, "en"), "weapon Crusader")
	eq("to the customer: the link of the enchant", mod.describeChat({ service = "enchant", item = CRUS }, "en"),
		"|cffffd000|Henchant:20034|h[Enchant Weapon - Crusader]|h|r")
	eq("lineLink: the recipe's link", mod.lineLink({ service = "enchant", item = CRUS }), "|cffffd000|Henchant:20034|h[Enchant Weapon - Crusader]|h|r")
	eq("lineLink: no enchant named, nothing", mod.lineLink({ service = "enchant" }), nil)
	GetSpellLink = nil
	eq("lineLink: no link to give, nothing", mod.lineLink({ service = "enchant", item = CRUS }), nil)
	eq("to the customer: no link to give, the words", mod.describeChat({ service = "enchant", item = CRUS }, "en"), "weapon Crusader")
end

-- ---- pressing an enchant without the materials tells the customer what is missing
do
	local crus
	for _, r in ipairs(E.known()) do if r.key == CRUS then crus = r end end
	local clock = 100
	local t6 = { key = "eve", name = "Eve", short = "Eve", lang = "en" }
	GetTime = function() return clock end
	bags = { [14344] = 6, [12811] = 2, [16204] = 6 }
	eq("missing: nothing short, nothing said", E.SayMissing(crus, t6), nil)
	bags = { [14344] = 4 }
	local n = #said
	eq("missing: whispered when not in the group", { select(2, E.SayMissing(crus, t6)), said[#said] },
		{ "whisper", "w:Eve:for weapon Crusader i still need: 2x Righteous Orb" })
	eq("missing: not repeated at once", { E.SayMissing(crus, t6), #said }, { nil, n + 1 })
	clock = 200
	grouped.eve = "party2"
	GetItemInfo = function(id) return "n", "|cff1eff00|Hitem:" .. id .. "::|h[item " .. id .. "]|h|r" end
	local text, how = E.SayMissing(crus, t6)
	eq("missing: in party chat when in the group", how, "party")
	eq("missing: as item links", text:find("2x|cff1eff00|Hitem:12811::|h[item 12811]|h|r", 1, true) ~= nil, true)
	clock = 300
	eq("missing: no customer, only printed", select(2, E.SayMissing(crus, nil)), "print")
	GetItemInfo, GetTime, bags, grouped.eve = nil, nil, {}, nil
end

-- A recipe can be linked while scanning and still be unavailable by the time a customer asks.
do
	local C, reads, learned = C_TradeSkillUI, 0, true
	open, BFFEnchantCharDB = { professionID = 333 }, {}
	C.GetRecipeInfo = function(id)
		return { name = RECIPES[id].name, learned = id ~= 20051 or learned, categoryName = id == 20051 and "Rods" or nil }
	end
	local function recipe(id) return "|Henchant:" .. id .. "|h[" .. RECIPES[id].name .. "]|h" end
	C.GetRecipeLink = function(id) reads = reads + 1 return recipe(id) end
	E.Scan()
	E.Scan()
	eq("sections: recipe links kept without repeated lookups", reads, 4)
	eq("sections: rods stay out of enchant orders", #E.known(), 3)
	open = nil
	C.GetRecipeLink = function() error("book is closed") end
	local choices = {}
	for _, row in ipairs(E.ChatSends("Jo")[1].menu()) do choices[row.text] = row.pick end
	choices["Bracers (1)"]()
	eq("sections: the cached link with the book closed", said[#said], "w:Jo:" .. recipe(20010))
	choices["Rods (1)"]()
	eq("sections: the learned rod still has a link", said[#said], "w:Jo:" .. recipe(20051))
	open, learned = { professionID = 333 }, false
	E.Scan()
	eq("sections: no heading left for the unlearned rod", #E.ChatSends("Jo")[1].menu(), 3)
	BFFEnchantCharDB = { recipes = { [20010] = { name = RECIPES[20010].name } } }
	C.GetRecipeLink = function() return "|Htrade:333|h[Enchanting]|h" end
	GetSpellLink = function(id) return "|Hspell:" .. id .. "|h[Strength]|h" end
	local pick = E.ChatSends("Jo")[1].menu()[1].pick
	pick()
	eq("sections: a whole-book link is rejected in favour of a spell", said[#said], "w:Jo:" .. GetSpellLink(20010))
	GetSpellLink = nil
	C.GetRecipeLink = function() return "" end
	pick()
	eq("sections: missing link still names the learned recipe", said[#said], "w:Jo:[Enchant Bracer - Superior Strength]")
end

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
