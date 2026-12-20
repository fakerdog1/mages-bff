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
local STRONG = { "crusader", "crusder", "cruasder", "crusdaer", "crusadr", "crusador",
	"fiery weapon", "fiery", "firey", "fierry", "firery", "fiey weapon", "firy", "feiry", "fairy weapon",
	"lifestealing", "lifesteal", "life stealing", "life steal", "icy chill", "demonslaying",
	"beastslayer", "beastslaying", "unholy weapon", "winter s might", "arme flamboyante", "frisson glacial",
	"tueur de demons",
	-- WoW Forever's own ("need insight pls"). Not "wisdom" (a paladin blessing) nor "récupération" (an everyday word).
	"insight", "clairvoyance", "recovery", "revelation", "dismantle", "demantelement", "spellblasting", "spell blasting",
	"explosion de sort", "lotus claw", "griffe du lotus", "retricutioner", "electrocution vengeresse", "living stats",
	"caracteristiques vivantes", "law of nature", "loi de la nature", "grand crusader", "grand croise", "grand sorcerer",
	"grand sorcier", "grand arcanist", "grand arcaniste", "grand inquisitor", "grand inquisiteur" }
-- The same in a whisper only: in public chat "crusade" is a guild, or the people of the Scarlet Monastery, and
-- "fairy" (for "fiery") a pet or a toy. FAIRY: what makes it one in a whisper too.
local STRONG_DIRECT = { "crusade", "fairy" }
local FAIRY = { "fairy dragon", "fairy dragons", "fairy dust", "fairy tale", "fairy tales", "fairy tail", "fairy wing", "fairy wings", "fairy fire", "fairy pet" }
-- Public lines that sell or recruit: not a request for us.
local SELL = { "wts", "wtt", "selling", "sell", "sells", "offering", "lfm", "lfw", "lf work", "looking for work", "here", "service", "services", "available",
	"recruit", "recruiting", "guild", "vends", "vend", "vente", "propose", "recrute", "recrutement", "guilde",
	-- another enchanter offering ("I can enchant +7 agi for you"), and talk about enchants ("what enchant is best, crusader or fiery?")
	"i can enchant", "i can do", "what enchant", "which enchant", "what enchants", "which enchants", "is best", "is better", "worth it",
	"je peux enchanter", "quel enchantement", "quel enchant" }
-- Buying a formula, materials or a rod, looking for the trainer, disenchanting: not an enchant to cast.
local NOT_REQUEST = { "formula", "formulas", "recipe", "recipes", "formule", "formules", "recette", "recettes",
	"enchanting mats", "enchant mats", "ench mats", "enchanting materials", "enchanting trainer", "enchant trainer",
	"trainer", "maitre des enchanteurs", "righteous orb", "righteous orbs", "mystic insight", "rod", "batonnet", "disenchant",
	"disenchanter", "disenchanting", "desenchanter", "desenchante", "desenchantement", "arcanum", "to de" }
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
-- ... and by one of these, time: "back in 2 min".
for w in ("min mins minute minutes sec secs second seconds hour hours hr hrs minuten heure heures"):gmatch("%S+") do MONEY[w] = true end

BFF.Parser.AddFrenchHints({ "enchanteur", "enchanteuse", "enchantement", "enchantements", "brassards", "plastron",
	"bottes", "gants", "bouclier", "compos", "agilite", "esprit" })

-- Slots. The two-handed words are looked for first and taken out, so their "2" is not read as a number and their
-- "weapon" / "mains" not as another slot. Longer wordings first.
local TWO_HAND = { "2h weapon", "2h weapons", "2h wep", "2 handed weapon", "two handed weapon", "2 handed", "two handed",
	"2 hand", "two hand", "2hander", "2h", "arme a deux mains", "arme a 2 mains", "arme 2m", "arme 2 mains", "deux mains",
	"2 mains", "2m", "staff", "baton" }
local SLOTS = {
	{ "weapon", { "weapon", "weapons", "wep", "weap", "wpn", "wepon", "weapone", "weappon", "1h", "one hand", "main hand",
		"mainhand", "mh", "sword", "dagger", "mace", "axe", "arme", "armes", "epee", "dague",
		"masse", "hache", "main droite" } },
	-- what is held in the off hand (an orb, a tome). A weapon enchant asked for "offhand" is still a weapon enchant
	-- (slotFit below).
	{ "offhand", { "off hand", "offhand", "oh", "held in off hand", "objet en main gauche", "main gauche", "tenu en main gauche" } },
	{ "neck", { "necklace", "necklaces", "neck", "amulet", "amulets", "ammy", "collier", "colliers", "amulette", "cou" } },
	{ "bracer", { "bracer", "bracers", "bracelet", "bracelets", "bracres", "bracor", "bracors", "wrist", "wrists", "wristguard", "wristguards", "wristband", "wristbands", "wrist guards", "brassards", "brassard", "poignets",
		"poignet" } },
	{ "chest", { "chest", "chestpiece", "robe", "robes", "tunic", "breastplate", "torse", "plastron", "poitrine" } },
	{ "cloak", { "cloak", "cloaks", "cloack", "clok", "cape", "capes" } },
	{ "boots", { "boots", "boot", "feet", "foot", "shoes", "bottes", "botte", "pieds" } },
	{ "gloves", { "gloves", "glove", "hands", "gants", "gant", "mains" } },
	{ "shield", { "shield", "shields", "sheild", "bouclier", "boucliers" } },
}
-- Places no enchanter can enchant. Named in a request ("+5 str ring"), they are a slot of their own that no recipe
-- fits, so the request is never taken for the same enchant on another piece ("+5 str" on bracers).
local OTHER_SLOTS = { "ring", "rings", "trinket", "trinkets", "helm", "helmet", "head", "legs",
	"leggings", "pants", "shoulder", "shoulders", "belt", "waist", "anneau", "anneaux", "bague", "bagues",
	"bijou", "casque", "tete", "jambes", "jambieres", "pantalon", "epaules", "epaulieres", "ceinture" }
E.SLOT_NAME = {
	en = { weapon = "weapon", ["2h"] = "2H weapon", chest = "chest", bracer = "bracer", gloves = "gloves", boots = "boots",
		cloak = "cloak", shield = "shield", offhand = "off-hand", neck = "necklace", other = "other item" },
	fr = { weapon = "arme", ["2h"] = "arme 2M", chest = "plastron", bracer = "brassards", gloves = "gants", boots = "bottes",
		cloak = "cape", shield = "bouclier", offhand = "main gauche", neck = "collier", other = "autre objet" },
}

