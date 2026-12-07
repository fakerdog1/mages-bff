-- Tailoring words: bags, cloth armour, cooldown cloth. Item IDs are those of the original game (1.12), UNVERIFIED
-- Spot-checked 2026-12-07 against Wowhead Classic: Mooncloth, Mooncloth Bag, Runecloth Bag, Bottomless Bag are right.
-- for WoW Forever: a row whose ID is not in the book is matched by its name instead.
local ADDON, X = ...
X.AddPack({
	prof = 197,
	crafter = "tailor|tailors|tailoring|couturier|couturiere|couture|tailleur",
	cats = "bag|sac|pack|pouch|robe|bolt|rouleau|cloth|etoffe|shirt|chemise|cloak|cape",
	cooldown = { [14342] = 96 }, -- hours (UNVERIFIED for Forever)
	"mooncloth|14342|mooncloth cd|mooncloth cooldown|moon cloth|etoffe lunaire",
	"mooncloth bag|14155|moon bag|mooncloth bags|16 slot bag|16 slot|16 slots|sac en etoffe lunaire|sac lunaire|sac 16",
	"runecloth bag|14046|rune bag|runecloth bags|14 slot bag|14 slot|14 slots|sac en etoffe runique|sac runique|sac 14",
	"mageweave bag|10050|mageweave bags|12 slot bag|12 slot|12 slots|sac en tisse mage|sac 12",
	"red mageweave bag|10051|red mageweave",
	"small silk pack|4245|silk bag|silk pack|10 slot bag|10 slot|10 slots|sac de soie|sac 10",
	"woolen bag|4240|wool bag|8 slot bag|8 slot|8 slots|sac en laine|sac 8",
	"linen bag|4238|6 slot bag|6 slot|6 slots|sac en lin|sac 6",
	"bottomless bag|14156|bottomless|18 slot bag|18 slot|18 slots|sac sans fond|sac 18",
	"felcloth bag|21341|felcloth bags|shard bag|sac en gangretoffe",
	"core felcloth bag|21342|core felcloth|28 slot shard bag",
	"soul pouch|21340|soul bag|sac d ames",
	"enchanted mageweave pouch|22246|enchanting bag|enchant bag|sac d enchanteur",
	"enchanted runecloth bag|22248|enchanted runecloth",
	"big bag of enchantment|22249|big bag of enchantment|big enchanting bag",
	"cenarion herb bag|22251|herb bag|sac d herbes|sac d herboriste",
	"satchel of cenarius|22252|satchel of cenarius|big herb bag",
	"truefaith vestments|14154|truefaith|vraie foi",
	"robe of the archmage|14152|archmage robe|robe de l archimage",
	"robe of the void|14153|void robe|robe du vide",
	"robe of winter night|14136|winter night",
	"mooncloth robe|18486|moon robe|robe en etoffe lunaire",
	"bolt of runecloth|14048|runecloth bolt|runecloth bolts|rouleau d etoffe runique",
	"bolt of mageweave|4339|mageweave bolt|mageweave bolts|rouleau de tisse mage",
	"bolt of silk cloth|4305|silk bolt|silk bolts|bolt of silk|rouleau de soie",
	"bolt of woolen cloth|2997|wool bolt|wool bolts|bolt of wool|rouleau de laine",
	"bolt of linen cloth|2996|linen bolt|linen bolts|bolt of linen|rouleau de lin",
})
