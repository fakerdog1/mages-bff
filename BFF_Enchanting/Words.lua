-- What a request for an enchanter sounds like, English and French, and the matcher that reads it. Pure Lua.
-- A recipe name ("Enchant Bracer - Greater Strength") and a request ("+7 str bracer") are read by the same reader
-- into slot / effect / tier / number, so the two can be compared whatever the wording.
local ADDON, E = ...
local BFF = BFF
local T, P = BFF.Text, BFF.Parser

-- Someone talks about enchanting at all. "enchanted" (thorium, leather) and "disenchant" are other words.
local ENCH_WORDS = { "enchant", "enchants", "enchanter", "enchanters", "enchantment", "enchantments", "enchanting", "ench",
	"enchat", "enchnat", "enchnt", "encahnt", "enchan", "enchanet", "enchantr", "enchnater", "encahnter", "enchanterr",
	"enchantor", "enchanteur", "enchanteurs", "enchanteuse", "enchantement", "enchantements", "enchante" }
-- Enchants known by their own name: one of these is enough without an enchanting word ("WTB crusader").
local STRONG = { "crusader", "crusder", "cruasder", "crusadr", "crusador", "fiery weapon", "fiery", "lifestealing", "lifesteal", "icy chill", "demonslaying",
	"beastslayer", "beastslaying", "unholy weapon", "winter s might", "arme flamboyante", "frisson glacial",
	"tueur de demons" }
-- Public lines that sell or recruit: not a request for us.
local SELL = { "wts", "wtt", "selling", "sell", "sells", "offering", "lfm", "lfw", "lf work", "looking for work", "here", "service", "services", "available",
	"recruit", "recruiting", "guild", "vends", "vend", "vente", "propose", "recrute", "recrutement", "guilde" }
-- Buying a formula, materials or a rod, looking for the trainer, disenchanting: not an enchant to cast.
local NOT_REQUEST = { "formula", "formulas", "recipe", "recipes", "formule", "formules", "recette", "recettes",
	"enchanting mats", "enchant mats", "ench mats", "enchanting materials", "enchanting trainer", "enchant trainer",
	"trainer", "maitre des enchanteurs", "righteous orb", "righteous orbs", "rod", "batonnet", "disenchant",
	"disenchanter", "disenchanting", "desenchanter", "desenchante", "desenchantement" }
-- Who brings the materials.
local MATS_NONE = { "no mats", "dont have mats", "don t have mats", "without mats", "sans compos", "sans mats",
	"pas de compos", "pas les compos", "pas de mats" }
local MATS_CUSTOMER = { "my mats", "my own mats", "own mats", "mats on me", "have mats", "have the mats", "got mats",
	"got the mats", "with mats", "w mats", "mats ready", "mats provided", "mes compos", "mes mats", "mes composants",
	"mes reactifs", "j ai les compos", "j ai les mats", "avec compos", "avec mats", "avec mes compos", "compos fournis",
	"compos fournies", "mats fournis" }
local MATS_SELLER = { "your mats", "ur mats", "you have mats", "tes compos", "vos compos", "tes mats", "vos mats",
	"tes composants", "vos composants" }
-- A number followed by one of these is money, not a stat.
local MONEY = { g = true, s = true, c = true, gold = true, silver = true, po = true, pa = true, pc = true, k = true }

BFF.Parser.AddFrenchHints({ "enchanteur", "enchanteuse", "enchantement", "enchantements", "brassards", "plastron",
	"bottes", "gants", "bouclier", "compos", "agilite", "esprit" })

-- Slots. The two-handed words are looked for first and taken out, so their "2" is not read as a number and their
-- "weapon" / "mains" not as another slot. Longer wordings first.
local TWO_HAND = { "2h weapon", "2h weapons", "2h wep", "2 handed weapon", "two handed weapon", "2 handed", "two handed",
	"2 hand", "two hand", "2hander", "2h", "arme a deux mains", "arme a 2 mains", "arme 2m", "arme 2 mains", "deux mains",
	"2 mains", "2m", "staff", "baton" }
local SLOTS = {
	{ "weapon", { "weapon", "weapons", "wep", "weap", "wpn", "wepon", "weapone", "weappon", "1h", "one hand", "main hand",
		"mainhand", "mh", "off hand", "offhand", "oh", "sword", "dagger", "mace", "axe", "arme", "armes", "epee", "dague",
		"masse", "hache", "main gauche", "main droite" } },
	{ "bracer", { "bracer", "bracers", "bracelet", "bracelets", "bracres", "bracor", "wrist", "wrists", "brassards", "brassard", "poignets",
		"poignet" } },
	{ "chest", { "chest", "chestpiece", "robe", "robes", "tunic", "breastplate", "torse", "plastron", "poitrine" } },
	{ "cloak", { "cloak", "cloaks", "cloack", "cape", "capes" } },
	{ "boots", { "boots", "boot", "feet", "bottes", "botte", "pieds" } },
	{ "gloves", { "gloves", "glove", "hands", "gants", "gant", "mains" } },
	{ "shield", { "shield", "shields", "sheild", "bouclier", "boucliers" } },
}
E.SLOT_NAME = {
	en = { weapon = "weapon", ["2h"] = "2H weapon", chest = "chest", bracer = "bracer", gloves = "gloves", boots = "boots",
		cloak = "cloak", shield = "shield" },
	fr = { weapon = "arme", ["2h"] = "arme 2M", chest = "plastron", bracer = "brassards", gloves = "gants", boots = "bottes",
		cloak = "cape", shield = "bouclier" },
}