-- Effects: id, English label, French label, wordings. The order matters: the first wording found wins, so the
-- precise ones ("fire resistance", "spell power") stand before the general ones ("resistance", "damage").
-- weapon = true: an enchant for any weapon, one- or two-handed.
local EFFECTS = {
	-- WoW Forever's own. A longer name starts earlier in the text, so "grand crusader" is never read as Crusader.
	{ "grandcrusader", "Grand Crusader", "Grand croisé", { "grand crusader", "grand crus", "grand croise" }, weapon = true },
	{ "grandsorcerer", "Grand Sorcerer", "Grand sorcier", { "grand sorcerer", "grand sorc", "grand sorcier" }, weapon = true },
	{ "grandarcanist", "Grand Arcanist", "Grand arcaniste", { "grand arcanist", "grand arcaniste" } },
	{ "grandinquisitor", "Grand Inquisitor", "Grand Inquisiteur", { "grand inquisitor", "grand inquisiteur" } },
	{ "spellblasting", "Spellblasting", "Explosion de sort", { "spellblasting", "spell blasting", "spellblast", "explosion de sort" } },
	{ "dismantle", "Dismantle", "Démantèlement", { "dismantle", "dismantling", "demantelement" }, weapon = true },
	{ "insight", "Insight", "Clairvoyance", { "insight", "clairvoyance" }, weapon = true },
	{ "recovery", "Recovery", "Récupération", { "recovery", "recuperation" }, weapon = true },
	{ "revelation", "Revelation", "Révélation", { "revelation" }, weapon = true },
	{ "livingstats", "Living Stats", "Caractéristiques vivantes", { "living stats", "living stat", "caracteristiques vivantes" } },
	{ "retricutioner", "Retricutioner", "Électrocution vengeresse", { "retricutioner", "electrocution vengeresse" } },
	{ "lawofnature", "Law of Nature", "Loi de la nature", { "law of nature", "loi de la nature" } },
	{ "lotusclaw", "Lotus Claw", "Griffe du lotus", { "lotus claw", "griffe du lotus" } },
	{ "wisdom", "Wisdom", "Sagesse", { "wisdom", "sagesse" } },
	{ "arcanepower", "arcane damage", "dégâts des arcanes", { "arcane power", "arcane damage", "arcane dmg", "pouvoir des arcanes",
		"puissance des arcanes", "degats des arcanes" } },
	{ "holypower", "holy damage", "dégâts sacrés", { "holy power", "holy damage", "holy dmg", "puissance sacree", "degats sacres" } },
	{ "naturepower", "nature damage", "dégâts de nature", { "natural power", "nature power", "nature damage", "nature dmg",
		"puissance naturelle", "degats de nature" } },
	{ "crusader", "Crusader", "Croisé", { "crusader", "crusaders", "crus", "crusder", "cruasder", "crusdaer", "crusadr", "crusador", "crusade",
		"croise" }, weapon = true },
	{ "fiery", "Fiery Weapon", "Arme flamboyante", { "fiery weapon", "fiery", "firey", "fierry", "firery", "fiey weapon", "firy", "feiry", "fairy weapon", "fairy", "arme flamboyante", "flamboyante" }, weapon = true },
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
	{ "fireres", "fire resistance", "résistance au feu", { "fire resistance", "resistance to fire", "fire resist", "fire res", "resistance au feu", "resist feu" } },
	{ "frostres", "frost resistance", "résistance au givre", { "frost resistance", "resistance to frost", "frost resist", "frost res", "resistance au givre", "resist givre" } },
	{ "natureres", "nature resistance", "résistance à la nature", { "nature resistance", "resistance to nature", "nature resist", "nature res",
		"resistance a la nature", "resist nature" } },
	{ "shadowres", "shadow resistance", "résistance à l'ombre", { "shadow resistance", "resistance to shadow", "shadow resist", "shadow res",
		"resistance a l ombre", "resist ombre" } },
	{ "allres", "all resistances", "toutes résistances", { "all resistances", "all resistance", "all resist", "all res",
		"resistance", "resistances", "resist", "resists", "all res", "res" } },
	{ "firepower", "fire damage", "dégâts de feu", { "fire power", "fire damage", "fire dmg", "puissance du feu", "degats de feu" } },
	{ "frostpower", "frost damage", "dégâts de givre", { "frost power", "frost damage", "frost dmg", "puissance du givre", "degats de givre" } },
	{ "shadowpower", "shadow damage", "dégâts d'ombre", { "shadow power", "shadow damage", "shadow dmg", "puissance de l ombre",
		"degats d ombre" } },
	{ "healing", "healing", "soins", { "healing power", "healing", "heal", "heals", "puissance de guerison", "pouvoir de guerison",
		"guerison", "soins", "soin" } },
	{ "spellpower", "spell power", "puissance des sorts", { "spell power", "spellpower", "spell damage", "spell dmg", "spelldmg",
		"sp", "damage and healing", "spell damage and healing", "puissance des sorts", "degats des sorts", "puissance de sort",
		"puissance magique", "degats et les soins", "degats et soins" } },
	{ "mp5", "mana per 5s", "mana par 5s", { "mana regeneration", "mana regen", "mp5", "mana per 5s", "mana per 5 sec",
		"mana per 5sec", "mana per 5 seconds", "mana per 5", "mana every 5s", "mana every 5 sec", "mana every 5",
		"mana par 5s", "mana par 5 sec", "mana toutes les 5", "regeneration de mana", "regen mana" } },
	{ "stats", "all stats", "toutes caractéristiques", { "all stats", "stats", "stat", "toutes les caracteristiques",
		"caracteristiques", "caracs", "carac", "toutes les stats" } },
	{ "strength", "strength", "force", { "strength", "str", "stre", "strenght", "strengh", "force" } },
	{ "agility", "agility", "agilité", { "agility", "agi", "agy", "agil", "agillity", "agilty", "agilite", "dex", "dexterity", "dexterite", "dext" } },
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
	-- not a bare "hate": "i hate enchanting" is an English whisper
	{ "haste", "haste", "hâte", { "haste", "attack speed", "hate mineure", "hate mineur", "vitesse d attaque" } },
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
	{ "inferior", { "inferior", "mediocre", "mediocres" } },
	{ "minor", { "minor", "mineur", "mineure", "mineurs", "mineures" } },
	{ "lesser", { "lesser", "inferieur", "inferieure", "inferieurs", "inferieures" } },
	{ "greater", { "greater", "superieur", "superieure", "superieurs", "superieures" } },
	{ "superior", { "superior", "superiour", "superier", "supirior", "superoir", "suprior", "excellent", "excellente", "excellents", "excellentes", "remarquable" } },
	{ "major", { "major", "majeur", "majeure", "majeurs", "majeures" } },
	{ "mighty", { "mighty", "puissant", "puissante" } },
	{ "advanced", { "advanced", "avance", "avancee" } },
}
-- Keep tier priority in list order even when two different tiers occur.
local tierWords, tierOf = {}, {}
for _, tier in ipairs(TIERS) do
	for _, word in ipairs(tier[2]) do
		tierWords[#tierWords + 1], tierOf[word] = word, tierOf[word] or tier
	end
end
local TIER_NAME = {
	en = { inferior = "inferior", minor = "minor", lesser = "lesser", greater = "greater", superior = "superior", major = "major", mighty = "mighty",
		advanced = "advanced" },
	fr = { inferior = "médiocre", minor = "mineur", lesser = "inférieur", greater = "supérieur", superior = "excellent", major = "majeur",
		mighty = "puissant", advanced = "avancé" },
}
local RANK = { inferior = 0, minor = 1, lesser = 2, [""] = 3, advanced = 4, greater = 4, superior = 5, major = 6, mighty = 6 }

-- Short forms of the tiers ("gr str", "sup striking", "min stam"). They are common words too ("sup", "5 min"), so
-- they count only with a word after them, not after a number, and "sup" not as the first word of the line.
-- "inf" and "lsr" mean nothing else, so they count anywhere. In a French line "inf" is "inférieur", which is Lesser.
local ABBR = { gr = "greater", gtr = "greater", grt = "greater", sup = "superior", min = "minor", maj = "major" }
local ABBR_ANY = { inf = "inferior", lsr = "lesser" }
local STARTS = {} -- the first words of the stats: "sup impact" is superior, "sup man" is a greeting
for _, e in ipairs(EFFECTS) do for _, p in ipairs(e[4]) do STARTS[p:match("^%S+")] = true end end
local function expand(w)
	if not (w:find(" g[rt][rt]? ") or w:find(" sup ", 1, true) or w:find(" min ", 1, true) or w:find(" maj ", 1, true)
		or w:find(" inf ", 1, true) or w:find(" lsr ", 1, true)) then return w end
	local toks = {}
	for tok in w:gmatch("%S+") do toks[#toks + 1] = tok end
	for i, tok in ipairs(toks) do
		local full = ABBR[tok]
		if ABBR_ANY[tok] then toks[i] = (tok == "inf" and T.hasAny(w, P.french)) and "inferieur" or ABBR_ANY[tok]
		elseif full and toks[i + 1] and not (toks[i - 1] or ""):match("^%d+$") and not (tok == "sup" and i == 1 and not STARTS[toks[i + 1]]) then toks[i] = full end
	end
	return " " .. table.concat(toks, " ") .. " "
end

-- The earliest of `words` in w: the text without it, the word. Ties go to the word listed first.
-- (The lists are indexed by their words, Text.lua: one look per word of the line, not one search per entry.)
local function take(w, words)
	local best, bestWord = T.earliest(w, words)
	if not best then return w, nil end
	return w:sub(1, best) .. w:sub(best + #bestWord + 2), bestWord
end
-- The same for one word.
local function takeWord(w, word)
	local best = w:find(" " .. word .. " ", 1, true)
	if not best then return w, nil end
	return w:sub(1, best) .. w:sub(best + #word + 2), word
end
-- Every wording of every effect in one list, in the order of EFFECTS (the precise ones first), and the same for the
-- slots: EFFECT_OF[i] / SLOT_OF[i] = whose wording the i-th is.
local EFFECT_WORDS, EFFECT_OF, SLOT_WORDS, SLOT_OF = {}, {}, {}, {}
for _, e in ipairs(EFFECTS) do
	for _, p in ipairs(e[4]) do EFFECT_WORDS[#EFFECT_WORDS + 1] = p EFFECT_OF[#EFFECT_WORDS] = e[1] end
end
for _, sl in ipairs(SLOTS) do
	for _, sw in ipairs(sl[2]) do SLOT_WORDS[#SLOT_WORDS + 1] = sw SLOT_OF[#SLOT_WORDS] = sl[1] end
end

-- Misspellings nobody listed ("agily", "strenth", "braser"). The distance between two words: letters added,
-- dropped or changed, two neighbours swapped counting once.
local distance = T.distance
E.distance = distance
-- The words a misspelling may stand for: the one-word wordings of five letters and more. Every word any list
-- knows is left alone ("stats" is never "stam").
local VOCAB, KNOWN_WORD = { effect = {}, slot = {}, tier = {} }, {}
local function learn(words, class, id)
	for _, word in ipairs(words) do
		for part in word:gmatch("%S+") do KNOWN_WORD[part] = true end
		if class and not word:find(" ", 1, true) and #word >= 5 then
			local v = { word = word, id = id }
			VOCAB[class][#VOCAB[class] + 1] = v
			-- by first letter: a misspelling keeps its first letter
			local b = word:byte(1)
			VOCAB[class][-b] = VOCAB[class][-b] or {}
			table.insert(VOCAB[class][-b], v)
		end
	end
end
for _, e in ipairs(EFFECTS) do learn(e[4], "effect", e[1]) end
for _, s in ipairs(SLOTS) do learn(s[2], "slot", s[1]) end
for _, tier in ipairs(TIERS) do learn(tier[2], "tier", tier[1]) end
learn({ "might", "great", "super", "miner", "miners", "mayor", "manor", "mirror", "letter", "lessen", "create" }) -- words of their own, no tier written wrongly
learn(TWO_HAND) learn(OTHER_SLOTS) learn(ENCH_WORDS) learn({ "black" }) -- "black gloves" is not "block"
-- The effect or slot a misspelt word of w stands for, and that word. One slip in a word of five or six letters,
-- two in a longer one; the first letter must be right, and two different answers at the same distance mean none.
-- What one word is near to is worked out once and remembered (chat repeats its words): NEAR[class][word] = the
-- wordings within reach, in the order of the lists, each { id, distance, wording }; false for none.
local NEAR, nearCount = { effect = {}, slot = {}, tier = {} }, 0
local function near(tok, class)
	local hits = NEAR[class][tok]
	if hits ~= nil then return hits end
	hits = false
	local len = #tok
	for _, v in ipairs(VOCAB[class][-tok:byte(1)] or {}) do
		local vl = #v.word
		local allowed = vl >= 7 and 2 or 1
		if vl - len <= allowed and len - vl <= allowed then
			local d = distance(tok, v.word, allowed)
			if d <= allowed then
				hits = hits or {}
				hits[#hits + 1] = { v.id, d, v.word }
			end
		end
	end
	if nearCount >= 3000 then NEAR, nearCount = { effect = {}, slot = {}, tier = {} }, 0 end
	NEAR[class][tok], nearCount = hits, nearCount + 1
	return hits
end
local function fuzzy(w, class)
	local found, foundWord, foundDist, clash, meant
	for tok in w:gmatch("%a+") do
		if #tok >= 5 and not KNOWN_WORD[tok] then
			local hits = near(tok, class)
			if hits then
				for i = 1, #hits do
					local h = hits[i]
					local d = h[2]
					if not found or d < foundDist then found, foundWord, foundDist, clash, meant = h[1], tok, d, false, h[3]
					elseif d == foundDist and h[1] ~= found then clash = true end
				end
			end
		end
	end
	if clash then return nil end
	return found, foundWord, meant
end

-- "3 agi to back", "all res on my back", "enchant back": the cloak. Not "im back", "back in 5", "port back to sw":
-- it counts only beside a stat, a strength, a number, "my" / "on" or the word enchant.
local BACK_NEAR, NOT_BACK = {}, { of = true, to = true, from = true, home = true, soon = true, up = true, later = true, min = true, mins = true }
for _, e in ipairs(EFFECTS) do
	for _, w in ipairs(e[4]) do for part in w:gmatch("%S+") do if #part > 1 and part ~= "per" and part ~= "to" and part ~= "of" and part ~= "de" and part ~= "la" then BACK_NEAR[part] = true end end end
end
for _, tier in ipairs(TIERS) do for _, w in ipairs(tier[2]) do BACK_NEAR[w] = true end end
for _, w in ipairs(ENCH_WORDS) do BACK_NEAR[w] = true end
local BACK_LEAD = { my = true, on = true, ["for"] = true, to = true, the = true }
local IM_BACK = { im = true, m = true, am = true, be = true, is = true, are = true, was = true, come = true, came = true, coming = true, go = true, going = true, got = true,
	get = true, right = true, just = true, welcome = true, brb = true, when = true }
local function backIsCloak(w)
	if not w:find(" back ", 1, true) then return w end
	local toks = {}
	for tok in w:gmatch("%S+") do toks[#toks + 1] = tok end
	for i, tok in ipairs(toks) do
		if tok == "back" then
			local a, b, c = toks[i - 1] or "", toks[i + 1] or "", toks[i + 2] or ""
			local away = NOT_BACK[b] or IM_BACK[a] or ((b == "in" or b == "at") and (c:find("^%d") or c == "a" or c == "few"))
				or (b:find("^%d") and (c == "" or c:find("^min") or c:find("^sec") or c == "m" or c == "s"))
			if not away and (BACK_NEAR[a] or BACK_LEAD[a] or a:find("^%d+$") or BACK_NEAR[b] or (b:find("^%d+$") and BACK_NEAR[c])) then toks[i] = "cloak" end
		end
	end
	return " " .. table.concat(toks, " ") .. " "
end

-- the words of a strength, and the first words of the weapon enchants that go by a name ("fiery", "crusader")
local TIER_WORD, NAME_WORD = {}, {}
for _, tier in ipairs(TIERS) do for _, w in ipairs(tier[2]) do TIER_WORD[w] = true end end
for a in pairs(ABBR) do TIER_WORD[a] = true end
for a in pairs(ABBR_ANY) do TIER_WORD[a] = true end
for _, e in ipairs(EFFECTS) do if e.weapon then for _, w in ipairs(e[4]) do NAME_WORD[w:match("^%S+")] = true end end end

-- Reads a normalized text. Returns { slot = , effect = , tier = , amount = } (each may be nil) and what is left of
-- the text once those words are taken out.
-- "what mats 4 inf stam chest", "how much 4 fiery": that 4 is "for". Not before the stat itself ("got mats 4 stam
-- bracers"), where it may as well be the number.
local FOR_LEAD = { mats = true, mat = true, materials = true, much = true, price = true, cost = true, compos = true }
local function fourIsFor(w)
	if not w:find(" 4 ", 1, true) then return w end
	return (w:gsub(" (%a+) 4 (%S+)", function(lead, after)
		if FOR_LEAD[lead] and (after:find("^%d") or TIER_WORD[after] or NAME_WORD[after]) then return " " .. lead .. " for " .. after end
	end))
end
local function prep(t)
	local w = t
	if t:find("%d") then
		w = fourIsFor(P.withoutLevel(t))
		w = w:gsub(" (%d+)(%a%a+)", " %1 %2") -- "5str" -> "5 str"; keep "2h" and "50g"
		if w:find(" hit ", 1, true) then
			w = w:gsub(" (%d+) hit ", " %1 hit chance "):gsub(" hit (%d+) ", " hit chance %1 ")
		end
	end
	if w:find(" armor ", 1, true) then w = w:gsub(" chest armor ", " chest "):gsub(" body armor ", " chest ") end
	return expand(backIsCloak(w))
end
-- The name of an enchant that exists for one piece only: Impact is for two-handers, Striking for one-handers.
local IMPLIES = { impact = "2h", striking = "weapon" }
-- A normalized token starts with a digit or a lowercase ASCII letter.
local NINE = string.byte("9")
local function read(w)
	local wish, word = {}, nil
	w, word = take(w, TWO_HAND)
	if word then wish.slot = "2h" end
	-- the effect named first in the text; at the same place, the wording listed first (the precise one)
	local at, phrase, which = T.earliest(w, EFFECT_WORDS)
	if phrase then wish.effect, w = EFFECT_OF[which], w:sub(1, at) .. w:sub(at + #phrase + 2)
	else
		-- no effect in any spelling we list: one written wrongly ("agily")
		local id, tok, meant = fuzzy(w, "effect")
		if id then wish.effect, w, phrase = id, takeWord(w, tok), meant end
	end
	if not wish.slot then
		local best, bestWord, whichSlot = T.earliest(w, SLOT_WORDS)
		if bestWord then wish.slot, w = SLOT_OF[whichSlot], w:sub(1, best) .. w:sub(best + #bestWord + 2)
		else
			-- a piece no enchanter can work on, or a slot written wrongly
			local rest, other = take(w, OTHER_SLOTS)
			if other then wish.slot, w = "other", rest
			else
				local id, tok = fuzzy(w, "slot")
				if id then wish.slot, w = id, takeWord(w, tok) end
			end
		end
	end
	if phrase and IMPLIES[phrase] and (not wish.slot or wish.slot == "weapon") then wish.slot = IMPLIES[phrase] end
	local tierWord = T.hasAny(w, tierWords)
	if tierWord then
		local tier = tierOf[tierWord]
		wish.tier, w = tier[1], take(w, tier[2])
	end
	if wish.effect and not wish.tier then -- "supewrior impact"
		local id, tok = fuzzy(w, "tier")
		if id then wish.tier, w = id, takeWord(w, tok) end
	end
	-- what they call it: "can't do superior impact", not "can't do 2H weapon +9 damage"
	if phrase and IMPLIES[phrase] then wish.called = (wish.tier and wish.tier .. " " or "") .. phrase end
	local words = T.scan(w).tok
	for i, tok in ipairs(words) do
		if tok:byte() <= NINE and tok:match("^%d+$") and not MONEY[words[i + 1] or ""] then
			local n = tonumber(tok)
			if n >= 1 and n <= 200 then wish.amount = n break end
		end
	end
	-- "Enchant Cloak - Defense" gives armor; only bracers get real defense
	if wish.effect == "defense" and wish.slot == "cloak" then wish.effect = "armor" end
	return wish, w
end
-- One line is read several times on its way (is it an order, which pieces, each part of it): what a text reads as is
-- remembered, and every caller gets a wish of its own to change.
-- Cache the prepared text so the whole-line and split readers share the same parse.
local prepared, READ, readCount = {}, {}, 0
local function prepare(t)
	local w = prepared[t]
	if not w then
		w = prep(t)
		if readCount >= 400 then prepared, READ, readCount = {}, {}, 0 end
		prepared[t], readCount = w, readCount + 1
	end
	return w
end
function E.read(t, prepped)
	local w = prepped and t or prepare(t)
	local m = READ[w]
	if not m then
		local wish, left = read(w)
		m = { wish, left }
		if readCount >= 400 then prepared, READ, readCount = {}, {}, 0 end
		READ[w], readCount = m, readCount + 1
	end
	local wish = m[1]
	return { slot = wish.slot, effect = wish.effect, tier = wish.tier, amount = wish.amount, called = wish.called }, m[2]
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

-- Every enchant of the game, read once: E.CATALOG (list), E.AMOUNT[key] = the number customers quote.
-- A fourth field is the stat a named enchant gives ("Spellblasting": +65 spell power), for "+65 sp on 2h".
E.AMOUNT, E.CATALOG = {}, {}
for _, c in ipairs(E.CATALOG_NAMES) do
	local e = E.parseName(c[1])
	if e then
		e.amount, e.id = c[2], c[3]
		if c[4] and c[4] ~= e.effect then e.alt = { effect = c[4], amount = c[2] } end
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

-- Build all effect buckets together, preserving priority and alternate effects.
-- The live book is replaced whenever the seller scans or learns a recipe.
local OF = setmetatable({}, { __mode = "k" })
local NONE = {}
local function indexBook(list)
	local c = OF[list]
	if c and c.n == #list then return c end
	c = { n = #list, by = {}, id = {}, name = {}, key = {}, phrases = {} }
	local function append(effect, r)
		if not effect then return end
		local part = c.by[effect]
		if not part then part = {} c.by[effect] = part end
		part[#part + 1] = r
	end
	for _, r in ipairs(list) do
		append(r.effect, r)
		if r.alt and r.alt.effect ~= r.effect then append(r.alt.effect, r) end
		if r.key then c.key[r.key] = r end
		if r.id and not c.id[r.id] then c.id[r.id] = r.key end
		if r.name and not c.name[r.name] then c.name[r.name] = r.key end
		if r.phrase then c.phrases[#c.phrases + 1] = r end
	end
	OF[list] = c
	return c
end
local function of(list, effect)
	if not list then return NONE end
	if effect == nil then return list end
	return indexBook(list).by[effect] or NONE
end
function E.IndexBook(list)
	OF[list], OF[E.CATALOG] = nil, nil
	indexBook(E.CATALOG)
	indexBook(list)
end
E.of = of
local function slotFit(wish, r)
	if not wish.slot or wish.slot == r.slot then return 2 end
	-- "crusader offhand": the weapon in their off hand
	if wish.slot == "offhand" and r.slot == "weapon" then return 2 end
	local weapons = (wish.slot == "weapon" or wish.slot == "2h") and (r.slot == "weapon" or r.slot == "2h")
	if not weapons then return 0 end
	-- Crusader on a two-hander is the same enchant; "+9 dmg weapon" for a two-hander is a guess
	if r.slot == "weapon" and EFFECT[r.effect] and EFFECT[r.effect].weapon then return 2 end
	return 1
end
local function power(r, amount) return (amount or r.amount or 0) + (RANK[r.tier] or 3) / 100 end

-- The recipe of `list` that answers the wish, and whether it is only our best guess. Nil when nothing fits.
-- Third: the piece and the stat are the very ones they named, only not how strong ("stam on boots"), and the list has
-- several strengths. With ours that is an order, whichever they mean: the best is linked to them.
function E.resolve(wish, list)
	if not wish.effect then return nil end
	local specified = wish.amount ~= nil or wish.tier ~= nil
	local best, bestScore, count, same, nearest = nil, -1, 0
	for _, r in ipairs(of(list, wish.effect)) do
		local fit = slotFit(wish, r)
		-- the recipe answers by its name, or by what its description says it does
		local viaAlt = r.effect ~= wish.effect and r.alt ~= nil and r.alt.effect == wish.effect
		if fit > 0 and (r.effect == wish.effect or viaAlt) then
			local amount = r.amount
			if viaAlt then amount = r.alt.amount end
			local exact = true
			if wish.amount and amount then exact = amount == wish.amount
			elseif specified then exact = wish.tier ~= nil and r.tier == wish.tier end
			local score = (exact and 4 or 0) + fit -- exact beats slot fit; 6 = exact in the wished slot
			-- Keep list order for exact ties. With no requested strength use the
			-- strongest, and for an unavailable strength use the nearest.
			if score >= bestScore then
				local d = wish.amount and amount and math.abs(amount - wish.amount) or nil
				if score > bestScore then
					best, bestScore, count, nearest = r, score, 1, d
					same = score == 6 and wish.slot ~= nil and r.effect == wish.effect
				else
					count = count + 1
					same = same and r.effect == wish.effect and r.slot == best.slot
					if not specified then
						if power(r, amount) > power(best) then best = r end
					elseif not exact and ((d and (not nearest or d < nearest))
						or (d == nearest and power(r) > power(best))) then
						best, nearest = r, d
					end
				end
			end
		end
	end
	if not best then return nil end
	if specified then return best, count > 1 or bestScore < 6 end
	return best, count > 1 or bestScore < 6, same and count > 1 or nil
end

-- In how many strengths the enchant of a wish exists (all vanilla recipes): "cloak agility" comes in two.
function E.versions(wish)
	local n = 0
	for _, r in ipairs(of(E.CATALOG, wish.effect)) do
		if r.effect == wish.effect and slotFit(wish, r) == 2 then n = n + 1 end
	end
	return n
end

-- The recipe key for a wish: among the recipes we know, else among all vanilla enchants (we cannot do it then),
-- else a key built from the wish itself. Returns key, guess, known. Nil when the wish names no effect.
local findIn
-- The enchant a wish names: its key, whether that is only our guess, and whether it is in our book.
-- No piece named ("do you have +65 sp", "any spell power enchants?"): the pieces that carry that stat (with that
-- number, when they gave one), in our book and in any we know of, decide.
--   One piece: it is that piece, as if they had named it ("+65 sp" is Spellblasting, on a two-hander).
--   None, with a number: that number is what they asked for, and no enchant has it. Not a guess.
--   Several: whatever we pick is a guess (a necklace +6 is no answer to "+65 sp"), and a guess is never invited
--   for on our own (Desk, mayAct).
--   With a tier ("superior impact"), only the pieces that have it in that tier, when any has.
local function countPieces(wish, byTier, ...)
	local slots, list, n = {}, {}, 0
	for i = 1, select("#", ...) do
		for _, r in ipairs(of((select(i, ...)), wish.effect)) do
			local byName, byAlt = r.effect == wish.effect, r.alt ~= nil and r.alt.effect == wish.effect
			local amount = (byName and r.amount) or (byAlt and r.alt.amount) or nil
			if (byName or byAlt) and r.slot and r.slot ~= "" and not slots[r.slot]
				and (not wish.amount or amount == wish.amount) and (not byTier or r.tier == wish.tier) then
				slots[r.slot], n = true, n + 1
				list[n] = r.slot
			end
		end
	end
	return slots, n, list
end
function E.pieces(wish, ...)
	if wish.tier then
		local slots, n, list = countPieces(wish, true, ...)
		if n > 0 then return slots, n, list end
	end
	return countPieces(wish, false, ...)
end
-- Whether a number makes sense for this effect. It does not for an enchant that exists only as a plain name with
-- no number and no strength word: Fiery, Crusader, Lifestealing. (An effect no enchant has, or one that comes in
-- strengths such as Minor Speed, keeps its number: "+100 health chest", "4% speed boots".)
local function takesNumber(effect, known)
	local candidates = of(E.CATALOG, effect)
	if #candidates == 0 then return true end
	for _, r in ipairs(candidates) do
		if r.effect ~= effect or r.amount or (r.tier and r.tier ~= "") or (r.slot ~= "weapon" and r.slot ~= "2h") then
			return true
		end
	end
	for _, r in ipairs(of(known, effect)) do
		if (r.effect == effect and (r.amount or (r.tier and r.tier ~= ""))) or (r.alt and r.alt.effect == effect) then return true end
	end
	return false
end
local function findWish(wish, known, slots, n)
	if not wish.effect then return nil end
	-- "can i get 2 fiery", "3 crusaders": an enchant that has no number in it, so the number is how many they
	-- want, not a strength. It is that enchant, as if no number had been written.
	if wish.amount and wish.amount <= 9 and not takesNumber(wish.effect, known) then wish.count, wish.amount, slots = wish.amount, nil, nil end
	local several = false
	if not wish.slot then
		if not slots then slots, n = E.pieces(wish, known, E.CATALOG) end
		if n == 1 then
			for s in pairs(slots) do wish.slot, wish.implied = s, true end
		elseif n == 0 and wish.amount then
			return E.key(nil, wish.effect, "+" .. wish.amount), false, false
		else
			several = n > 1
		end
	end
	local key, guess, have = findIn(wish, known)
	if several and key then guess = true end
	return key, guess, have
end
function E.find(wish, known) return findWish(wish, known) end
function findIn(wish, known)
	-- "boots speed" is Enchant Boots - Speed, an enchant of its own, not a weaker word for Minor Speed: where the
	-- plain name exists and carries no number, a request without a tier names that one. Knowing only its
	-- neighbour is not knowing it. (Stats are different: "cloak agility" is any strength, see `vague`; written as the
	-- game names the recipe, "Enchant Cloak - Agility", it is that one all the same: wish.plain.)
	if wish.slot and not wish.amount and not wish.tier then
		for _, c in ipairs(of(E.CATALOG, wish.effect)) do
			if c.slot == wish.slot and c.effect == wish.effect and c.tier == "" and (wish.plain or not c.amount) then
				return c.key, false, (known and indexBook(known).key[c.key] ~= nil) or false
			end
		end
	end
	local mine, mineGuess, anyStrength = E.resolve(wish, known)
	-- (not when only the enchant implied the piece and nobody said "enchant": "WTB Beastslayer" may be the axe)
	if anyStrength and (not wish.implied or wish.asked) then mineGuess = false end
	if mine and not mineGuess then return mine.key, false, true end
	local any, anyGuess = E.resolve(wish, E.CATALOG)
	-- "boots speed" with two speed enchants in our book: ours to choose from, whatever vanilla had
	local specified = wish.amount ~= nil or wish.tier ~= nil
	if any and not anyGuess and (specified or not mine) then
		-- they asked for exactly this one; if we only know a neighbour, say so rather than swap it silently
		local have = known and indexBook(known).key[any.key]
		-- ours has another number here than in vanilla: the vanilla table does not speak for it
		local differs = have and wish.amount and have.amount and have.amount ~= wish.amount
		if not differs then return any.key, false, have ~= nil end
	end
	if mine then return mine.key, true, true end
	-- no number, nothing of ours on that piece with that stat: "can't do 2H weapon spell power" is sure, whichever
	-- of the game's they had in mind
	if any and anyGuess and not specified then return E.key(wish.slot, wish.effect, ""), false, false end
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
-- every word that starts something: an effect (E), a piece (S), a strength (N)
local MARK_WORDS, MARK_CLASS = {}, {}
do
	local function all(words, class)
		for _, word in ipairs(words) do MARK_WORDS[#MARK_WORDS + 1] = word MARK_CLASS[#MARK_WORDS] = class end
	end
	for _, e in ipairs(EFFECTS) do all(e[4], "E") end
	all(TWO_HAND, "S")
	all(OTHER_SLOTS, "S")
	for _, sl in ipairs(SLOTS) do all(sl[2], "S") end
	for _, tier in ipairs(TIERS) do all(tier[2], "N") end
end
-- Build the static phrase index at load time, before the first customer.
local markIndex = T.index(MARK_WORDS)
-- Splitting inside a clause requires an effect and a repeated class.
-- Count possible starts, including overlapping phrases, as an upper bound.
local starts = { E = {}, S = {}, N = {} }
for word, entries in pairs(markIndex.by) do
	for _, entry in ipairs(entries) do starts[MARK_CLASS[entry.i]][word] = true end
end
local function maySplit(w)
	local tok, effects, slots, numbers = T.scan(w).tok, 0, 0, 0
	for i = 1, #tok do
		local word = tok[i]
		if starts.E[word] then effects = effects + 1 end
		if starts.S[word] then slots = slots + 1 end
		if starts.N[word] or word:byte() <= NINE then numbers = numbers + 1 end
	end
	return effects > 1 or (effects == 1 and (slots > 1 or numbers > 1))
end
local function marks(w)
	local ev = {}
	local s = T.scan(w)
	local by, after = markIndex.by, {}
	for k = 1, s.n do
		local c = by[s.tok[k]]
		if c then
			local a = s.pos[k]
			for j = 1, #c do
				local e = c[j]
				-- (the same wording again only past the end of the one before, as a search from there finds it)
				if a - 1 >= (after[e.i] or 0) and T.at(w, a, e) then
					ev[#ev + 1] = { pos = a - 1, stop = a - 1 + e.len, class = MARK_CLASS[e.i] }
					after[e.i] = a - 1 + e.len
				end
			end
		end
	end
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
	if #ev < 2 then return ev end
	-- longest wording first at the same place; a word inside a longer one that was kept does not count twice
	table.sort(ev, function(a, b) if a.pos ~= b.pos then return a.pos < b.pos end return a.stop > b.stop end)
	local out, last = {}, 0
	for _, e in ipairs(ev) do
		if e.pos >= last then out[#out + 1] = e last = e.stop end
	end
	return out
end
local function cut(w)
	local events = marks(w)
	if #events < 2 then return { w } end
	local pieces, start, cur = {}, 1, {}
	local function close(at)
		pieces[#pieces + 1] = w:sub(start, at) .. " "
		start, cur = at, {}
	end
	for _, e in ipairs(events) do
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
local function readAll(raw, single)
	local text = tostring(raw or "")
	-- the game's own name for a recipe, dash and all ("Enchant Cloak - Agility"): that very recipe, not any strength
	if text:find("-", 1, true) then
		text = text:gsub("([Ee][Nn][Cc][Hh][Aa][Nn][Tt]%a*%s+[%w' \128-\255]-)%s*%-%s*(%a)", "%1 zzname %2")
	end
	if text:find("[,;&/|+]") then
		text = text:gsub("[,;&/|]", " zzcut "):gsub("%+%s", " zzcut "):gsub("%+(%a)", " zzcut %1")
	end
	local t = T.normalize(text)
	if not (t:find("zzcut ", 1, true) or t:find("zzname ", 1, true) or t:find(" and ", 1, true)
		or t:find(" et ", 1, true) or t:find(" plus ", 1, true)) then
		local w = prepare(t)
		if not maySplit(w) then
			-- The matcher has already read the same unlinked line.
			if single then return { single } end
			local wish = E.read(w, true)
			return wish.effect and { wish } or {}
		end
	end
	t = t:gsub(" and ", " zzcut "):gsub(" et ", " zzcut "):gsub(" plus ", " zzcut ")
	local wishes = {}
	for piece in (t .. "zzcut "):gmatch("(.-)zzcut ") do
		if piece:find("%S") then
			local byName = piece:find("zzname ", 1, true) ~= nil
			if byName then piece = piece:gsub("zzname ", "") end
			for _, part in ipairs(cut(prepare(" " .. piece:gsub("^ +", "")))) do
				local wish, left = E.read(part, true)
				local last = wishes[#wishes]
				if byName and wish.effect and wish.slot and not wish.tier and not wish.amount then wish.plain, byName = true, false end
				if wish.effect then wishes[#wishes + 1] = wish
				-- "stam to chest and boots", "8 stam on chest and bracers": the same for a second piece, when that
				-- piece can have it
				elseif last and wish.slot and last.slot and wish.slot ~= last.slot and not wish.amount and not wish.tier
					and T.wordCount(left) <= 2 and E.pieces({ effect = last.effect }, E.CATALOG)[wish.slot] then
					wishes[#wishes + 1] = { slot = wish.slot, effect = last.effect, tier = last.tier, amount = last.amount }
				end
			end
		end
	end
	return wishes
end

function E.readAll(raw) return readAll(raw) end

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

-- "LF enchanter mongoose": which one, in a word we do not know (Parser, P.unread).
function E.unread(t)
	return P.unread(t, function(w)
		if KNOWN_WORD[w] then return true end
		for _, e in ipairs(ENCH_WORDS) do if #w >= 5 and distance(w, e, 2) <= 2 then return true end end
	end)
end

-- Enchants called by a plain name, without a strength: enough on their own in a whisper. Not the everyday ones
-- ("speed", "spirit", "mining", "resistance", "intellect": a mage is asked for that buff; "str" and "stam" are short for too much).
local ALONE = { "stealth", "threat", "subtlety", "riding skill", "stats", "all stats", "spell power", "spellpower", "healing power", "mana regeneration",
	"mana regen", "natural power", "shadow power", "frost power", "fire power", "arcane power", "holy power", "fire resistance", "frost resistance",
	"shadow resistance", "nature resistance", "impact", "striking", "deflection", "absorption", "critical strike",
	"agility", "agi", "agy", "dex", "strength", "stamina", "camouflage", "puissance des sorts", "pouvoir de guerison" }

local AMOUNT_TALK = { "lot", "lots", "much", "enough", "more", "some", "beaucoup", "assez" } -- "do you have a lot of stamina"

-- The names of enchants that are in names of items too (Parser, P.plain).
local CLASH = { names = { "enchantment" }, own = {}, before = "scarlet argent mystic",
	about = function(t) return T.hasAny(t, ENCH_WORDS) ~= nil or E.mats(t) ~= nil end,
	stat = function(t) return E.read(t).effect ~= nil end }
do
	local seen = {}
	local function add(w)
		if not seen[w] and not w:find("weapon") and not w:find("^arme ") and not w:find(" .* ") then seen[w] = true CLASH.names[#CLASH.names + 1] = w end
	end
	for _, w in ipairs(STRONG) do add(w) end
	for _, e in ipairs(EFFECTS) do
		for _, w in ipairs(e[4]) do if e.weapon then add(w) else CLASH.own[w] = true end end
	end
end
-- "wtb boots of agility", "buying cloak of the stamina": a green item by its suffix, to buy. Not with a word about
-- enchanting or materials in the line.
local BUY = { "wtb", "buy", "buying", "achete", "achat" }
local function itemBySuffix(t)
	if not t:find(" of ", 1, true) or not T.hasAny(t, BUY) or CLASH.about(t) then return false end
	for piece, stat in t:gsub(" of the ", " of "):gmatch(" (%a+) of (%a+)") do
		if P.IsGear(piece) and STARTS[stat] then return true end
	end
	return false
end
-- A short public request can omit "enchant" when the amount, effect and
-- slot identify a real recipe. Leave gear names and extra qualifiers alone.
local function statOrder(ctx, t)
	if ctx.direct or ctx.rejected or not ctx.asks or ctx.n > 7 or not t:find("%d") then return end
	if ctx.raw:find("|Hitem:", 1, true) or ctx.raw:find("[", 1, true) then return end
	local bonus = ctx.raw:find("%+%s*%d")
	if not (t:find("^ lf ") or t:find("^ need ") or t:find("^ cherche ") or t:find("^ recherche ")
		or (bonus and t:find("^ wtb "))) then return end
	local wish, rest = E.read(t)
	-- A signed all-stats bonus only goes on chest. Don't infer a slot for individual stats.
	if not wish.slot and bonus and wish.effect == "stats" and (t:find("[ %d]stats? ") or t:find("[ %d]statr ")) then
		wish.slot = "chest"
	end
	if not (wish.slot and wish.effect and wish.amount) or wish.tier then return end
	rest = rest:gsub("^ %a+ ", " "):gsub(" pls $", " "):gsub(" svp $", " ")
	if not rest:match("^ %d+ $") then return end
	local recipe, guess = E.resolve(wish, E.CATALOG)
	if recipe and not guess then return wish end
end

local function whisperWish(ctx, t, whole, ench, named, linked)
	local wish
	-- a whisper that asks for a stat on a piece we enchant is an order without the word: "want +10 int on chest",
	-- and so is a stat with its number and no piece: "do you have +65 sp"
	local function asksForPiece()
		if not ctx.asks then return false end
		wish = wish or E.read(t)
		local what = (wish.slot and wish.slot ~= "other") or (not wish.slot and wish.amount)
		if not (wish.effect and what) then return false end
		if T.wordCount(t) <= 12 then return true end
		-- longer when it names several: "can i get superior stam for chest, advanced mining for gloves? ive got the mats"
		local n = 0
		for _, w in ipairs(E.readAll(whole)) do
			if w.effect and ((w.slot and w.slot ~= "other") or w.amount) then n = n + 1 end
		end
		return n >= 2 and T.wordCount(t) <= 12 * n
	end
	-- a short whisper naming a piece, a stat and how strong is an order without any other word: "superior stam
	-- chest", "+8 stam chest", "advanced mining gloves"; and so are the piece and the stat alone: "dex gloves"
	local function bareOrder()
		wish = wish or E.read(t)
		-- several at once: "7 agi gloves and 3 agi back"
		if ctx.n > 3 and ctx.n <= 20 and wish.effect and wish.slot then
			local n = 0
			for _, w in ipairs(E.readAll(whole)) do
				if w.effect and w.slot and w.slot ~= "other" and (w.tier or w.amount) then n = n + 1 end
			end
			if n >= 2 and ctx.n <= 4 * n then return true end
			if ctx.n > 5 then return false end
		end
		return wish.effect and wish.slot and wish.slot ~= "other" and (((wish.tier or wish.amount) and ctx.n <= 5) or ctx.n <= 3)
	end
	-- an enchant by its own name and another on its piece: "fiery weapon and movement speed on boots"
	local function severalNamed()
		if ctx.n > 20 then return false end
		local n = 0
		for _, w in ipairs(E.readAll(whole)) do
			-- with its piece, or one only a single piece can have ("fiery": a weapon)
			if w.effect and ((w.slot and w.slot ~= "other") or (not w.slot and select(2, E.pieces(w, E.CATALOG)) == 1)) then n = n + 1 end
		end
		return n >= 2 and ctx.n <= 4 * n
	end
	-- "superior impact", "can you do superior stamina?", "stealth?": an enchant by the name the game gives it, and no
	-- piece. Only when nothing else is said: "greater healing potion" is not for us.
	local function namedAlone()
		if ctx.n > 8 then return false end
		local w, left = E.read(t)
		if not w.effect or w.slot then return false end
		if not (w.tier or (T.hasAny(t, ALONE) and not T.hasAny(t, AMOUNT_TALK))) then return false end
		return P.unread(left, function(x) return KNOWN_WORD[x] end) == nil
	end
	local alone = not (ench or named) and namedAlone()
	if not (ench or named or alone or ctx.known or asksForPiece() or bareOrder()) then return end
	wish = wish or E.read(t)
	if ctx.talk and #linked == 0 then return end
	-- A whisper is read loosely, but it still has to look like an order: "nice enchant bro" is talk.
	local wanted = ctx.known or ctx.asks
	local ok = (ench and (wanted or wish.effect or wish.slot))
		or (named and (wanted or ctx.n <= 4 or #linked > 0 or severalNamed()))
		-- our customer answering "what do you need?": "+7 str bracer"
		or (ctx.known and wish.slot and wish.effect and T.wordCount(t) <= 12)
		or alone or asksForPiece() or bareOrder()
	if ok then return wish end
end

function E.match(ctx, lines)
	local t, whole, doubt = P.plain(ctx, CLASH)
	if not ctx.known and itemBySuffix(t) then return end
	local known = ctx.opts and ctx.opts.enchants
	-- Without a link, public orders need an enchanting word, a named enchant,
	-- a weapon tier or an exact stat request. Avoid building whisper helpers.
	local ench = T.hasAny(t, ENCH_WORDS) ~= nil
	local strong = T.hasAny(t, STRONG) ~= nil
	local hasLink = whole:find("|H", 1, true)
	local stat
	if not (ctx.direct or ctx.known or ench or strong or hasLink
		or t:find(" impact ", 1, true) or t:find(" striking ", 1, true)) then
		stat = statOrder(ctx, t)
		if not stat then return end
	end
	local wish
	local linked, rest, links = NONE, whole, NONE
	if hasLink then
		linked = {}
		links, rest = E.links(whole)
	end
	-- A linked formula is an order when the line is about enchanting besides ("any enchanter with [Formula: ...]?")
	-- or is whispered to us; alone ("WTB [Formula: ...]") it is the formula they are after.
	local formulas, tn = false, ctx.t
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
			if known then
				local book = indexBook(known)
				key = l.id and book.id[l.id] or (l.formula and book.name[l.name])
			end
			if not key then
				local e = E.parseName(l.name)
				key = e and e.key
			end
		end
		if key then linked[#linked + 1] = key end
	end
	local named = strong or #linked > 0 or (ctx.direct and T.hasAny(t, STRONG_DIRECT) ~= nil and not T.hasAny(t, FAIRY))
	-- they were asked for which piece ("superior stamina for which piece?"): "chest", "bracers and chest pls"
	local half = ctx.direct and ctx.known and ctx.opts and ctx.opts.half
	if half then
		local done = {}
		for part in (T.normalize((tostring(whole):gsub("[,;&/+|]", " and "))):gsub(" et ", " and ") .. "and "):gmatch("(.-)and ") do
			local w = E.read(" " .. part)
			if w.slot and w.slot ~= "other" and (not w.effect or (w.effect == half.effect and not w.tier and not w.amount)) and not done[w.slot] then
				done[w.slot] = true
				local full = { slot = w.slot, effect = half.effect, tier = half.tier, amount = half.amount }
				local key, guess = E.find(full, known)
				if key then
					lines[#lines + 1] = { service = E.SERVICE, item = key, module = E.MODULE, guess = guess or nil, mats = E.mats(t),
						slot = full.slot, amount = full.amount, wish = full.effect }
				end
			end
		end
		if next(done) then return end
	end
	if not named and not ctx.direct and ctx.asks and (t:find(" impact ", 1, true) or t:find(" striking ", 1, true)) then
		wish = E.read(t) -- "WTB superior impact": no item is called that
		named = wish.tier ~= nil or T.hasAny(t, TWO_HAND) ~= nil
	end
	if ctx.direct then
		wish = whisperWish(ctx, t, whole, ench, named, linked)
		if not wish then return end
	else
		-- "Free [Enchanting] tips what you want": "want" belongs to the seller's pitch.
		-- A buyer can still ask for a free enchant or offer a tip.
		if t:find("^ free ") and (t:find(" tips? what ") or t:find(" tips? whatever ")
			or t:find(" tips? appreciated ") or t:find(" tips? welcome ")) then return end
		if T.hasAny(t, SELL) then return end
		if not (ench or named) then
			wish = stat or statOrder(ctx, t)
			if not wish then return end
		end
		wish = wish or E.read(t)
		-- no asking word: only a short line that names the enchant ("ench chest +4 stats")
		if not ctx.asks and not (ench and wish.effect and T.wordCount(t) <= 8) then return end
	end
	local mats, seen, added = E.mats(t), {}, 0
	-- noAuto: an enchant the user does not invite for by themselves. The core lists such a request and invites nobody
	-- until the user accepts it. Never for someone who is already a customer, nor for a whisper. (A customer in
	-- another town is the core's business: Where.lua.)
	local function hold(line)
		local manual = line.item and E.holdFor and E.holdFor(line.item)
		if not ctx.known and manual and not ctx.direct then line.noAuto = true end
		lines[#lines + 1] = line
	end
	local function add(key, guess, w, link, unsure)
		if seen[key] then return end
		seen[key] = true
		added = added + 1
		-- vague: they named no number and no tier, and the enchant comes in several strengths ("cloak agility"),
		-- or we took the nearest we have. The invite then links the one we mean (Module.lua, describe).
		local vague = guess or (w and not (w.amount or w.tier or w.plain) and E.versions(w) > 1) or nil
		-- linked: they clicked the very enchant into the message, nothing to doubt (the parser counts it sure)
		hold({ service = E.SERVICE, item = key, module = E.MODULE, guess = guess or nil, mats = mats,
			slot = w and w.slot, amount = w and w.amount, vague = vague or nil, linked = link or nil,
			wish = w and w.effect or nil, called = w and w.called or nil, doubt = unsure or nil })
	end
	for _, key in ipairs(linked) do add(key, nil, nil, true) end
	local wishes = readAll(#linked > 0 and rest or whole, #linked == 0 and wish)
	-- one enchant, or none made out piece by piece: the whole line read as one, as before
	-- (not when the one made out has its own piece: "chest +8 and bracers +5 dex" is agility on the bracers)
	local own = #wishes == 1 and wishes[1].slot ~= nil and wish.slot ~= nil and wishes[1].slot ~= wish.slot and (wishes[1].amount or wishes[1].tier)
	if #wishes <= 1 and not own then
		local one = wishes[1]
		if one and one.plain and one.slot == wish.slot and one.effect == wish.effect and not wish.tier and not wish.amount then wish.plain = true end
		if #linked == 0 then wishes[1] = wish end
	end
	local slot
	for _, w in ipairs(wishes) do
		-- "boots: speed and stamina": the slot carries over when the enchant exists there
		if not w.slot and slot and w.effect then
			local try = { slot = slot, effect = w.effect, tier = w.tier, amount = w.amount }
			if E.resolve(try, known) or E.resolve(try, E.CATALOG) then w = try end
		end
		-- no piece said, and several carry it ("superior stamina"): they are asked which, when we have it for any; a
		-- named strength we have for none is a plain "no"
		local possible, n
		if not w.slot and w.effect and #wishes == 1 and #linked == 0 then
			possible, n = E.pieces(w, known, E.CATALOG)
			if n > 1 then
				local offered = {}
				for _, r in ipairs(of(known, w.effect)) do if not (E.isOff and E.isOff(r.key)) then offered[#offered + 1] = r end end
				local slots, have, list = E.pieces(w, offered)
				local exact = not w.tier
				for _, r in ipairs(offered) do exact = exact or (slots[r.slot] and r.effect == w.effect and r.tier == w.tier) end
				if have > 0 and exact then
					hold({ service = E.SERVICE, module = E.MODULE, mats = mats, amount = w.amount,
						half = { effect = w.effect, tier = w.tier, amount = w.amount, pieces = list, all = have == n } })
				else
					add(E.key(nil, w.effect, w.tier or (w.amount and ("+" .. w.amount)) or ""), nil, w)
				end
				return
			end
		end
		w.asked = ench and true or nil
		local key, guess = findWish(w, known, possible, n)
		-- after the lookup: the piece an enchant implies ("crusader": a weapon) carries over as well
		slot = w.slot or slot
		-- "LF fiery axe", and not a word about enchanting: the enchant, or the axe of that name
		local unsure = doubt and not ctx.known or nil
		if key then add(key, guess or unsure, w, nil, unsure) end
	end
	if added > 0 then return end
	local key
	-- an enchant we have no word for, asked by the name it has in our book
	for _, r in ipairs(known and indexBook(known).phrases or NONE) do
		if T.hasWord(t, r.phrase) then key = r.key break end
	end
	hold({ service = E.SERVICE, item = key, module = E.MODULE, mats = mats, slot = wish.slot, amount = wish.amount,
		unread = not key and E.unread(t) or nil })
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
