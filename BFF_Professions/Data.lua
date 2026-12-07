-- Crafter's BFF: one engine for every profession. This file: the professions, the word packs' registry and the
-- default messages. No game calls here, so the tests can load it with a plain Lua interpreter.
local ADDON, X = ...
local BFF = BFF

X.MODULE = "professions"
-- Enchanting has its own module (BFF_Enchanting): this engine never reads or matches it.
X.SKIP = { [333] = true }

-- Skill line IDs are the game's own (the same numbers since the first version of the game).
-- service = the id the BFF core prices and switches on/off; a profession not listed here becomes "prof<ID>".
X.PROFS = {
	[171] = { service = "alchemy", en = "Alchemy", fr = "Alchimie", icon = "Interface\\Icons\\Trade_Alchemy" },
	[197] = { service = "tailoring", en = "Tailoring", fr = "Couture", icon = "Interface\\Icons\\Trade_Tailoring" },
	[164] = { service = "blacksmithing", en = "Blacksmithing", fr = "Forge", icon = "Interface\\Icons\\Trade_BlackSmithing" },
	[165] = { service = "leatherworking", en = "Leatherworking", fr = "Travail du cuir", icon = "Interface\\Icons\\INV_Misc_ArmorKit_17" },
	[202] = { service = "engineering", en = "Engineering", fr = "Ingénierie", icon = "Interface\\Icons\\Trade_Engineering" },
	[185] = { service = "cooking", en = "Cooking", fr = "Cuisine", icon = "Interface\\Icons\\INV_Misc_Food_15" },
	[129] = { service = "firstaid", en = "First Aid", fr = "Secourisme", icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice" },
	[186] = { service = "smelting", en = "Mining", fr = "Minage", icon = "Interface\\Icons\\Trade_Mining" },
}
for id, p in pairs(X.PROFS) do p.id = id end
local GENERIC_ICON = "Interface\\Icons\\INV_Misc_Gear_01"

function X.profInfo(id, name)
	local p = X.PROFS[id]
	if p then return p end
	return { id = id, service = "prof" .. tostring(id):gsub("[^%w]", ""), en = name or tostring(id), fr = name or tostring(id), icon = GENERIC_ICON }
end
function X.profTitle(id, name, lang)
	local p = X.PROFS[id]
	if not p then return name or tostring(id) end
	return (lang or BFF.Lang()) == "fr" and p.fr or p.en
end
-- "Alchimie" -> 171: the old list API gives a name and no number.
function X.profByName(name)
	local n = BFF.Text.normalize(name)
	for id, p in pairs(X.PROFS) do
		if BFF.Text.normalize(p.en) == n or BFF.Text.normalize(p.fr) == n then return id end
	end
	if n:find(" smelting ", 1, true) or n:find(" fondre ", 1, true) then return 186 end
	return nil
end

-- A game call that may not exist in this client, or may throw: nil then.
local function results(ok, ...) if ok then return ... end return nil end
function X.call(fn, ...)
	if type(fn) ~= "function" then return nil end
	return results(pcall(fn, ...))
end

-- Word packs (Packs/*.lua). A new profession needs only one of these:
--   X.AddPack{ prof = 171, crafter = "alchemist|alch", cats = "potion|flask", cooldown = { [itemID] = hours },
--              "canonical english name|itemID|alias|alias...", ... }
-- cats: the words for kinds of things ("potion"): they help a match but never make one on their own.
X.packs, X.nicks, X.CATS = {}, {}, {}
local function split(s)
	local out = {}
	for part in tostring(s):gmatch("[^|]+") do out[#out + 1] = part end
	return out
end
function X.AddPack(pack)
	local info = X.profInfo(pack.prof)
	pack.service = info.service
	pack.crafterWords = split(pack.crafter or "")
	for _, w in ipairs(split(pack.cats or "")) do X.CATS[X.stem(w)] = true end
	for _, row in ipairs(pack) do
		local parts = split(row)
		local name, item = parts[1], tonumber(parts[2])
		local from = item and 3 or 2
		local nick = { n = name, i = item, prof = pack.prof, service = pack.service }
		X.nicks[#X.nicks + 1] = { alias = " " .. name .. " ", nick = nick }
		for i = from, #parts do X.nicks[#X.nicks + 1] = { alias = " " .. parts[i] .. " ", nick = nick } end
	end
	table.sort(X.nicks, function(a, b) return #a.alias > #b.alias end)
	X.packs[pack.prof] = pack
end
-- "flasks" -> "flask": the plural of a word of four letters or more.
function X.stem(w)
	if #w > 3 and w:sub(-1) == "s" and w:sub(-2) ~= "ss" then return w:sub(1, -2) end
	return w
end

-- Our own chat lines. All of them except whatCraft are opt-in (BFF.db.msgOn[key]); whatCraft takes the place of
-- the invite whisper when a customer asked for a crafter without saying what they want.
X.MSGS = {
	en = {
		whatCraft = "hey {name}, what do you need crafted? - {price}",
		profReady = "hey {name}, your {service} is ready, come and get it",
		profReadyParty = "{name}, your order is ready, trade me",
		profPickup = "hey {name}, your order ({service}) is ready for pickup{rest}",
		profAlt = "hey {name}, my alt makes {service}, give me a minute to switch",
	},
	fr = {
		whatCraft = "salut {name}, il te faut quoi comme craft ? - {price}",
		profReady = "salut {name}, ta commande ({service}) est prête, viens la chercher",
		profReadyParty = "{name}, ta commande est prête, échange-moi",
		profPickup = "salut {name}, ta commande ({service}) est prête à récupérer{rest}",
		profAlt = "salut {name}, c'est mon autre perso qui fait {service}, une minute je change",
	},
}
-- For the Messages tab (the core's LIST): key, channel, when, opt-in.
X.MSG_ROWS = {
	{ "whatCraft", "Whisper", "When they asked for a crafter without saying what they want" },
	{ "profReady", "Whisper", "When a crafted order is ready and the customer is not in my group", true },
	{ "profReadyParty", "Party", "When a crafted order is ready and the customer is in my group", true },
	{ "profPickup", "Whisper", "When a batch order (deposit, due time) is ready for pickup", true },
	{ "profAlt", "Whisper", "When they ask for something only one of my other characters makes", true },
}
if BFF.MSG_DEFAULTS then
	for lang, map in pairs(X.MSGS) do
		local to = BFF.MSG_DEFAULTS[lang]
		for k, v in pairs(map) do
			if to and to[k] == nil then to[k] = v end
		end
	end
end
