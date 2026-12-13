local when = ...
if when == "before" then
	if os.getenv("BFF_BENCH_E4E") then dofile(os.getenv("BFF_BENCH_E4E")) end
	Enchanting4EverDB = Enchanting4EverDB or {}
	-- the same recipe book as BFF reads (the one scanned last): both addons know the very same enchants
	dofile(assert(os.getenv("BFF_AUDIT_BOOK"), "Set BFF_AUDIT_BOOK to a trusted local recipe book"))
	local recipes = {}
	for id, r in pairs(BFFEnchantCharDB.recipes) do
		if type(r) == "table" and r.name and r.name:find("^Enchant ") then recipes[id] = { name = r.name, reagents = {} } end
	end
	BFFEnchantCharDB = nil
	Enchanting4EverDB.chars = { ["Testmagus-Market"] = { recipes = recipes, skill = { level = 300, max = 300 } } }
	Enchanting4EverDB.settings = Enchanting4EverDB.settings or {}
	for k, v in pairs({ autoInviteRequests = true, autoInviteFavoritesOnly = false, popup = true, channel = true, whisper = true, sound = false, autoInvite = true }) do Enchanting4EverDB.settings[k] = v end
else
	local s = Enchanting4EverDB and Enchanting4EverDB.settings
	if s then s.autoInviteRequests, s.autoInviteFavoritesOnly, s.popup = true, false, true end
end
