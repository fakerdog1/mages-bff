local when, ns = ...
if when == "before" then
	-- the same recipe book as BFF reads, in the shape Craft Services saves it
	dofile(assert(os.getenv("BFF_AUDIT_BOOK"), "Set BFF_AUDIT_BOOK to a trusted local recipe book"))
	local recipes, n = {}, 0
	for id, r in pairs(BFFEnchantCharDB.recipes) do
		if type(r) == "table" and r.name and r.name:find("^Enchant ") then recipes[id] = { id = id, name = r.name, reagents = {}, enchant = true, desc = r.desc } n = n + 1 end
	end
	BFFEnchantCharDB = nil
	CraftServicesCharDB = { book = { enchanting = { scanned = 1796600000, count = n, recipes = recipes } } }
	CraftServicesDB = { autoInvite = true, sound = false, flash = false, screenMsg = false, scope = "all" }
else
	if CraftServicesDB then CraftServicesDB.autoInvite = true end
end