-- Effects: id, English label, French label, wordings. The order matters: the first wording found wins, so the
-- precise ones ("fire resistance", "spell power") stand before the general ones ("resistance", "damage").
-- weapon = true: an enchant for any weapon, one- or two-handed.
local EFFECTS = {
	{ "crusader", "Crusader", "Croisé", { "crusader", "crusaders", "crus", "crusder", "cruasder", "crusadr", "crusador",
		"croise" }, weapon = true },
	{ "fiery", "Fiery Weapon", "Arme flamboyante", { "fiery weapon", "fiery", "firey", "fierry", "firery", "arme flamboyante", "flamboyante" }, weapon = true },
	{ "lifesteal", "Lifestealing", "Vol de vie", { "lifestealing", "lifesteal", "lifesteel", "life stealing", "life steal", "vol de vie" }, weapon = true },
	{ "icy", "Icy Chill", "Frisson glacial", { "icy chill", "icy", "frisson glacial", "glacial" }, weapon = true },
	{ "demonslaying", "Demonslaying", "Tueur de démons", { "demonslaying", "demon slaying", "demonslayer", "demon slayer",
		"tueur de demons", "tueur de demon" }, weapon = true },
	{ "beastslaying", "beastslaying", "tueur de bêtes", { "beastslayer", "beastslaying", "beast slayer", "beast slaying",
		"tueur de betes" }, weapon = true },
	{ "elemental", "elemental slaying", "tueur d'élémentaires", { "elemental slayer", "elemental slaying",
		"tueur d elementaires", "tueur d elementaire" }, weapon = true },
	{ "unholy", "Unholy Weapon", "Arme impie", { "unholy weapon", "unholy", "arme impie", "impie" }, weapon = true },
	{ "wintersmight", "frost damage", "dégâts de givre", { "winter s might", "winters might", "puissance de l hiver" }, weapon = true },
	{ "fireres", "fire resistance", "résistance au feu", { "fire resistance", "fire resist", "fire res", "resistance au feu", "resist feu" } },
	{ "frostres", "frost resistance", "résistance au givre", { "frost resistance", "frost resist", "frost res", "resistance au givre", "resist givre" } },
	{ "natureres", "nature resistance", "résistance à la nature", { "nature resistance", "nature resist", "nature res",
		"resistance a la nature", "resist nature" } },
	{ "shadowres", "shadow resistance", "résistance à l'ombre", { "shadow resistance", "shadow resist", "shadow res",
		"resistance a l ombre", "resist ombre" } },
	{ "allres", "all resistances", "toutes résistances", { "all resistances", "all resistance", "all resist", "all res",
		"resistance", "resistances", "resist", "resists", "all res", "res" } },
	{ "firepower", "fire damage", "dégâts de feu", { "fire power", "fire damage", "fire dmg", "puissance du feu", "degats de feu" } },
	{ "frostpower", "frost damage", "dégâts de givre", { "frost power", "frost damage", "frost dmg", "puissance du givre", "degats de givre" } },
	{ "shadowpower", "shadow damage", "dégâts d'ombre", { "shadow power", "shadow damage", "shadow dmg", "puissance de l ombre",
		"degats d ombre" } },
	{ "healing", "healing", "soins", { "healing power", "healing", "heal", "heals", "puissance de guerison", "guerison", "soins", "soin" } },
	{ "spellpower", "spell power", "puissance des sorts", { "spell power", "spellpower", "spell damage", "spell dmg", "spelldmg",
		"sp", "damage and healing", "spell damage and healing", "puissance des sorts", "degats des sorts", "puissance de sort",
		"puissance magique", "degats et les soins", "degats et soins" } },
	{ "mp5", "mana per 5s", "mana par 5s", { "mana regeneration", "mana regen", "mp5", "mana per 5", "mana every 5", "regeneration de mana",
		"regen mana" } },
	{ "stats", "all stats", "toutes caractéristiques", { "all stats", "stats", "stat", "toutes les caracteristiques",
		"caracteristiques", "caracs", "carac", "toutes les stats" } },
	{ "strength", "strength", "force", { "strength", "str", "stre", "strenght", "strengh", "force" } },
	{ "agility", "agility", "agilité", { "agility", "agi", "agil", "agillity", "agilty", "agilite" } },
	{ "stamina", "stamina", "endurance", { "stamina", "stam", "sta", "stamnia", "endurance", "endu" } },
	{ "intellect", "intellect", "intelligence", { "intellect", "int", "intel", "intelect", "intellec", "intelligence" } },
	{ "spirit", "spirit", "esprit", { "spirit", "spi", "spr", "spirt", "esprit" } },
	{ "health", "health", "vie", { "health", "hp", "life", "vie", "sante", "pv" } },
	{ "mana", "mana", "mana", { "mana" } },
	{ "absorption", "absorption", "absorption", { "absorption", "absorb" } },
	{ "defense", "defense", "défense", { "deflection", "deflect", "defense", "defence", "def", "deviation" } },
	{ "armor", "armor", "armure", { "protection", "armor", "armour", "armure" } },
	{ "damage", "damage", "dégâts", { "striking", "impact", "weapon damage", "damage", "dmg", "degats", "dgts", "dgt",
		"frappe" } },
	{ "block", "block", "blocage", { "block", "blocage" } },
	{ "haste", "haste", "hâte", { "haste", "attack speed" } },
	{ "speed", "run speed", "vitesse de déplacement", { "movement speed", "move speed", "movespeed", "run speed", "running speed",
		"movement", "speed", "vitesse de deplacement", "vitesse de course", "vitesse" } },
	{ "crit", "crit", "critique", { "critical strike chance", "critical strike", "crit chance", "critical", "crit", "crits",
		"coup critique", "critique", "critiques" } },
	{ "hit", "hit", "toucher", { "hit chance", "chance to hit", "chances de toucher", "toucher" } },
	{ "attackpower", "attack power", "puissance d'attaque", { "attack power", "ap", "puissance d attaque" } },
	{ "mining", "mining", "minage", { "mining", "minage" } },
	{ "herbalism", "herbalism", "herboristerie", { "herbalism", "herboristerie" } },
	{ "fishing", "fishing", "pêche", { "fishing", "peche" } },
	{ "skinning", "skinning", "dépeçage", { "skinning", "depecage" } },
	{ "riding", "riding skill", "équitation", { "riding skill", "riding", "mount speed", "mounted speed", "equitation",
		"vitesse de monture" } },
	{ "stealth", "stealth", "camouflage", { "stealth", "camouflage" } },
	{ "subtlety", "subtlety", "discrétion", { "subtlety", "discretion", "subtilite" } },
	{ "dodge", "dodge", "esquive", { "dodge", "esquive" } },
	{ "threat", "threat", "menace", { "threat", "menace" } },
}
local EFFECT = {}
for _, e in ipairs(EFFECTS) do EFFECT[e[1]] = e end

