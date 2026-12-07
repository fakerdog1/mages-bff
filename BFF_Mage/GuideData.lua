-- Data for the Mage guide tab. Researched 2026-12-07 on Wowhead's WoW Forever database (tooltips per ID),
-- warcraft.wiki.gg "Mage abilities (Forever)", and the Method and Warcraft Tavern guides to the scroll system.
-- Consume levels and restore amounts are the Forever tooltip values. Entries whose source could only be
-- confirmed for Classic say so. Things that could not be confirmed for Forever at all are left out: Conjure Water
-- rank 8, Polymorph: Cow, the Ahn'Qiraj spell tomes. There are no mage glyphs in Forever.
local ADDON, M = ...
local W = "https://www.wowhead.com/forever/"

local function supply(rank, spell, item, name, learn, useLevel, restores, source)
	return { rank = rank, spell = spell, item = name, learn = learn, useLevel = useLevel, restores = restores,
		source = source or "trainer", url = W .. "spell=" .. spell }
end

M.GUIDE = {
	water = {
		supply(1, 5504, 5350, "Conjured Water", 4, 1, "191 mana"),
		supply(2, 5505, 2288, "Conjured Fresh Water", 10, 5, "546 mana"),
		supply(3, 5506, 2136, "Conjured Purified Water", 20, 15, "1046 mana"),
		supply(4, 6127, 3772, "Conjured Spring Water", 30, 25, "1679 mana"),
		supply(5, 10138, 8077, "Conjured Mineral Water", 40, 35, "2394 mana"),
		supply(6, 10139, 8078, "Conjured Sparkling Water", 50, 45, "3525 mana"),
		supply(7, 10140, 8079, "Conjured Crystal Water", 60, 55, "5048 mana",
			"quest Arcane Refreshment from Lorekeeper Lydros in Dire Maul: kill Hydrospawn (Dire Maul East) for the Hydrospawn Essence"),
	},
	food = {
		supply(1, 587, 5349, "Conjured Muffin", 6, 1, "73 health"),
		supply(2, 597, 1113, "Conjured Bread", 12, 5, "295 health"),
		supply(3, 990, 1114, "Conjured Rye", 22, 15, "665 health"),
		supply(4, 6129, 1487, "Conjured Pumpernickel", 32, 25, "1054 health"),
		supply(5, 10144, 8075, "Conjured Sourdough", 42, 35, "1673 health"),
		supply(6, 10145, 8076, "Conjured Sweet Roll", 52, 45, "2585 health"),
		supply(7, 28612, 22895, "Conjured Cinnamon Roll", 60, 55, "3825 health",
			"Tome of Conjure Food VII, dropped by Archivist Galford in Stratholme (about 3%)"),
	},
	gems = {
		{ name = "Mana Agate", spell = 759, level = 28, where = "trainer, level 28", source = "Restores 375 to 425 mana. Trainer, level 28.", url = W .. "spell=759" },
		{ name = "Mana Jade", spell = 3552, level = 38, where = "trainer, level 38", source = "Restores 550 to 650 mana. Trainer, level 38.", url = W .. "spell=3552" },
		{ name = "Mana Citrine", spell = 10053, level = 48, where = "trainer, level 48", source = "Restores 775 to 925 mana. Trainer, level 48.", url = W .. "spell=10053" },
		{ name = "Mana Ruby", spell = 10054, level = 58, where = "trainer, level 58", source = "Restores 1000 to 1200 mana. Trainer, level 58.", url = W .. "spell=10054" },
	},
	collect = {
		{ name = "Polymorph: Pig", spell = 28272, level = 60, where = "quest, Azshara",
			source = "Quest Fragmented Magic from Archmage Xylem in Azshara: polymorph Spitelash and kill 50 Polymorph Clones. It follows the quest for the Prismatic Shell.",
			url = W .. "quest=9364" },
		{ name = "Polymorph: Turtle", spell = 28271, level = 60, where = "Zul'Gurub",
			source = "Tome of Polymorph: Turtle, dropped by Gahz'ranka, the fished-up boss of Zul'Gurub (about 20%).",
			url = W .. "item=22739" },
		{ name = "Arcane Brilliance", spell = 23028, level = 56, where = "tome, dungeons",
			source = "Tome of Arcane Brilliance. In Classic it drops in level 50+ dungeons and raids; the Forever drop source is not confirmed.",
			url = W .. "item=18600" },
		{ name = "Frost Ward, rank 5", spell = 28609, level = 60, where = "tome, world drop",
			source = "Tome of Frost Ward V. A world drop from high-level creatures in Classic; the Forever source is not confirmed.",
			url = W .. "item=22890" },
		{ name = "Teleport: Dalaran", spell = 1297659, level = 50, where = "new in Forever",
			source = "New in WoW Forever, yourself only. Which trainer teaches it is not confirmed.", url = W .. "spell=1297659" },
		{ name = "Comprehend Scroll", spell = 1296017, level = 6, where = "trainer, level 6",
			source = "The Forever scroll system: deciphers the undeciphered scrolls that drop in the world. Comprehension skill 1 to 300, capped at 5 per character level.",
			url = W .. "spell=1296017" },
		{ name = "Study", spell = 1302508, where = "library quest",
			source = "Unlocked by returning a library book to a librarian in Stormwind or Undercity. Cast in a library once an hour with a Light Feather: gives a bundle of 2 to 4 deciphered scrolls.",
			url = W .. "spell=1302508" },
		{ name = "Scroll of Rat Familiar", level = 5, where = "scroll, +2 Int",
			source = "A familiar for one hour, +2 Intellect. Comprehension 1.", url = W .. "item=275069" },
		{ name = "Scroll of Frog Familiar", level = 16, where = "scroll, +6 Int",
			source = "A familiar for one hour, +6 Intellect. Comprehension 15.", url = W .. "item=277483" },
		{ name = "Scroll of Cat Familiar", level = 25, where = "scroll, +12 Int",
			source = "A familiar for one hour, +12 Intellect. Comprehension 50.", url = W .. "item=277493" },
		{ name = "Scroll of the Saber", where = "Shadowfang Keep",
			source = "From Baron Silverlaine in Shadowfang Keep. Turns Blade of Silverlaine into Coldflame Saber.", url = W .. "item=277490" },
		{ name = "Scroll of the Blade", where = "Scarlet Monastery",
			source = "From Arcanist Doan in the Scarlet Monastery Library. Turns Hypnotic Blade into Narpas Sword.", url = W .. "item=217496" },
		{ name = "Scroll of Wit", where = "Scholomance",
			source = "From Darkmaster Gandling in Scholomance. Turns Witchblade into Wit's Edge.", url = W .. "item=277504" },
		{ name = "Mage's Wand", level = 30, where = "quest, Dustwallow",
			source = "Class quest from Tabetha in Dustwallow Marsh, around level 30. Choose Icefury Wand, Nether Force Wand or Ragefire Wand.",
			url = W .. "quest=1952" },
		{ name = "Celestial Orb or Stave", level = 40, where = "quest chain, Tabetha",
			source = "Class quest chain from Tabetha ending in Celestial Power, around level 40. The orb is an off-hand that restores 400 to 1200 mana on use.",
			url = W .. "quest=1958" },
		{ name = "Arcane Crystal Pendant", level = 52, where = "quest, Sunken Temple",
			source = "Class quest chain from Archmage Xylem in Azshara ending with Destroy Morphaz in the Sunken Temple, level 52. Choose Glacial Spike, Fire Ruby or Arcane Crystal Pendant.",
			url = W .. "quest=8253" },
	},
	note = "WoW Forever has no mage glyphs. Its mage-only collectibles are the scrolls: learn Comprehend Scroll at level 6, then Study in a library.\nLevels to learn and to use are from the Forever database; some sources marked in the tooltips are Classic values.",
}
