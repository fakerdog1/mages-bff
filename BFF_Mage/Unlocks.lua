-- What the mage learns next ("Portal: Darnassus in 3 levels") and the trainer reminder on level up.
-- Levels come from Data.lua (portals, teleports) and GuideData.lua (conjure ranks, mana gems).
-- The top of this file also holds the small helpers the other extra files share (Bar, Restock, FindMe, ...).
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["Portal: %s"] = "Portail : %s",
	["Teleport: %s"] = "Téléportation : %s",
	["Conjure Water"] = "Invocation d'eau",
	["Conjure Food"] = "Invocation de nourriture",
	["rank %d"] = "rang %d",
	["Conjure %s"] = "Invocation : %s",
	["Mana Agate"] = "Agate de mana", ["Mana Jade"] = "Jade de mana", ["Mana Citrine"] = "Citrine de mana", ["Mana Ruby"] = "Rubis de mana",
	["%s trainable now"] = "%s : à apprendre maintenant",
	["%s can be learned now (not from the trainer)"] = "%s : à obtenir maintenant (pas chez le maître)",
	["%s in %d levels"] = "%s dans %d niveaux",
	["%s in 1 level"] = "%s dans 1 niveau",
	["Level %d: your trainer can teach %s."] = "Niveau %d : votre maître peut vous apprendre %s.",
	["Level %d: you can now get %s (not from the trainer, see the Mage guide)."] = "Niveau %d : vous pouvez maintenant obtenir %s (pas chez le maître, voir le guide du mage).",
	["Next to learn"] = "À apprendre ensuite",
	["Nothing left to learn here."] = "Plus rien à apprendre ici.",
})

-- ---------------------------------------------------------------------------------------------
-- Shared helpers

function M.isMage()
	if not UnitClass then return false end
	local ok, _, class = pcall(UnitClass, "player")
	return ok and class == "MAGE"
end

-- BFF.db.mage[key], created and filled with the defaults. Before the saved variables are loaded: the defaults.
function M.Saved(key, defaults)
	local db = BFF.db
	if not db then return defaults or {} end
	if type(db.mage) ~= "table" then db.mage = {} end
	local t = db.mage[key]
	if type(t) ~= "table" then
		t = {}
		db.mage[key] = t
	end
	for k, v in pairs(defaults or {}) do
		if t[k] == nil then t[k] = v end
	end
	return t
end

function M.SpellName(id)
	if not id then return nil end
	if C_Spell and C_Spell.GetSpellName then
		local ok, n = pcall(C_Spell.GetSpellName, id)
		if ok and type(n) == "string" then return n end
	end
	if GetSpellInfo then
		local ok, n = pcall(GetSpellInfo, id)
		if ok and type(n) == "string" then return n end
	end
	return nil
end

function M.SpellIcon(id)
	local fns = { C_Spell and C_Spell.GetSpellTexture, GetSpellTexture }
	for i = 1, 2 do
		local fn = fns[i]
		if fn and id then
			local ok, tex = pcall(fn, id)
			if ok and tex then return tex end
		end
	end
	return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function M.ItemCount(id)
	local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
	if not fn then return 0 end
	local ok, n = pcall(fn, id)
	return ok and tonumber(n) or 0
end

function M.InCombat() return (InCombatLockdown and InCombatLockdown()) and true or false end

-- ---------------------------------------------------------------------------------------------
-- Everything with a learn level, in the order we talk about it.
-- entry = { kind = "portal"|"teleport"|"water"|"food"|"gem", spell, level, label, rank, trainer = bool }
local function catalogue(faction)
	local out, lang = {}, BFF.Lang()
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		if not d.faction or not faction or d.faction == faction then
			if d.portal and d.portalLevel then
				out[#out + 1] = { kind = "portal", code = code, spell = d.portal, level = d.portalLevel, trainer = true,
					label = L["Portal: %s"]:format(M.destName(code, lang)) }
			end
			if d.teleport and d.teleportLevel then
				-- Dalaran: which trainer teaches it is not confirmed for Forever (see GuideData.lua)
				out[#out + 1] = { kind = "teleport", code = code, spell = d.teleport, level = d.teleportLevel, trainer = true,
					label = L["Teleport: %s"]:format(M.destName(code, lang)) }
			end
		end
	end
	local guide = M.GUIDE or {}
	for _, kind in ipairs({ "water", "food" }) do
		for _, g in ipairs(guide[kind] or {}) do
			out[#out + 1] = { kind = kind, rank = g.rank, spell = g.spell, level = g.learn, trainer = g.source == "trainer",
				label = (kind == "water" and L["Conjure Water"] or L["Conjure Food"]) .. " " .. L["rank %d"]:format(g.rank) }
		end
	end
	for _, g in ipairs(guide.gems or {}) do
		out[#out + 1] = { kind = "gem", spell = g.spell, level = g.level, trainer = true,
			label = M.SpellName(g.spell) or L["Conjure %s"]:format(L[g.name]) }
	end
	return out
