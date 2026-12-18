-- Mage travel and conjure spells of WoW Forever (1.60.1). Levels and reagents: wowforever.one, warcraft.wiki.gg,
-- theforeverera.com, wow4ever.quest (checked 2026-12-07). Spell and item IDs of the classic spells and the alias
-- lists: Portal Forever (MIT, aktalaybilisim).
local ADDON, M = ...
local BFF = BFF

M.RUNE_TELEPORT = 17031
M.RUNE_PORTALS = 17032

-- A destination. portal / teleport = spell IDs; portalLevel / teleportLevel = the level a mage learns them at.
-- noPortal: the game has no portal there for anyone (Dalaran is a teleport only).
-- aliases are whole words in folded text (a-z); guarded: short words that are also normal English, counted only
-- next to a portal word, after "to", or as almost the whole whisper.
M.DEST = {
	SW = { name = "Stormwind", short = "SW", faction = "Alliance", portal = 10059, teleport = 3561,
		portalLevel = 40, teleportLevel = 20, map = 1453,
		aliases = { "stormwind", "storm wind", "stromwind", "stormwnd", "sw", "hurlevent", "hurlvent", "hv" } },
	IF = { name = "Ironforge", short = "IF", faction = "Alliance", portal = 11416, teleport = 3562,
		portalLevel = 40, teleportLevel = 20, map = 1455,
		aliases = { "ironforge", "iron forge", "ironforg", "irongforge", "forgefer", "forge fer" }, guarded = { "if", "ff" } },
	DN = { name = "Darnassus", short = "Darn", faction = "Alliance", portal = 11419, teleport = 3565,
		portalLevel = 50, teleportLevel = 30, map = 1457,
		aliases = { "darnassus", "darnasus", "darnassuss", "darnas", "darnaz", "darna", "darn", "dn" } },
	OG = { name = "Orgrimmar", short = "Org", faction = "Horde", portal = 11417, teleport = 3567,
		portalLevel = 40, teleportLevel = 20, map = 1454,
		aliases = { "orgrimmar", "orgrimar", "orgrimmer", "orgri", "ogri", "orgi", "org", "og" } },
	UC = { name = "Undercity", short = "UC", faction = "Horde", portal = 11418, teleport = 3563,
		portalLevel = 40, teleportLevel = 20, map = 1458,
		aliases = { "undercity", "under city", "undercty", "uc", "fossoyeuse", "fosso", "foss" } },
	TB = { name = "Thunder Bluff", short = "TB", faction = "Horde", portal = 11420, teleport = 3566,
		portalLevel = 50, teleportLevel = 30, map = 1456,
		aliases = { "thunder bluff", "thunderbluff", "thunderbuff", "tbluff", "bluff", "tb", "pitons du tonnerre",
			"pitons", "piton du tonnerre" } },
	-- New in Forever: a teleport for the mage alone, level 50. No portal exists. Sources disagree on whether the
	-- Horde has it, so no faction is set: the game's own "is it known" answer decides.
	DAL = { name = "Dalaran", short = "Dalaran", teleport = 1297659, teleportLevel = 50, noPortal = true,
		aliases = { "dalaran", "dalaren", "dala" } },
}
M.DEST_ORDER = { "SW", "IF", "DN", "OG", "UC", "TB", "DAL" }

-- French city names for what we show and say.
M.DEST_FR = { SW = "Hurlevent", IF = "Forgefer", UC = "Fossoyeuse", TB = "Les Pitons-du-Tonnerre" }
function M.destName(code, lang)
	local d = M.DEST[code]
	if not d then return "?" end
	return (lang == "fr" and M.DEST_FR[code]) or d.name
end

-- Conjure spells, every rank, lowest first, and the level a player needs to use what each rank makes
-- (Conjured Water 1 ... Crystal Water 55). The learn level of each rank is not published yet: the addon asks the
-- game which ranks are known.
M.CONJURE_WATER = { 5504, 5505, 5506, 6127, 10138, 10139, 10140 }
M.CONJURE_FOOD = { 587, 597, 990, 6129, 10144, 10145, 28612 }
M.CONJURE_USE_LEVEL = { 1, 5, 15, 25, 35, 45, 55 }
M.WATER_FIRST_LEVEL, M.FOOD_FIRST_LEVEL = 4, 6
-- Conjured items, best first.
M.WATER_ITEMS = { 8079, 8078, 8077, 3772, 2136, 2288, 5350 }
M.FOOD_ITEMS = { 22895, 8076, 8075, 1487, 1114, 1113, 5349 }
M.STACK_SIZE = 20