-- Tiers. The French client says "inférieur" for Lesser, "supérieur" for Greater and "excellent" for Superior.
local TIERS = {
	{ "minor", { "minor", "mineur", "mineure", "mineurs", "mineures" } },
	{ "lesser", { "lesser", "inferieur", "inferieure", "inferieurs", "inferieures" } },
	{ "greater", { "greater", "superieur", "superieure", "superieurs", "superieures" } },
	{ "superior", { "superior", "excellent", "excellente", "excellents", "excellentes" } },
	{ "major", { "major", "majeur", "majeure", "majeurs", "majeures" } },
	{ "mighty", { "mighty", "puissant", "puissante" } },
	{ "advanced", { "advanced", "avance", "avancee" } },
}
local TIER_NAME = {
	en = { minor = "minor", lesser = "lesser", greater = "greater", superior = "superior", major = "major", mighty = "mighty",
		advanced = "advanced" },
	fr = { minor = "mineur", lesser = "inférieur", greater = "supérieur", superior = "excellent", major = "majeur",
		mighty = "puissant", advanced = "avancé" },
}
local RANK = { minor = 1, lesser = 2, [""] = 3, advanced = 4, greater = 4, superior = 5, major = 6, mighty = 6 }

-- Short forms of the tiers ("gr str", "sup striking", "min stam"). They are common words too ("sup", "5 min"), so
-- they count only with a word after them, not after a number, and "sup" not as the first word of the line.
local ABBR = { gr = "greater", gtr = "greater", grt = "greater", sup = "superior", min = "minor", maj = "major" }
local function expand(w)
	if not (w:find(" g[rt][rt]? ") or w:find(" sup ", 1, true) or w:find(" min ", 1, true) or w:find(" maj ", 1, true)) then return w end
	local toks = {}
	for tok in w:gmatch("%S+") do toks[#toks + 1] = tok end
	for i, tok in ipairs(toks) do
		local full = ABBR[tok]
		if full and toks[i + 1] and not (toks[i - 1] or ""):match("^%d+$") and not (tok == "sup" and i == 1) then toks[i] = full end
	end
	return " " .. table.concat(toks, " ") .. " "
end

-- The earliest of `words` in w: the text without it, the word. Ties go to the word listed first.
local function take(w, words)
	local best, bestWord
	for _, word in ipairs(words) do
		local pos = w:find(" " .. word .. " ", 1, true)
		if pos and (not best or pos < best) then best, bestWord = pos, word end
	end
	if not best then return w, nil end
	return w:sub(1, best) .. w:sub(best + #bestWord + 2), bestWord
end

-- Reads a normalized text. Returns { slot = , effect = , tier = , amount = } (each may be nil) and what is left of
-- the text once those words are taken out.
local function prep(t)
	local w = P.withoutLevel(t)
	w = w:gsub(" (%d+)(%a%a+)", " %1 %2") -- "5str" -> "5 str"; "2h", "2m" and "50g" stay whole
	-- "hit" alone is too common a word ("hit me up"): it counts next to its number only
	w = w:gsub(" (%d+) hit ", " %1 hit chance "):gsub(" hit (%d+) ", " hit chance %1 ")
	-- "a piece of chest armor" in a recipe description is the slot, not an armor enchant
	w = w:gsub(" chest armor ", " chest "):gsub(" body armor ", " chest ")
	return expand(w)
end
function E.read(t, prepped)
	local w = prepped and t or prep(t)
	local wish, word = {}, nil
	w, word = take(w, TWO_HAND)
	if word then wish.slot = "2h" end
	-- the effect named first in the text; at the same place, the wording listed first (the precise one)
	local at, phrase
	for _, e in ipairs(EFFECTS) do
		for _, p in ipairs(e[4]) do
			local pos = w:find(" " .. p .. " ", 1, true)
			if pos and (not at or pos < at) then at, phrase, wish.effect = pos, p, e[1] end
		end
	end
	if phrase then w = take(w, { phrase }) end
	if not wish.slot then
		local best, bestWord
		for _, s in ipairs(SLOTS) do
			for _, sw in ipairs(s[2]) do
				local pos = w:find(" " .. sw .. " ", 1, true)
				if pos and (not best or pos < best) then best, bestWord, wish.slot = pos, sw, s[1] end
			end
		end
		if bestWord then w = take(w, { bestWord }) end
	end
	for _, tier in ipairs(TIERS) do
		local rest, hit = take(w, tier[2])
		if hit then wish.tier, w = tier[1], rest break end
	end
	local words = {}
	for tok in w:gmatch("%S+") do words[#words + 1] = tok end
	for i, tok in ipairs(words) do
		if tok:match("^%d+$") and not MONEY[words[i + 1] or ""] then
			local n = tonumber(tok)
			if n >= 1 and n <= 200 then wish.amount = n break end
		end
	end
	-- "Enchant Cloak - Defense" gives armor; only bracers get real defense
	if wish.effect == "defense" and wish.slot == "cloak" then wish.effect = "armor" end
	return wish, w
end

function E.key(slot, effect, tier) return (slot or "") .. ":" .. effect .. ":" .. (tier or "") end
-- "bracer:strength:greater" -> "bracer", "strength", "greater". A wish we found no recipe for can carry its
-- number in place of the tier: "bracer:strength:+8".
function E.split(key)
	local slot, effect, tier = tostring(key):match("^([^:]*):([^:]*):(.*)$")
	return slot, effect, tier
end

local FILLER = { enchant = true, enchantement = true, de = true, d = true, du = true, des = true, la = true, le = true,
	l = true, les = true }
-- How a recipe description starts when the recipe is an enchant put on an item.
local DESC_ENCHANT = { "permanently enchant", "permanently enchants", "permanently adds", "enchante definitivement",
	"enchante de facon permanente", "enchanter de facon permanente", "enchantement permanent" }
-- A recipe read into { key = , slot = , effect = , tier = , amount = , percent = , name = , desc = }, or nil when
-- it is not an enchant put on an item (a rod, a wand, an oil).
-- The name is read first ("Enchant Bracer - Greater Strength"). The description, when the game gives one, is
-- read the same way ("...increase movement speed by 4%") and
--   * gives the number, which wins over the vanilla one: this server may have changed it;
--   * gives the effect when the name has no word we know, and the slot when the name has none;
--   * is kept as a second reading (alt = { effect = , amount = }) when it says something else than the name.
-- An enchant known by its own name (Crusader) keeps to its name: the numbers in its description are its proc.
-- An enchant whose effect we have no word for at all keeps its wording as the effect ("x_some_effect"), so it is
-- still listed and still found when a customer names it.
function E.parseName(name, desc)
	local t = T.normalize(name)
	local isEnchant = T.hasWord(t, "enchant") or T.hasWord(t, "enchantement")
	local r, rest = E.read(t)
	local d
	if type(desc) == "string" and desc ~= "" then
		local dt = T.normalize(desc)
		d = E.read(dt)
		d.percent = desc:find("%d%s*%%") ~= nil
		d.enchants = T.hasAny(dt, DESC_ENCHANT) ~= nil
	end
	local slot = isEnchant and r.slot or nil
	if not slot and d and (d.enchants or isEnchant) then slot = d.slot end
	if not slot then return nil end
	local e = { slot = slot, name = name, desc = d and desc or nil }
	local named = isEnchant and r.effect or nil
	if named then
		e.effect, e.tier = named, r.tier or ""
		if named == "defense" and slot == "cloak" then e.effect = "armor" end
		e.key = E.key(slot, e.effect, e.tier)
		e.amount = E.AMOUNT and E.AMOUNT[e.key] or nil
		if d and d.effect and not EFFECT[named].weapon then
			if d.effect == e.effect then
				if d.amount then e.amount, e.percent = d.amount, d.percent or nil end
			else
				e.alt = { effect = d.effect, amount = d.amount }
			end
		end
		return e
	end
	local words = {}
	if isEnchant then
		for tok in rest:gmatch("%S+") do
			if not FILLER[tok] then words[#words + 1] = tok end
		end
	end
	if #words > 0 then e.phrase = table.concat(words, " ") end
	if d and d.effect then
		e.effect, e.amount, e.percent = d.effect, d.amount, d.amount and d.percent or nil
		e.tier = (isEnchant and r.tier) or (d.amount and ("+" .. d.amount)) or ""
	elseif e.phrase then
		e.effect, e.tier = "x_" .. table.concat(words, "_"), ""
	else
		return nil
	end
	e.key = E.key(slot, e.effect, e.tier)
	return e
end

-- Every vanilla enchant, read once: E.CATALOG (list), E.AMOUNT[key] = the number customers quote.
E.AMOUNT, E.CATALOG = {}, {}
for _, c in ipairs(E.CATALOG_NAMES) do
	local e = E.parseName(c[1])
	if e then
		e.amount = c[2]
		E.AMOUNT[e.key] = c[2]
		E.CATALOG[#E.CATALOG + 1] = e
	end
end

-- A list of recipes read (what is not an enchant is left out). Each entry is a name, or { name, description }.
-- `extra(i)` may give a table of more fields for the i-th one (recipe ID, reagents).
function E.recipes(names, extra)
	local out = {}
	for i, name in ipairs(names) do
		local e
		if type(name) == "table" then e = E.parseName(name[1], name[2]) else e = E.parseName(name) end
		if e then
			for k, v in pairs(extra and extra(i) or {}) do e[k] = v end
			out[#out + 1] = e
		end
	end
	return out
end

local function slotFit(wish, r)
	if not wish.slot or wish.slot == r.slot then return 2 end
	local weapons = (wish.slot == "weapon" or wish.slot == "2h") and (r.slot == "weapon" or r.slot == "2h")
	if not weapons then return 0 end
	-- Crusader on a two-hander is the same enchant; "+9 dmg weapon" for a two-hander is a guess
	if r.slot == "weapon" and EFFECT[r.effect] and EFFECT[r.effect].weapon then return 2 end
	return 1
end
local function power(r, amount) return (amount or r.amount or 0) + (RANK[r.tier] or 3) / 100 end

-- The recipe of `list` that answers the wish, and whether it is only our best guess. Nil when nothing fits.
function E.resolve(wish, list)
	if not wish.effect then return nil end
	local specified = wish.amount ~= nil or wish.tier ~= nil
	local best, bestScore, ties = nil, -1, 0
	local cands = {}
	for _, r in ipairs(list) do
		local fit = slotFit(wish, r)
		-- the recipe answers by its name, or by what its description says it does
		local viaAlt = r.effect ~= wish.effect and r.alt ~= nil and r.alt.effect == wish.effect
		if fit > 0 and (r.effect == wish.effect or viaAlt) then
			local amount = r.amount
			if viaAlt then amount = r.alt.amount end
			local exact = true
			if wish.amount and amount then exact = amount == wish.amount
			elseif specified then exact = wish.tier ~= nil and r.tier == wish.tier end
			local score = (exact and 2 or 0) * 2 + fit -- exact beats slot fit; 6 = exact in the wished slot
			cands[#cands + 1] = { r = r, exact = exact, score = score, amount = amount }
			if score > bestScore then bestScore = score end
		end
	end
	if #cands == 0 then return nil end
	local top = {}
	for _, c in ipairs(cands) do
		if c.score == bestScore then top[#top + 1] = c end
	end
	local exact = top[1].exact
	if exact and specified then
		-- several slots carry the same enchant ("+5 stamina"): the first one, as a guess
		return top[1].r, #top > 1 or bestScore < 6
	end
	if not specified then
		-- no number, no tier: the strongest we have
		for _, c in ipairs(top) do
			if not best or power(c.r, c.amount) > power(best) then best = c.r end
		end
		return best, #top > 1 or bestScore < 6
	end
	-- a number or a tier we have nothing for: the nearest
	for _, c in ipairs(top) do
		local d = (wish.amount and c.amount) and math.abs(c.amount - wish.amount) or nil
		if not best then best, ties = c.r, d
		elseif d and (not ties or d < ties or (d == ties and power(c.r) > power(best))) then best, ties = c.r, d
		elseif not d and not ties and power(c.r) > power(best) then best = c.r end
	end
	return best, true
end

-- The recipe key for a wish: among the recipes we know, else among all vanilla enchants (we cannot do it then),
-- else a key built from the wish itself. Returns key, guess, known. Nil when the wish names no effect.
function E.find(wish, known)
	if not wish.effect then return nil end
	local mine, mineGuess = E.resolve(wish, known or {})
	if mine and not mineGuess then return mine.key, false, true end
	local any, anyGuess = E.resolve(wish, E.CATALOG)
	-- "boots speed" with two speed enchants in our book: ours to choose from, whatever vanilla had
	local specified = wish.amount ~= nil or wish.tier ~= nil
	if any and not anyGuess and (specified or not mine) then
		-- they asked for exactly this one; if we only know a neighbour, say so rather than swap it silently
		local have
		for _, r in ipairs(known or {}) do
			if r.key == any.key then have = r end
		end
		-- ours has another number here than in vanilla: the vanilla table does not speak for it
		local differs = have and wish.amount and have.amount and have.amount ~= wish.amount
		if not differs then return any.key, false, have ~= nil end
	end
	if mine then return mine.key, true, true end
	if any then return any.key, true, false end
	local tier = wish.tier or (wish.amount and ("+" .. wish.amount)) or ""
	return E.key(wish.slot, wish.effect, tier), true, false
end

-- "customer" (they bring the materials), "seller" (they want ours), or nil when the line does not say.
function E.mats(t)
	if T.hasAny(t, MATS_NONE) or T.hasAny(t, MATS_SELLER) then return "seller" end
	if T.hasAny(t, MATS_CUSTOMER) then return "customer" end
	return nil
end

-- Towns, English and French: id, names that count anywhere, short codes that count only after "in" / "at" / "à"
-- or as the last word ("if" and "org" are words too).
local TOWNS = {
	{ "stormwind", { "stormwind city", "stormwind", "hurlevent" }, { "sw" } },
	{ "ironforge", { "ironforge", "forgefer" }, { "if" } },
	{ "darnassus", { "darnassus", "darna" }, { "darn" } },
	{ "orgrimmar", { "orgrimmar", "orgri" }, { "org", "og" } },
	{ "thunderbluff", { "thunder bluff", "thunderbluff", "pitons du tonnerre", "les pitons" }, { "tb" } },
	{ "undercity", { "undercity", "fossoyeuse" }, { "uc" } },
	{ "bootybay", { "booty bay", "baie du butin" }, { "bb" } },
	{ "gadgetzan", { "gadgetzan", "gadget" }, {} },
	{ "everlook", { "everlook", "long guet" }, {} },
	{ "ratchet", { "ratchet", "cabestan" }, {} },
}
local TOWN_AFTER = { "in", "at", "a", "en", "sur", "dans", "inside" }
-- "port to IF" names where they are going, not where they are
local TOWN_NOT_AFTER = { to = true, vers = true, port = true, portal = true, portail = true, tp = true, pour = true }
-- The towns a normalized text names: { id = true }, or nil when it names none.
function E.towns(t)
	local out
	for _, town in ipairs(TOWNS) do
		local hit
		for _, name in ipairs(town[2]) do
			local pos = t:find(" " .. name .. " ", 1, true)
			if pos and not TOWN_NOT_AFTER[t:sub(1, pos):match("(%S+) $") or ""] then hit = true end
		end
		for _, code in ipairs(town[3]) do
			local tail = t:sub(-#code - 2) == " " .. code .. " " and t:match("(%S+) %S+ $")
			if tail and not TOWN_NOT_AFTER[tail] then hit = true end
			for _, before in ipairs(TOWN_AFTER) do
				if t:find(" " .. before .. " " .. code .. " ", 1, true) then hit = true end
			end
		end
		if hit then
			out = out or {}
			out[town[1]] = true
		end
	end
	return out
end
-- The town a zone name is ("Stormwind City", "Hurlevent"), or nil for anywhere else.
function E.townOf(zone)
	local z = T.normalize(zone or "")
	for _, town in ipairs(TOWNS) do
		for _, name in ipairs(town[2]) do
			if z:find(" " .. name .. " ", 1, true) then return town[1] end
		end
	end
	return nil
end
-- true when the text names a town and none of them is where we stand (zone = the game's zone name).
function E.elsewhere(t, zone)
	if type(zone) ~= "string" or zone == "" then return false end
	local named = E.towns(t)
	if not named then return false end
	local here = E.townOf(zone)
	return not (here and named[here])
end

local GENERIC = { en = "an enchant", fr = "un enchantement" }
-- "bracer +7 strength", "brassards +7 force", "weapon Crusader", "cloak greater resistance".
-- amount, percent: the recipe's own number when we know the recipe (it wins over the vanilla one).
function E.describe(key, lang, amount, percent)
	lang = (lang == "fr") and "fr" or "en"
	if not key then return GENERIC[lang] end
	local slot, effect, tier = E.split(key)
	if not effect then return GENERIC[lang] end
	local def = EFFECT[effect]
	local label = def and def[lang == "fr" and 3 or 2] or effect:gsub("^x_", ""):gsub("_", " ")
	amount = amount or tier:match("^%+(%d+)$") or E.AMOUNT[key]
	local text
	if amount then text = "+" .. amount .. (percent and "% " or " ") .. label
	elseif TIER_NAME[lang][tier] then
		text = lang == "fr" and (label .. " " .. TIER_NAME.fr[tier]) or (TIER_NAME.en[tier] .. " " .. label)
	else text = label end
	local slotName = E.SLOT_NAME[lang][slot]
	return slotName and (slotName .. " " .. text) or text
end

-- The matcher the core parser calls. ctx.opts.enchants = the recipes this character knows (E.recipes).
-- Several enchants in one message: "crusader + 7 str bracer", "bracer 7 str chest 4 stats", "15 agi 2h, boots speed".
-- The text is cut where the customer cut it (comma, "and", "+", "/"), and inside each piece wherever a second
-- enchant starts: a second effect, or a second number or slot once an effect has been named. Returns the wishes.
local function marks(w)
	local ev = {}
	local function all(words, class)
		for _, word in ipairs(words) do
			local from = 1
			while true do
				local pos = w:find(" " .. word .. " ", from, true)
				if not pos then break end
				ev[#ev + 1] = { pos = pos, stop = pos + #word, class = class }
				from = pos + #word
			end
		end
	end
	for _, e in ipairs(EFFECTS) do all(e[4], "E") end
	all(TWO_HAND, "S")
	for _, sl in ipairs(SLOTS) do all(sl[2], "S") end
	for _, tier in ipairs(TIERS) do all(tier[2], "N") end
	local from = 1
	while true do
		local pos, stop, num, nxt = w:find(" (%d+) ()", from)
		if not pos then break end
		local following = w:match("^(%S+)", nxt) or ""
		if tonumber(num) >= 1 and tonumber(num) <= 200 and not MONEY[following] then
			ev[#ev + 1] = { pos = pos, stop = stop - 1, class = "N" }
		end
		from = stop
	end
	-- longest wording first at the same place; a word inside a longer one that was kept does not count twice
	table.sort(ev, function(a, b) if a.pos ~= b.pos then return a.pos < b.pos end return a.stop > b.stop end)
	local out, last = {}, 0
	for _, e in ipairs(ev) do
		if e.pos >= last then out[#out + 1] = e last = e.stop end
	end
	return out
end
local function cut(w)
	local pieces, start, cur = {}, 1, {}
	local function close(at)
		pieces[#pieces + 1] = w:sub(start, at) .. " "
		start, cur = at, {}
	end
	for _, e in ipairs(marks(w)) do
		if e.class == "E" then
			if cur.E then
				local at = cur.after or e.pos -- "crusader 15 agi": the 15 belongs to what follows
				local had = cur.after ~= nil
				close(at)
				cur.N = had or nil
			end
			cur.E, cur.after = true, nil
		elseif e.class == "N" then
			if cur.E and cur.N then close(e.pos) end
			if cur.E and not cur.after then cur.after = e.pos end
			cur.N = true
		else
			if cur.E and cur.S then close(e.pos) end
			cur.S, cur.after = true, nil
		end
	end
	pieces[#pieces + 1] = w:sub(start)
	return pieces
end
function E.readAll(raw)
	local text = tostring(raw or "")
	text = text:gsub("[,;&/|]", " zzcut "):gsub("%+%s", " zzcut "):gsub("%+(%a)", " zzcut %1")
	local t = T.normalize(text):gsub(" and ", " zzcut "):gsub(" et ", " zzcut "):gsub(" plus ", " zzcut ")
	local wishes = {}
	for piece in (t .. "zzcut "):gmatch("(.-)zzcut ") do
		if piece:find("%S") then
			for _, part in ipairs(cut(prep(" " .. piece:gsub("^ +", "")))) do
				local wish = E.read(part, true)
				if wish.effect then wishes[#wishes + 1] = wish end
			end
		end
	end
	return wishes
end

-- Enchant links pasted in the message: { { id = , name = } } and the message without them. A formula link is
-- { name = , formula = true }.
function E.links(raw)
	local out = {}
	local rest = tostring(raw or ""):gsub("|H(%a+):(%d+)[^|]*|h%[(.-)%]|h", function(kind, id, name)
		if kind == "enchant" or kind == "spell" then
			out[#out + 1] = { id = tonumber(id), name = name }
			return " , "
		end
		-- a linked formula ("[Formula: Enchant Weapon - Crusader]") names the enchant just as exactly
		local what = kind == "item" and (name:match("^Formula:%s*(.+)$") or name:match("^Formule%s*:%s*(.+)$"))
		if what then
			out[#out + 1] = { name = what, formula = true }
			return " , "
		end
	end)
	return out, rest
end

function E.match(ctx, lines)
	local t = ctx.t
	local known = ctx.opts and ctx.opts.enchants
	local linked, rest = {}, ctx.raw
	local links
	links, rest = E.links(ctx.raw)
	-- A linked formula is an order when the line is about enchanting besides ("any enchanter with [Formula: ...]?")
	-- or is whispered to us; alone ("WTB [Formula: ...]") it is the formula they are after.
	local formulas, tn = false, t
	for _, l in ipairs(links) do formulas = formulas or l.formula end
	if formulas then
		local bare = T.normalize(rest)
		formulas = ctx.direct or T.hasAny(bare, ENCH_WORDS) ~= nil
		if formulas then tn = bare end
	end
	if T.hasAny(tn, NOT_REQUEST) then return end
	-- a linked enchant is exact: the one in our book with that ID (or that name), else whatever its name says
	for _, l in ipairs(links) do
		local key
		if not l.formula or formulas then
			for _, r in ipairs(known or {}) do
				if (l.id and r.id == l.id) or (l.formula and r.name == l.name) then key = r.key break end
			end
			if not key then
				local e = E.parseName(l.name)
				key = e and e.key
			end
		end
		if key then linked[#linked + 1] = key end
	end
	local ench = T.hasAny(t, ENCH_WORDS) ~= nil
	local named = T.hasAny(t, STRONG) ~= nil or #linked > 0
	if not (ench or named or (ctx.direct and ctx.known)) then return end
	local wish = E.read(t)
	if ctx.direct then
		-- A whisper is read loosely, but it still has to look like an order: "nice enchant bro" is talk.
		local wanted = ctx.known or ctx.asks
		local ok = (ench and (wanted or wish.effect or wish.slot))
			or (named and (wanted or T.wordCount(t) <= 4 or #linked > 0))
			-- our customer answering "what do you need?": "+7 str bracer"
			or (ctx.known and wish.slot and wish.effect and T.wordCount(t) <= 12)
		if not ok then return end
	else
		if T.hasAny(t, SELL) then return end
		-- no asking word: only a short line that names the enchant ("ench chest +4 stats")
		if not ctx.asks and not (ench and wish.effect and T.wordCount(t) <= 8) then return end
	end
	local mats, seen, added = E.mats(t), {}, 0
	-- A town we are not in ("LF enchanter in IF"): the request is listed, nobody is invited on their own.
	-- noAuto = the same for any reason (the town, or an enchant the user does not invite for): the core lists such a
	-- request and invites nobody until the user accepts it. Never for someone who is already a customer; an enchant
	-- asked for in a whisper is only held back by the town.
	local away = (ctx.opts and ctx.opts.zone and E.elsewhere(t, ctx.opts.zone)) or nil
	local function hold(line)
		line.elsewhere = away
		local manual = line.item and E.holdFor and E.holdFor(line.item)
		if not ctx.known and (away or (manual and not ctx.direct)) then line.noAuto = true end
		lines[#lines + 1] = line
	end
	local function add(key, guess, w)
		if seen[key] then return end
		seen[key] = true
		added = added + 1
		hold({ service = E.SERVICE, item = key, module = E.MODULE, guess = guess or nil, mats = mats,
			slot = w and w.slot, amount = w and w.amount })
	end
	for _, key in ipairs(linked) do add(key) end
	local wishes = E.readAll(#linked > 0 and rest or ctx.raw)
	-- one enchant, or none made out piece by piece: the whole line read as one, as before
	if #wishes <= 1 then wishes = (#linked > 0) and wishes or { wish } end
	local slot
	for _, w in ipairs(wishes) do
		-- "boots: speed and stamina": the slot carries over when the enchant exists there
		if not w.slot and slot and w.effect then
			local try = { slot = slot, effect = w.effect, tier = w.tier, amount = w.amount }
			if E.resolve(try, known or {}) or E.resolve(try, E.CATALOG) then w = try end
		end
		slot = w.slot or slot
		local key, guess = E.find(w, known)
		if key then add(key, guess, w) end
	end
	if added > 0 then return end
	local key
	-- an enchant we have no word for, asked by the name it has in our book
	for _, r in ipairs(known or {}) do
		if r.phrase and T.hasWord(t, r.phrase) then key = r.key break end
	end
	hold({ service = E.SERVICE, item = key, module = E.MODULE, mats = mats, slot = wish.slot, amount = wish.amount })
end


-- The recipes of `list` that fit a free text (name, description, slot, stat, number), best first, at most `max`.
-- An empty text gives the list as it is. Used by the order picker.
function E.search(text, list, max)
	local t = T.normalize(text or "")
	local out = {}
	if not t:find("%w") then
		for i = 1, math.min(#list, max or #list) do out[i] = list[i] end
		return out
	end
	local wish, rest = E.read(t)
	local scored = {}
	for order, r in ipairs(list) do
		local score = 0
		local fit = slotFit(wish, r)
		if wish.slot and fit == 0 then score = -1000 end
		if wish.slot and fit == 2 then score = score + 30 elseif wish.slot and fit == 1 then score = score + 10 end
		local amount = r.amount
		if wish.effect then
			if r.effect == wish.effect then score = score + 40
			elseif r.alt and r.alt.effect == wish.effect then score, amount = score + 35, r.alt.amount end
		end
		if wish.amount and amount == wish.amount then score = score + 30 end
		if wish.tier and r.tier == wish.tier then score = score + 15 end
		-- what is left of the text, word by word, anywhere in the name or the description ("crus" finds Crusader)
		r.hay = r.hay or T.normalize((r.name or "") .. " " .. (r.desc or ""))
		for tok in rest:gmatch("%S+") do
			if #tok >= 2 and not tok:match("^%d+$") and r.hay:find(tok, 1, true) then score = score + 8 end
		end
		if score > 0 then scored[#scored + 1] = { r = r, score = score, order = order } end
	end
	table.sort(scored, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.order < b.order
	end)
	for i = 1, math.min(#scored, max or #scored) do out[i] = scored[i].r end
	return out
end

-- A ticket line for a recipe picked by hand. who = "customer" | "seller" | nil (who brings the materials).
function E.line(key, who)
	local slot = E.split(key or "")
	return { service = E.SERVICE, item = key, module = E.MODULE, mats = (who == "customer" or who == "seller") and who or nil,
		slot = slot ~= "" and slot or nil }
end

P.AddMatcher(E.MODULE, E.match)
