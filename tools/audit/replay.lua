-- Only public, sanitized text reaches this process. No game state, invitations or replies.
local function loadFiles(dir, files)
	local ns = {}
	for file in files:gmatch("%S+") do assert(loadfile(dir .. "/" .. file .. ".lua"))(dir, ns) end
	return ns
end
local core = loadFiles("BFF", "Core/NS Core/Text Core/Parser Locales/Words Core/Pricing")
loadFiles("BFF_Mage", "Data Words Availability Scrolls")
local ench = loadFiles("BFF_Enchanting", "Data Words")
local prof = loadFiles("BFF_Professions", "Data Words Packs/Alchemy Packs/Tailoring Packs/Blacksmithing Packs/Leatherworking Packs/Engineering Packs/Cooking")
-- No saved shop settings here. Score requests for a craft with customer materials.
local opt = { enchants = ench.CATALOG, profBook = {}, profServices = {}, profHow = function() return "theirs" end }
for id, p in pairs(prof.PROFS) do opt.profServices[p.service] = id end
-- Use the bundled recipes regardless of the character's profession or learned spells.
local function recipe(service, name, item)
	local book = opt.profBook
	book[#book + 1] = { key = name, name = name, service = service, prof = opt.profServices[service], item = item, learned = true }
end
local added = {}
for _, entry in ipairs(prof.nicks) do
	local nick = entry.nick
	if not added[nick] then
		recipe(nick.service, nick.n, nick.i)
		added[nick] = true
	end
end
-- Additional recipe examples from the public regression suite.
recipe("blacksmithing", "Sageblade")
recipe("blacksmithing", "Dawn Armor")
recipe("firstaid", "Heavy Runecloth Bandage")
recipe("smelting", "Smelt Thorium")

for text in io.lines() do
	local req = core.Parser.parse(text, opt)
	local result = { req and (req.cancel and "cancel" or req.confidence) or "none" }
	for _, line in ipairs(req and req.lines or {}) do
		result[#result + 1] = line.service
		result[#result + 1] = line.item or ""
	end
	io.write(table.concat(result, "\t"), "\n")
end
