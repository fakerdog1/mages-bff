-- Matcher sweep before a release with matcher changes: every catalogue enchant whispered several ways (EN + FR),
-- read against a test book or a local BFF_AUDIT_BOOK scan. Must print "sure but WRONG 0". Run: lua5.1 tests/audit.lua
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

-- CI uses the fixture above. A local scan can be supplied for an additional sweep.
local book = known
if os.getenv("BFF_AUDIT_BOOK") then
	dofile(os.getenv("BFF_AUDIT_BOOK"))
	local names = {}
	for _, r in pairs(BFFEnchantCharDB.recipes) do if r.name and r.name:find("^Enchant ") then names[#names + 1] = r.name end end
	book = E.recipes(names)
end
local bookBy = {}
for _, r in ipairs(book) do bookBy[r.key] = r end
local all = {}
for _, e in ipairs(E.CATALOG_NAMES) do all[#all + 1] = e[1] end
local cat = E.recipes(all)
local catBy = {}
for _, r in ipairs(cat) do catBy[r.key] = r end
local SLOT = { weapon = "weapon", ["2h"] = "2h", chest = "chest", bracer = "bracers", gloves = "gloves", boots = "boots",
	cloak = "cloak", shield = "shield", offhand = "offhand", neck = "neck" }
local TIERS = { minor = 1, lesser = 1, greater = 1, superior = 1, major = 1, inferior = 1, advanced = 1, mighty = 1 }
local function words(r)
	local part = r.name:match(" %- (.+)$") or r.name
	local tier, rest = part:match("^(%a+) (.+)$")
	if tier and TIERS[tier:lower()] then return tier:lower(), rest:lower() end
	return nil, part:lower()
end
local stats = { sure = 0, wrong = 0, guess = 0, none = 0 }
local wrongs = {}
local function check(msg, r, number)
	local res = P.parse(msg, { direct = true, enchants = book })
	if not res or #res.lines == 0 then stats.none = stats.none + 1 return end
	for _, l in ipairs(res.lines) do
		if l.service == "enchant" and l.item and not l.guess then
			local got = bookBy[l.item] or catBy[l.item]
			if not got and not number then -- not in the book, no strength named: right when piece and effect are
				local slot, eff = E.split(l.item)
				if slot == r.slot and (eff == r.effect or (r.alt and eff == r.alt.effect)) then got = r end
			end
			local slotOk = got and got.slot == r.slot
			local numOk = not number or (got and (got.amount == number or (got.alt and got.alt.amount == number)))
			-- a several-enchant line: this line may be the other enchant; count only the one on this piece
			if got and got.slot == r.slot or #res.lines == 1 then
				if slotOk and numOk then stats.sure = stats.sure + 1
				else stats.wrong = stats.wrong + 1 wrongs[#wrongs + 1] = msg .. "  ->  " .. tostring(got and got.name or l.item) end
			end
		elseif l.service == "enchant" and l.guess then stats.guess = stats.guess + 1 end
	end
end
local n = 0
for i, r in ipairs(cat) do
	local tier, eff = words(r)
	local slot = SLOT[r.slot]
	if slot and eff then
		local t = tier and (tier .. " ") or ""
		check(t .. eff .. " " .. slot, r)
		check("can i get " .. t .. eff .. " for " .. slot .. " pls", r)
		check(t .. eff .. " on " .. slot, r)
		check(eff .. " " .. slot, r)
		if r.amount then
			check("+" .. r.amount .. " " .. eff .. " " .. slot, r, r.amount)
			check("can i get +" .. r.amount .. " " .. eff .. " on my " .. slot .. "?", r, r.amount)
		end
		local o = cat[(i * 7) % #cat + 1]
		local tier2, eff2 = words(o)
		if SLOT[o.slot] and o.slot ~= r.slot then
			check("hey, can i get " .. t .. eff .. " for " .. slot .. ", " .. (tier2 and (tier2 .. " ") or "") .. eff2 .. " for " .. SLOT[o.slot] .. "? ive got the mats", r)
		end
		n = n + 1
	end
end
-- French, the main stats
local FR = { strength = "force", agility = "agilité", stamina = "endurance", intellect = "intelligence", spirit = "esprit" }
local FRS = { bracer = "brassards", chest = "torse", boots = "bottes", gloves = "gants", cloak = "cape", shield = "bouclier" }
for _, r in ipairs(cat) do
	if r.amount and FR[r.effect] and FRS[r.slot] then
		check("+" .. r.amount .. " " .. FR[r.effect] .. " " .. FRS[r.slot], r, r.amount)
		check("je voudrais +" .. r.amount .. " " .. FR[r.effect] .. " sur mes " .. FRS[r.slot], r, r.amount)
	end
end
print(("book %d recipes, catalogue %d, enchants used %d"):format(#book, #cat, n))
print(("sure and right %d, sure but WRONG %d, guesses %d, nothing %d"):format(stats.sure, stats.wrong, stats.guess, stats.none))
for i = 1, math.min(40, #wrongs) do print("  WRONG " .. wrongs[i]) end
assert(stats.wrong == 0, "Incorrect high-confidence enchant matches")
