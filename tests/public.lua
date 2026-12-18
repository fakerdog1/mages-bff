-- Public chat regression cases. Run with lua5.1 tests/public.lua.
-- Exercise all matchers together, before the shop filters unavailable services.
local core, mage, ench, prof = {}, {}, {}, {}
local function load(dir, ns, files)
	for file in files:gmatch("%S+") do assert(loadfile(dir .. "/" .. file .. ".lua"))(dir, ns) end
end
load("BFF", core, "Core/NS Core/Text Core/Parser Locales/Words Core/Pricing")
load("BFF_Mage", mage, "Data Words Availability Scrolls")
load("BFF_Enchanting", ench, "Data Words")
load("BFF_Professions", prof, "Data Words Packs/Alchemy Packs/Blacksmithing Packs/Cooking Packs/Engineering Packs/Leatherworking Packs/Tailoring")

local opt = { enchants = ench.CATALOG, profBook = {}, profServices = {}, here = "SW" }
for id, p in pairs(prof.PROFS) do opt.profServices[p.service] = id end
local function recipe(service, name)
	local book = opt.profBook
	book[#book + 1] = { key = name, name = name, service = service, prof = opt.profServices[service], learned = true }
end
recipe("alchemy", "Transmute: Arcanite")
recipe("alchemy", "Elixir of Fortitude")
recipe("blacksmithing", "Lionheart Helm")
recipe("blacksmithing", "Sageblade")
recipe("blacksmithing", "Mithril Spurs")
recipe("blacksmithing", "Dawn Armor")
recipe("blacksmithing", "Titanic Leggings")
recipe("leatherworking", "Hide of the Wild")
recipe("tailoring", "Cenarion Herb Bag")
recipe("engineering", "Thorium Grenade")
recipe("firstaid", "Heavy Runecloth Bandage")
recipe("smelting", "Smelt Thorium")

local total, failed = 0, 0
local function expect(want, messages)
	for _, text in ipairs(messages) do
		local req = core.Parser.parse(text, opt)
		local parts = {}
		for _, line in ipairs(req and req.lines or {}) do
			parts[#parts + 1] = line.service .. (line.item and "/" .. line.item or "")
		end
		local got = table.concat(parts, " + ")
		total = total + 1
		if got ~= want then
			failed = failed + 1
			print(("FAIL %q expected %q, got %q"):format(text, want, got))
		end
	end
end

-- Keep the specific recipe even if the seller has never learned it.
for _, book in ipairs({ ench.CATALOG, {} }) do
	opt.enchants = book
	expect("enchant/neck:agility:", { "LF +5agi necklace", "LF +5 agi neck pls" })
	expect("enchant/boots:stamina:greater", { "LF 7 stam boots pls", "LF boots +7 stam", "cherche +7 endu bottes" })
end
opt.enchants = ench.CATALOG
expect("enchant/weapon:fiery:", { "LF fiery weapon pls", "LF Enchant for 3 Fiery weapons", "LF FIERY ENCHANT SW" })
expect("enchant/weapon:revelation:", { "LF Relevlation Enchant pls", "need enchanter for |Hitem:0|h[Formula: Enchant Weapon - Revelation]|h" })
expect("enchant/weapon:crusader:", { "LF enchat Crusader pls", "LF enchanter for crusader, my mats + tip" })
expect("enchant/bracer:agility:superior", { "LF [Enchanting: Enchant Bracer - Superior Agility]" })
expect("enchant/weapon:insight: + enchant/weapon:recovery:", { "LF |Henchant:0|h[Enchant Weapon - Insight]|h|Henchant:0|h[Enchant Weapon - Recovery]|h" })
expect("enchant/gloves:lotusclaw:", { "LF Lotus Claw", "LF Lotus Claw enchant" })
expect("portal/DN", { "anyone selling portal to Darnassus", "Anybody selling a port to Darn?", "LF MAGE TP DARN", "WTB Darnassus portal 2g" })
expect("portal/IF", { "LF port to iron forge", "anyone selling a portal to IF?" })
expect("portal", { "inv for port?", "invite me for a portal pls", "inv for port" })
expect("water", { "LF Crystal Water", "wtb mage water 2g", "anyone selling mage water?", "need free mage water pls" })
expect("food", { "WTB mage food", "anyone selling mage food?" })
expect("lockbox", { "need a rogue to open |Hitem:0|h[Coffret de thorium]|h for tips pls",
	"LF rogue for lockboxes will tip", "need someone to open my lockbox for tips", "any lockbox openers in town?" })
expect("alchemy", { "need alchy pls", "lf alchemist", "any alchemist in Stormwind?" })
expect("alchemy/Transmute: Arcanite", { "wtb transmute [Arcanite Bar] 5g", "WTB [Barre d'arcanite] i have mat" })
expect("alchemy/Elixir of Fortitude", { "WTB Elixir of Fortitude", "LF alchemist for elixir of fortitude" })
expect("blacksmithing/Lionheart Helm", { "LF LHH crafter, my mats plus tip", "LF [Lionheart Helm] crafter, my mats" })
expect("blacksmithing/Sageblade", { "LF BS for [Sageblade]. My mats + tg" })
expect("blacksmithing/Mithril Spurs", { "Anyone able to craft Mithril Spurs?", "WTB Mithril Spurs" })
expect("leatherworking/Hide of the Wild", { "LF LW for [Hide of the Wild], got mats" })
expect("tailoring/Cenarion Herb Bag", { "LF Tailor [Cenarion Herb Bag]" })
expect("cooking", { "LF cook", "can anyone cook for me?" })
expect("engineering/Thorium Grenade", { "LF engineer for thorium grenades" })
expect("firstaid/Heavy Runecloth Bandage", { "WTB Heavy Runecloth Bandage" })
expect("smelting/Smelt Thorium", { "LF someone to smelt thorium" })

-- Short buyer wording and mixed-language requests.
expect("enchant/weapon:fiery:", { "LF firey pls", "WTB fiey weapon please", "WTB firey, how much?" })
expect("enchant/chest:stats:greater", { "LF +4 statr pls", "need +4stats", "WTB +4 all stats" })
expect("enchant/chest:stats:", { "WTB +3 all stats chest pls" })
expect("portal/DN", { "Need a port to Darnaz please", "LF mage TP Darnaz" })
expect("lockbox", { "LF a rogue pour open 3 coffres", "Need someone to open 1 coffre", "Qui peut ouvrir 4 coffres ?" })
expect("blacksmithing/164:?azerothium legplates", { "LF crafter for Azerothium Legplates", "cherche forgeron cuissards en azerothium" })

-- Advertisers, buff requests, item sales and unrelated conversation.
expect("", {
	"LF +8 agi on head", "WTB +8 agi on head please", "LF +4 agi", "LF +9 stats", "LF +4 stats ring",
	"LF +4 stats recipe", "WTB firey war axe", "WTS firey", "WTB 7 stamina boots",
	"My portal to IF is up for 20 seconds, /w me if you want in", "My portal to SW is open, anyone want in?",
	"Herb market crash, rip any alchemist", "Need a rogue for the raid", "WTB 2 coffres", "WTS open 2 coffres",
	"free mage water if anyone need", "Free food if anyone needs it", "lf buffs vs water",
	"Anyone want free [Mithril Spurs] fitted come see me", "anyone need free mage water?",
	"FREE [Enchantement: Ench. de gants (Force)] Tips what you want", "LFW [Enchanting] Crusader, Fiery",
	"LF Arcanum of Rapidity enchant", "WTB [Lesser Arcanum of Constitution] enchant",
	"LF ench in IF to de me 3 items", "LF enchanter to DE my greens",
	"kings and fortitude buffs pls", "Why should I drop alchemy?",
	"Where can I cook in Stormwind?", "Anyone leveling alchemy? I have herbs to give away",
	"anyone selling portal to Darn? WTS portals to IF", "WTS port to IF", "selling portal to Darn if anyone needs",
	"inv for port service, tips welcome", "LF rogue to open lockbox for tips, WTS lockpicking",
	"opening lockboxes for tips, anyone need?", "Need a lockbox opened? Rogue ready to work! Tips appreciated",
	"Need a lockbox open for tips?", "LF 7 stam [Boots]", "inv for port to Tanaris?",
	"lf +5 agi neck recipe", "LF 99 stam boots", "lf 7 stam boots of the bear", "LF +5 agi neck for level 19 twink",
	"WTB boots of agility", "LF 7 stam boots crafter", "WTS +7 stam boots", "LF 7 stam boots guild run",
	"WTB summon to Winterspring", "any mage LFM tank for dungeon?", "WTS LHH", "LF work alchy",
})

-- Optional local TSV. Each reviewed line gives a service, '-' for no match
-- or '?' for unscored context, followed by a tab and public chat text.
-- Keep raw messages out of source control and test output.
local cases = os.getenv("BFF_PUBLIC_CASES")
if cases then
	local checked, count = 0, 0
	for row in io.lines(cases) do
		count = count + 1
		local want, text = row:match("^([^\t]+)\t(.+)$")
		assert(want, "invalid audit row " .. count)
		local req = core.Parser.parse(text, opt)
		local services = {}
		for _, line in ipairs(req and req.lines or {}) do services[line.service] = true end
		if want ~= "?" then
			checked = checked + 1
			local found = {}
			for service in pairs(services) do found[#found + 1] = service end
			table.sort(found)
			local got = #found == 0 and "-" or table.concat(found, "+")
			if got ~= want then
				failed = failed + 1
				print(("Audit row %d expected %s, got %s"):format(count, want, got))
			end
		end
	end
	assert(checked > 0, "empty public audit")
	total = total + checked
	print(("Local audit scored %d of %d rows"):format(checked, count))
end
assert(failed == 0, failed .. " of " .. total .. " public chat checks failed")
print(total .. " public chat checks passed")
