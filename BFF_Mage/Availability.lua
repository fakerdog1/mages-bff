-- Can I do it, and if not, why? Pure Lua: the game layer hands in what the character is and knows.
local ADDON, M = ...

-- player = { level = 43, faction = "Alliance", known = { [spellID] = true }, canCast = { [spellID] = bool } }
--   canCast: the game's answer to "could this be cast now as far as reagents go" (a talent can remove the rune
--   cost, so the rune count alone is not the answer). Missing = assume yes.
-- Returns a state and, for "level", the level it unlocks at:
--   ready       known and castable
--   reagent     known, no rune
--   trainable   level reached, not learned yet: visit the trainer
--   level       unlocks later (second value)
--   faction     the other faction's city
--   impossible  nobody can do this (there is no portal to Dalaran)
--   unknown     no data
function M.spellState(spellID, learnLevel, faction, player)
	if not spellID then return "impossible" end
	if player.known and player.known[spellID] then
		if player.canCast and player.canCast[spellID] == false then return "reagent" end
		return "ready"
	end
	if faction and player.faction and faction ~= player.faction then return "faction" end
	if not learnLevel then return "unknown" end
	if (player.level or 0) >= learnLevel then return "trainable" end
	return "level", learnLevel
end

function M.portalState(code, player)
	local d = M.DEST[code]
	if not d then return "unknown" end
	if d.noPortal then return "impossible" end
	return M.spellState(d.portal, d.portalLevel, d.faction, player)
end

function M.teleportState(code, player)
	local d = M.DEST[code]
	if not d then return "unknown" end
	return M.spellState(d.teleport, d.teleportLevel, d.faction, player)
end

-- The highest known rank (1-7) of a conjure list, or nil.
function M.conjureRank(list, player)
	for i = #list, 1, -1 do
		if player.known and player.known[list[i]] then return i end
	end
	return nil
end

-- The best known rank a customer of `level` can use, or nil when even rank 1 is not known.
function M.rankFor(list, player, level)
	local best = M.conjureRank(list, player)
	if not best then return nil end
	if not level then return best end
	for i = best, 1, -1 do
		if M.CONJURE_USE_LEVEL[i] <= level then return i end
	end
	return 1
end

-- water or food: ready when a rank is known; before that, by the level of the first rank.
function M.conjureState(list, firstLevel, player)
	if M.conjureRank(list, player) then return "ready" end
	if (player.level or 0) >= firstLevel then return "trainable" end
	return "level", firstLevel
end

-- "A portal" with no city named yet: ready when we can open any portal (we ask where to); otherwise the state
-- closest to ready among our own portals.
local ORDER = { ready = 1, reagent = 2, trainable = 3, level = 4 }
function M.anyPortalState(player)
	local best, bestUnlock
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		if d.portal then
			local st, unlock = M.spellState(d.portal, d.portalLevel, d.faction, player)
			if ORDER[st] and (not best or ORDER[st] < ORDER[best] or (st == "level" and best == "level" and unlock < bestUnlock)) then
				best, bestUnlock = st, unlock
			end
		end
	end
	return best or "unknown", bestUnlock
end

-- A request line -> state, unlock level.
function M.lineState(line, player)
	if line.service == "portal" then
		if not line.item then return M.anyPortalState(player) end
		return M.portalState(line.item, player)
	elseif line.service == "water" then
		return M.conjureState(M.CONJURE_WATER, M.WATER_FIRST_LEVEL, player)
	elseif line.service == "food" then
		return M.conjureState(M.CONJURE_FOOD, M.FOOD_FIRST_LEVEL, player)
	end
	return "unknown"
end

-- The item IDs of `items` (best first, one per rank) that a player of `level` can use. No level: all of them.
function M.usableItems(items, level)
	if not level then return items end
	local out = {}
	for i, id in ipairs(items) do
		local rank = #items + 1 - i
		if M.CONJURE_USE_LEVEL[rank] <= level then out[#out + 1] = id end
	end
	return out
end
