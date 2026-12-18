-- Use one book for every benchmark participant and for the expected answers.
-- Only opt into loading a local saved file if it is trusted.
local path = os.getenv("BFF_AUDIT_BOOK")
if path and path ~= "" then
	dofile(path)
	assert(BFFEnchantCharDB and BFFEnchantCharDB.recipes, "BFF_AUDIT_BOOK has no recipes")
else
	BFFEnchantCharDB = { recipes = {
		[20008] = { name = "Enchant Bracer - Greater Intellect", reagents = {} },
		[20023] = { name = "Enchant Boots - Greater Agility", reagents = {} },
		[20013] = { name = "Enchant Gloves - Greater Strength", reagents = {} },
		[13887] = { name = "Enchant Gloves - Strength", reagents = {} },
		[20034] = { name = "Enchant Weapon - Crusader", reagents = {} },
	} }
end
