-- Restock at the vendor: when a merchant sells Rune of Portals / Rune of Teleportation, buy up to your target
-- counts. OFF by default. Never spends more than the gold limit per visit. Says what it bought.
-- Item IDs 17032 (Rune of Portals) and 17031 (Rune of Teleportation): confirmed on wowhead.com/forever, both
-- sold by vendors. The price is read from the merchant, not assumed.
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["Restock: bought %s for %s."] = "Réassort : acheté %s pour %s.",
	["Restock: the limit of %s per visit left %s unbought."] = "Réassort : la limite de %s par visite a laissé %s non achetés.",
	["Restock: not enough gold for %s."] = "Réassort : pas assez d'or pour %s.",
	["Rune of Portals"] = "Rune des portails",
	["Rune of Teleportation"] = "Rune de téléportation",
})

M.RESTOCK_DEFAULTS = { on = false, portals = 20, teleports = 10, cap = 50000 } -- cap: copper per visit (5 gold)
function M.RestockCfg() return M.Saved("restock", M.RESTOCK_DEFAULTS) end

-- Pure. wants = { { id, index, have, target, price (copper for one purchase), stack (items per purchase),
-- avail (purchases left, -1 or nil = no limit) } } in buying order. budget = copper we may spend.
-- Returns buys = { { id, index, qty (items), buys (purchases), cost, short (items we wanted and did not get) } }, total.
function M.RestockPlan(wants, budget)
	local out, total = {}, 0
	budget = math.max(0, math.floor(tonumber(budget) or 0))
	for _, w in ipairs(wants) do
		local stack = math.max(1, tonumber(w.stack) or 1)
		local price = math.max(0, tonumber(w.price) or 0)
		local need = math.max(0, (tonumber(w.target) or 0) - (tonumber(w.have) or 0))
		local wanted = math.floor(need / stack) -- whole purchases only: never go over the target
		local n = wanted
		if w.avail and w.avail >= 0 then n = math.min(n, w.avail) end
		if price > 0 then n = math.min(n, math.floor((budget - total) / price)) end
		if wanted > 0 then
			out[#out + 1] = { id = w.id, index = w.index, buys = n, qty = n * stack, cost = n * price, short = (wanted - n) * stack,
				stack = stack, limited = (w.avail and w.avail >= 0 and w.avail < wanted) or false }
			total = total + n * price
		end
	end
	return out, total
end

-- One merchant line -> id, price, stack, avail. Both the old and the new merchant calls are tried.
local function merchantItem(i)
	local id, price, stack, avail
	if GetMerchantItemID then
		local ok, v = pcall(GetMerchantItemID, i)
		if ok then id = tonumber(v) end
	end
	if not id and GetMerchantItemLink then
		local ok, link = pcall(GetMerchantItemLink, i)
		if ok and type(link) == "string" then id = tonumber(link:match("item:(%d+)")) end
	end
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local ok, info = pcall(C_MerchantFrame.GetItemInfo, i)
		if ok and type(info) == "table" then price, stack, avail = info.price, info.stackCount, info.numAvailable end
	end
	if not price and GetMerchantItemInfo then
		local ok, _, _, p, q, a = pcall(GetMerchantItemInfo, i)
		if ok then price, stack, avail = p, q, a end
	end
	return id, tonumber(price), tonumber(stack) or 1, tonumber(avail)
end

local function itemName(id)
	return id == M.RUNE_PORTALS and L["Rune of Portals"] or L["Rune of Teleportation"]
end

-- Looks at the open merchant and buys. `force` = asked by hand (the switch is ignored). Returns the plan, total.
function M.Restock(force)
	local cfg = M.RestockCfg()
	if not (cfg.on or force) or not M.isMage() then return nil end
	if not GetMerchantNumItems or not BuyMerchantItem then return nil end
	local ok, count = pcall(GetMerchantNumItems)
	if not ok or not tonumber(count) then return nil end
	local targets = { [M.RUNE_PORTALS] = tonumber(cfg.portals) or 0, [M.RUNE_TELEPORT] = tonumber(cfg.teleports) or 0 }
	local found = {}
	for i = 1, count do
		local id, price, stack, avail = merchantItem(i)
		if id and targets[id] and price and not found[id] then
			found[id] = { id = id, index = i, have = M.ItemCount(id), target = targets[id], price = price, stack = stack, avail = avail }
		end
	end
	local wants = {}
	for _, id in ipairs({ M.RUNE_PORTALS, M.RUNE_TELEPORT }) do
		if found[id] then wants[#wants + 1] = found[id] end
	end
	if #wants == 0 then return nil end
	local cap = math.max(0, tonumber(cfg.cap) or 0)
	local money = GetMoney and GetMoney() or 0
	local plan, total = M.RestockPlan(wants, math.min(cap, money))
	local bought, missed = {}, {}
	for _, b in ipairs(plan) do
		if b.buys > 0 then
			if b.stack > 1 then
				for _ = 1, b.buys do pcall(BuyMerchantItem, b.index) end -- one bundle per call
			else
				local chunk = 1
				if GetMerchantItemMaxStack then
					local okMax, n = pcall(GetMerchantItemMaxStack, b.index)
					if okMax and tonumber(n) and n >= 1 then chunk = n end
				end
				local left = b.qty
				while left > 0 do
					local n = math.min(chunk, left)
					pcall(BuyMerchantItem, b.index, n)
					left = left - n
				end
			end
			bought[#bought + 1] = b.qty .. " " .. itemName(b.id)
		end
		if b.short > 0 and not b.limited then missed[#missed + 1] = b.short .. " " .. itemName(b.id) end
	end
	if #bought > 0 then BFF.Print(L["Restock: bought %s for %s."]:format(table.concat(bought, ", "), BFF.Coins(total))) end
	if #missed > 0 then
		if money < cap then BFF.Print(L["Restock: not enough gold for %s."]:format(table.concat(missed, ", ")))
		else BFF.Print(L["Restock: the limit of %s per visit left %s unbought."]:format(BFF.Coins(cap), table.concat(missed, ", "))) end
	end
	return plan, total
end

local lastVisit
BFF.On("MERCHANT_SHOW", function()
	local now = GetTime and GetTime() or 0
	if lastVisit and now - lastVisit < 2 then return end -- the event can fire twice for one window
	lastVisit = now
	M.Restock(false)
end)