end

-- With an explicit player table only that table counts (tests, what-if); otherwise the game is asked too,
-- because the module's snapshot does not hold the mana gems.
local function knower(player)
	local p = player or M.player()
	return p, function(id)
		if p.known and p.known[id] then return true end
		return (not player) and M.spellKnown(id) or false
	end
end

-- What is not learned yet. Returns two lists of entries: learnable at this level, and later (nearest first).
-- Conjure ranks: only the best rank learnable now, and only the next rank to come.
function M.Unlocks(player)
	local p, known = knower(player)
	local level = p.level or 1
	local now, later, bestNow, nextLater = {}, {}, {}, {}
	local have = { water = M.conjureRank(M.CONJURE_WATER, p) or 0, food = M.conjureRank(M.CONJURE_FOOD, p) or 0 }
	for i, e in ipairs(catalogue(p.faction)) do
		e.order = i
		if e.level and not known(e.spell) then
			if e.rank then
				if e.rank > have[e.kind] then
					if e.level <= level then bestNow[e.kind] = e
					elseif not nextLater[e.kind] then nextLater[e.kind] = e end
				end
			elseif e.level <= level then now[#now + 1] = e
			else later[#later + 1] = e end
		end
	end
	for _, kind in ipairs({ "water", "food" }) do
		if bestNow[kind] then now[#now + 1] = bestNow[kind] end
		if nextLater[kind] then later[#later + 1] = nextLater[kind] end
	end
	table.sort(now, function(a, b) return a.order < b.order end)
	table.sort(later, function(a, b)
		if a.level ~= b.level then return a.level < b.level end
		return a.order < b.order
	end)
	return now, later, level
end

-- The lines to show: "Conjure Water rank 4 trainable now", "Portal: Stormwind in 2 levels". At most `max`
-- (default 4). Second value: the entries behind the lines (entry.now is true for the first kind).
function M.NextUnlocks(player, max)
	max = max or 4
	local now, later, level = M.Unlocks(player)
	local lines, entries = {}, {}
	for _, e in ipairs(now) do
		if #lines >= max then break end
		e.now = true
		lines[#lines + 1] = (e.trainer and L["%s trainable now"] or L["%s can be learned now (not from the trainer)"]):format(e.label)
		entries[#entries + 1] = e
	end
	for _, e in ipairs(later) do
		if #lines >= max then break end
		local n = e.level - level
		lines[#lines + 1] = n == 1 and L["%s in 1 level"]:format(e.label) or L["%s in %d levels"]:format(e.label, n)
		entries[#entries + 1] = e
	end
	return lines, entries
end

-- What becomes learnable exactly at `level` (and is not known). Two lists of labels: trainer, elsewhere.
function M.LearnableAt(level, player)
	local p, known = knower(player)
	local trainer, other = {}, {}
	for _, e in ipairs(catalogue(p.faction)) do
		if e.level == level and not known(e.spell) then
			local list = e.trainer and trainer or other
			list[#list + 1] = e.label
		end
	end
	return trainer, other
end

-- The chat line for a level up, or nil when that level teaches nothing we track.
function M.TrainerReminder(level, player)
	local trainer, other = M.LearnableAt(level, player)
	local parts = {}
	if #trainer > 0 then parts[#parts + 1] = L["Level %d: your trainer can teach %s."]:format(level, table.concat(trainer, ", ")) end
	if #other > 0 then
		parts[#parts + 1] = L["Level %d: you can now get %s (not from the trainer, see the Mage guide)."]:format(level, table.concat(other, ", "))
	end
	if #parts == 0 then return nil end
	return table.concat(parts, " ")
end

BFF.On("PLAYER_LEVEL_UP", function(level)
	if not M.isMage() then return end
	if BFF.db and BFF.db.mage and BFF.db.mage.trainerReminder == false then return end
	level = tonumber(level) or (UnitLevel and UnitLevel("player")) or 0
	local text = M.TrainerReminder(level)
	if text then BFF.Print(text) end
end)
