-- Own prices per city and per conjure rank. BFF.db.mage.priceFor = { portal = { SW = copper }, water = { [rank] =
-- copper }, food = { [rank] = copper } }. An amount of 0 means free. No entry: the service's normal price.
local ADDON, M = ...
local BFF = BFF

local KINDS = { portal = true, water = true, food = true }

function M.PriceTable()
	return M.Saved("priceFor", { portal = {}, water = {}, food = {} })
end

-- The rank a water or food line will be served with: the line's own rank when it has one, otherwise the best
-- rank the customer of `level` can use, otherwise the best known rank.
local function rankOf(line, level)
	if tonumber(line.rank) then return tonumber(line.rank) end
	local list = line.service == "water" and M.CONJURE_WATER or M.CONJURE_FOOD
	return M.rankFor(list, M.player(), level)
end

-- The key of a line in its price table: a city code or a rank.
function M.PriceKey(line, ticket)
	if type(line) ~= "table" or not KINDS[line.service] then return nil end
	if line.service == "portal" then return line.item end
	return rankOf(line, ticket and ticket.level)
end

-- For the module's priceOf: the price cfg of this very line, or nil for the service's normal price.
-- The pricing mode stays the one of the service when that one is a fixed price; otherwise "amount + tip welcome".
function M.PriceOverride(line, ticket)
	local key = M.PriceKey(line, ticket)
	if key == nil then return nil end
	local t = M.PriceTable()[line.service]
	local copper = t and tonumber(t[key])
	if not copper then return nil end
	if copper <= 0 then return { mode = "free" } end
	local base = BFF.db and BFF.db.prices and BFF.db.prices[line.service] or nil
	local mode = base and base.mode == "fixed" and "fixed" or "fixed_tip"
	return { mode = mode, amount = math.floor(copper), first = base and base.first or nil }
end

-- copper = nil removes the override.
function M.SetPriceOverride(service, key, copper)
	if not KINDS[service] or key == nil then return end
	local t = M.PriceTable()
	t[service] = type(t[service]) == "table" and t[service] or {}
	t[service][key] = copper and math.max(0, math.floor(copper)) or nil
	BFF.Signal("DESK_CHANGED")
end
