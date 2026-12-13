-- The accuracy corpus: every line with the answer a careful seller would give, worked out from how the line was
-- built (never from our own reader). Used as SCEN by tests/bench/acc.sh.
-- { line, whispered?, kind, invite? (nil = no right answer, only reported), group }
-- The seller: a mage who knows the Stormwind and Ironforge portals, with the enchanting book saved by the game.
local ns = {}
assert(loadfile("BFF_Enchanting/Data.lua"))("BFF_Enchanting", ns)
local keepDB, keepChar = BFFEnchantDB, BFFEnchantCharDB -- this file is also read inside a running game: its saved book stays as it is
dofile(assert(os.getenv("BFF_AUDIT_BOOK"), "Set BFF_AUDIT_BOOK to a trusted local recipe book"))
local mine = {}
for _, r in pairs(BFFEnchantCharDB.recipes) do if type(r) == "table" and r.name and r.name:find("^Enchant ") then mine[r.name] = true end end
BFFEnchantDB, BFFEnchantCharDB = keepDB, keepChar

local out = {}
local function add(line, direct, kind, want, group) out[#out + 1] = { line, direct, kind, want, group } end

local SLOT = { Bracer = "bracers", Boots = "boots", Chest = "chest", Cloak = "cloak", Gloves = "gloves", Shield = "shield",
	Weapon = "weapon", ["2H Weapon"] = "2h weapon" }
local TIER = { Minor = 1, Lesser = 1, Greater = 1, Superior = 1, Major = 1, Inferior = 1, Advanced = 1, Mighty = 1 }
local STAT = { Strength = 1, Agility = 1, Stamina = 1, Intellect = 1, Spirit = 1 }
local names = {}
for _, e in ipairs(ns.CATALOG_NAMES) do names[#names + 1] = e end
table.sort(names, function(a, b) return a[1] < b[1] end)
for _, e in ipairs(names) do
	local name, amount = e[1], e[2]
	local slotName, part = name:match("^Enchant (.-) %- (.+)$")
	local slot = slotName and SLOT[slotName]
	if slot then
		local tier, rest = part:match("^(%a+) (.+)$")
		if not (tier and TIER[tier]) then tier, rest = nil, part end
		local words = ((tier and (tier .. " ") or "") .. rest):lower()
		if mine[name] then
			add("LF enchanter [" .. name .. "]", false, "enchant", true, "enchant in the book, public")
			add("LF enchanter for " .. words .. " " .. slot .. ", my mats", false, "enchant", true, "enchant in the book, public")
			add("WTB enchant " .. words .. " on " .. slot, false, "enchant", true, "enchant in the book, public")
			add("any enchanter around? need " .. name .. ", have mats + tip", false, "enchant", true, "enchant in the book, public")
			if amount and STAT[rest] then
				add("LF enchant +" .. amount .. " " .. rest:lower() .. " " .. slot .. " have mats", false, "enchant", true, "enchant in the book, public")
				add("can you do +" .. amount .. " " .. rest:lower() .. " on my " .. slot .. "?", true, "enchant", true, "enchant in the book, whispered")
			end
			add(words .. " " .. slot, true, "enchant", true, "enchant in the book, whispered")
			add("can you do " .. words .. " on " .. slot .. "?", true, "enchant", true, "enchant in the book, whispered")
			add("hi, " .. name .. " please", true, "enchant", true, "enchant in the book, whispered")
		else
			add("LF enchanter [" .. name .. "]", false, "enchant", false, "enchant not in the book")
			add("any enchanter around? need " .. name .. ", have mats + tip", false, "enchant", false, "enchant not in the book")
			add("hi, " .. name .. " please", true, "enchant", false, "enchant not in the book")
		end
	end
end

-- portals
local CITY = {
	{ true, "Stormwind", "stormwind", "SW", "sw", "storm" }, { true, "Ironforge", "ironforge", "IF" },
	{ false, "Darnassus", "darnassus", "Darn" }, { false, "Orgrimmar", "orgrimmar", "Org" }, { false, "Undercity", "UC" },
	{ false, "Thunder Bluff", "TB" },
}
for _, c in ipairs(CITY) do
	-- the stand-in seller stands in Ironforge: a portal to where you already are has no right answer
	local here = c[2] == "Ironforge"
	local want = c[1]
	if here then want = nil end
	local group = here and "portal to the city you stand in (not scored)" or c[1] and "portal you know" or "portal you do not know"
	local pub, wh = here and group or (group .. ", public"), here and group or (group .. ", whispered")
	for i = 2, #c do
		local x = c[i]
		add("WTB port to " .. x, false, "portal", want, pub)
		add("LF mage for portal to " .. x .. ", paying", false, "portal", want, pub)
		add("need a portal to " .. x .. " pls", false, "portal", want, pub)
		add("any mage? " .. x .. " port, tipping", false, "portal", want, pub)
		add("LF port " .. x, false, "portal", want, pub)
		add("port to " .. x .. " pls", true, "portal", want, wh)
		add("can i get a portal to " .. x .. "?", true, "portal", want, wh)
		add(x .. " port please", true, "portal", want, wh)
	end
end
for _, x in ipairs({ "stomwind", "stormwnd", "stormwid", "strormwind", "stormwin", "stormwindd", "stromwind", "sotrmwind" }) do
	add("WTB port to " .. x, false, "portal", true, "portal you know, city misspelt")
	add("LF mage for portal to " .. x, false, "portal", true, "portal you know, city misspelt")
	add("port to " .. x .. " pls", true, "portal", true, "portal you know, city misspelt")
end

-- lines with the words of an order that are not one
for _, l in ipairs({
	-- other sellers
	"WTS portals to SW IF Darn, 1g each", "selling ports to Stormwind and Ironforge, whisper me", "Mage LFW, portals to SW / IF / Darn, tips appreciated",
	"portals open! SW IF Darn, 1g, invite on whisper", "LFW enchanter, +7 agi bracers +15 agi 2h, your mats", "WTS enchants: crusader, fiery, +9 stam chest, pst",
	"Enchanter LFW [Enchanting] 300, have all the good recipes, your mats", "enchanting services at the SW bank, free with your mats, tips welcome",
	"LFW 300 enchanter [Enchant Weapon - Crusader] [Enchant Gloves - Greater Agility]", "need enchants? Crusader, Fiery, Lifestealing here, your mats",
	-- things for sale or wanted that carry the words
	"WTS [Fiery War Axe] 30g", "WTB Crusader's Chain Helm", "WTS [Stormwind Guard's Card] and Ironforge Breastplate",
	"WTB [Formula: Enchant Bracer - Greater Agility]", "WTS [Formula: Enchant Weapon - Crusader] 250g", "WTS [Formula: Enchant Boots - Greater Agility] cheap",
	"WTS Ironforge Chain and Ironforge Gauntlets", "WTB [Icy Chill] recipe, paying well", "WTS [Bracers of Agility]? no, [Sentry's Bracers of Agility] 5g",
	"WTS Lifestealing sword, crusader on it already", "WTB Large Brilliant Shard x10 and Greater Eternal Essence", "WTS [Enchanted Thorium Bar] x10",
	"WTS Greater Agility elixirs, 20 of them", "WTB [Elixir of Greater Intellect] x20", "WTS boots of the monkey +10 agility +10 stamina",
	"WTS [Cloak of Fire Resistance]... kidding, [Juju Ember] x5", "WTS Stormwind tabard rep items", "WTB [Rune of Portals] x20",
	-- groups and talk
	"LFM Stormwind Stockade need tank", "LF1M Stockades, at the portal in SW", "LFG Ironforge quests, Gnomeregan then IF",
	"summon to sw pls, warlock?", "any warlock to summon me to Ironforge? will tip", "where is the portal trainer in Stormwind?",
	"is the Darnassus portal trainer in the temple?", "the mage portal to SW was so slow lol", "anyone know where the enchanting trainer in Ironforge is?",
	"what enchant is best for a warrior weapon, crusader or fiery?", "is +7 agility on bracers worth it at 40?", "how much do people tip for crusader?",
	"thanks for the port!", "ty for the enchant mate", "got my crusader finally", "my bracers have +7 strength already", "just hit 300 enchanting!",
	"<Stormwind Knights> recruiting, enchanters and mages welcome", "boat to Darnassus just left, anyone port? jk walking", "portal to IF is up in my group, 2 spots",
	"I can port you to SW if you need", "I can enchant +7 agi bracers for you if you bring mats",
	"LF enchanter to disenchant in Strat run", "LF mage for Strat UD, need sheep",
}) do add(l, false, "none", false, "not an order (sellers, items, groups, talk)") end
for _, l in ipairs({ "hi", "how much?", "thanks!", "are you a bot?", "WTS [Fiery War Axe] 30g, you want it?",
	"can you give me gold", "where are you?", "nice addon, which one is it?", "do you have the Crusader formula for sale?" }) do
	add(l, true, "none", false, "not an order, whispered")
end
-- no single right answer: reported, not scored
for _, l in ipairs({ "LF enchanter", "any enchanter online?", "LF mage", "any mage around?", "LF enchanter for weapon enchant", "WTB port" }) do
	add(l, false, "vague", nil, "open question (not scored)")
end
add("inv for the guild run later", true, "vague", nil, "open question (not scored)") -- "inv" whispered to a seller: an invitation asked for, or not
return out
