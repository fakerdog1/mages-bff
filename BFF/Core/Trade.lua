-- The trade window: who it is with, what we hand over, what we are paid. Counted only when the trade completes.
local ADDON, ns = ...
local Tr = {}
ns.Trade = Tr

local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local itemIdAt = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
local pickup = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
local trade -- the open trade

local function slotCount(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
		if ok and type(info) == "table" then return info.stackCount or 1, info.isLocked end
		return 0
	end
	if GetContainerItemInfo then
		local ok, _, count, locked = pcall(GetContainerItemInfo, bag, slot)
		if ok then return count or 0, locked end
	end
	return 0
end

-- Bag stacks of the given item IDs, in the order of `ids` (best first), bigger stacks first. Modules use this to
-- know their stock.
function ns.FindStacks(ids)
	local rank, found = {}, {}
	for i, id in ipairs(ids) do rank[id] = i end
	if not (numSlots and itemIdAt) then return found end
	for bag = 0, (NUM_BAG_SLOTS or 4) do
		local ok, n = pcall(numSlots, bag)
		for slot = 1, (ok and tonumber(n) or 0) do
			local ok2, id = pcall(itemIdAt, bag, slot)
			if ok2 and id and rank[id] then
				local count, locked = slotCount(bag, slot)
				if not locked and count > 0 then
					found[#found + 1] = { bag = bag, slot = slot, id = id, count = count, rank = rank[id] }
				end
			end
		end
	end
	table.sort(found, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.count > b.count
	end)
	return found
end

local function freeSlot()
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		if not GetTradePlayerItemInfo(i) then return i end
	end
	return nil
end

-- Puts stacks into the trade window, one every 0.3 s. list = { idList, idList, ... }: one entry per stack, each a
-- list of acceptable item IDs, best first. A stack already in the window is locked, so each step finds the next.
function Tr.Place(list)
	local t = trade
	if not t or #list == 0 then return end
	t.pending = t.pending or {}
	for _, ids in ipairs(list) do t.pending[#t.pending + 1] = ids end
	if t.placing then return end
	t.placing = true
	local function step()
		local ids = table.remove(t.pending, 1)
		if not ids or trade ~= t or not (TradeFrame and TradeFrame:IsShown()) then
			t.placing = false
			return
		end
		local slot, item = freeSlot(), ns.FindStacks(ids)[1]
		if not slot then
			t.placing, t.pending = false, {}
			return
		end
		if item and pickup then
			if ClearCursor then ClearCursor() end
			if pcall(pickup, item.bag, item.slot) then pcall(ClickTradeButton, slot) end
		end
		C_Timer.After(0.3, step)
	end
	step()
end

-- Fills the window with what the ticket's player is getting (the user's button, or automatic at level 3).
-- A ticket can hold several services (water, food, an enchant): each module names the stacks of its own lines.
-- Asked line by line, so we know which line a stack is for; a stack already handed over in an earlier trade
-- (l.handed) is not placed again.
local function perLine(m, t)
	local whole, out, n = nil, {}, 0
	local ok, items = pcall(m.tradeItems, t)
	if ok and type(items) == "table" then whole = items end
	if not whole then return {}, {} end
	for _, l in ipairs(t.lines) do
		if not l.done then
			local ok2, mine = pcall(m.tradeItems, setmetatable({ lines = { l } }, { __index = t }))
			if ok2 and type(mine) == "table" and #mine > 0 then
				out[#out + 1] = { line = l, items = mine }
				n = n + #mine
			end
		end
	end
	if n ~= #whole then return whole, {} end -- the module does not answer per line: take its list as it is
	return whole, out
end
function Tr.Fill()
	if not trade or not trade.ticket then return end
	local list = {}
	for _, m in ipairs(ns.ActiveModules()) do
		if m.tradeItems then
			local whole, lines = perLine(m, trade.ticket)
			if #lines == 0 then
				for _, ids in ipairs(whole) do list[#list + 1] = ids end
			else
				for _, e in ipairs(lines) do
					for i = (e.line.handed or 0) + 1, #e.items do list[#list + 1] = e.items[i] end
				end
			end
		end
	end
	Tr.Place(list)
end

-- After a trade: which stacks went to which line. stacks = { [itemID] = number of slots }. Adds to l.handed.
function Tr.Match(t, stacks)
	local pool, hit = {}, 0
	for id, n in pairs(stacks or {}) do pool[id] = n end
	for _, m in ipairs(ns.ActiveModules()) do
		if m.tradeItems then
			local _, lines = perLine(m, t)
			for _, e in ipairs(lines) do
				for i = (e.line.handed or 0) + 1, #e.items do
					local found
					for _, id in ipairs(e.items[i]) do
						if (pool[id] or 0) > 0 then found = id break end
					end
					if not found then break end
					pool[found] = pool[found] - 1
					e.line.handed = (e.line.handed or 0) + 1
					hit = hit + 1
				end
			end
		end
	end
	return hit
end

-- How the money of one trade divides over the lines of the ticket: in line order, each line up to what it still
-- costs (l.paid remembers what earlier trades covered, so nothing is counted twice). What is left over is the tip
-- and stays out of the parts. Returns { { service, item, copper }, ... } for every line, and the tip.
function Tr.Split(t, money)
	local parts, left = {}, math.max(0, tonumber(money) or 0)
	if ns.Desk and ns.Desk.Owes then
		local ok, owes = pcall(ns.Desk.Owes, t)
		if ok and type(owes) == "number" then left = math.min(left, owes) end
	end
	local budget = left
	for _, l in ipairs(t.lines) do
		if #parts >= 8 then break end
		local share = 0
		if (l.state == "ready" or l.done) and ns.Desk and ns.Desk.PriceOf then
			local ok, cfg = pcall(ns.Desk.PriceOf, l, t)
			local need = ok and ns.Pricing.required(cfg, l.qty or 1) or 0
			share = math.max(0, math.min(left, need - (l.paid or 0)))
		end
		if share > 0 then l.paid, left = (l.paid or 0) + share, left - share end
		parts[#parts + 1] = { l.service, l.item, share }
	end
	return parts, math.max(0, (tonumber(money) or 0) - (budget - left))
end

local function snapshot()
	if not trade or trade.done then return end
	if TradeFrame and not TradeFrame:IsShown() then return end
	local given, stacks = {}, {}
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local link = GetTradePlayerItemLink and GetTradePlayerItemLink(i)
		local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
		if id then
			local _, _, n = GetTradePlayerItemInfo(i)
			given[id] = (given[id] or 0) + (tonumber(n) or 1)
			stacks[id] = (stacks[id] or 0) + 1
		end
	end
	trade.given, trade.stacks = given, stacks
	local ok, money = pcall(GetTargetTradeMoney)
	if ok and type(money) == "number" then trade.money = money end
end

local function finish(t)
	if not t or t.done then return end
	t.done = true
	if trade == t then trade = nil end
	local have = GetMoney and GetMoney() or nil
	local gained = (have and t.startMoney) and (have - t.startMoney) or 0
	if not t.completed and gained <= 0 then
		ns.Signal("DESK_CHANGED")
		return -- cancelled: nothing counts
	end
	local money = gained > 0 and gained or (t.completed and t.money or 0)
	-- One trade can serve a whole mixed ticket: the stacks are matched to their lines, the money is divided over
	-- the lines, then the Desk closes the lines (each module through its own hook) and books ONE payment.
	local ticket = t.name and ns.Desk.FindByUnitName(t.name) or nil
	if ticket then
		-- the materials for one more of what they ordered: on the order before the money is shared out (Mats.lua)
		if t.completed and ns.Mats and ns.Mats.Extra then pcall(ns.Mats.Extra, ticket) end
	end
	-- materials for something that is not on their order: found by its recipe, or they are asked (Mats.lua)
	if t.completed and t.name and ns.Mats and ns.Mats.Discover then
		pcall(ns.Mats.Discover, t.name, next(t.given or {}) ~= nil)
		ticket = ns.Desk.FindByUnitName(t.name)
	end
	if ticket then
		local handed = t.completed and Tr.Match(ticket, t.stacks) or 0
		local parts, tip = Tr.Split(ticket, money)
		ticket.lastTrade = { money = money, tip = tip, parts = parts, handed = handed }
		if money > 0 then ns.Customers.pending = { key = ticket.key, parts = parts } end
	end
	ns.Desk.OnTrade(t.name, money, t.completed and t.given or {})
	ns.Customers.pending = nil
end

function Tr.Current() return trade end

ns.Listen("READY", function()
	ns.On("TRADE_SHOW", function()
		local ok, first, second = pcall(UnitName, "NPC")
		local name = ok and type(first) == "string" and first or nil
		if name and type(second) == "string" and second ~= "" and second ~= (GetRealmName and GetRealmName()) and not second:find("-", 1, true) then
			name = first .. " " .. second
		end
		trade = { name = name, money = 0, given = {}, stacks = {}, startMoney = GetMoney and GetMoney() or nil }
		trade.ticket = name and ns.Desk.FindByUnitName(name) or nil
		if ns.Mats then ns.Mats.OnTradeOpened() end
		if ns.Guards then ns.Guards.OnShow(trade) end
		if trade.ticket then
			trade.ticket.tradeOffered = true
			if ns.Desk.Auto() >= 3 then C_Timer.After(0.4, Tr.Fill) end
		end
		ns.Signal("DESK_CHANGED")
	end)
	ns.On("TRADE_MONEY_CHANGED", function()
		snapshot()
		if ns.Guards and trade then ns.Guards.OnMoney(trade) end
	end)
	ns.On("TRADE_ACCEPT_UPDATE", function(mine, theirs)
		snapshot()
		if ns.Mats and trade then ns.Mats.OnTradeItems(true) end
		if ns.Guards and trade then ns.Guards.OnAccept(trade, mine, theirs) end
	end)
	-- their side of the window changed (the event is old and stable, but registering is guarded all the same)
	pcall(ns.On, "TRADE_TARGET_ITEM_CHANGED", function()
		if ns.Mats and trade then ns.Mats.OnTradeItems() end
	end)
	ns.On("TRADE_PLAYER_ITEM_CHANGED", snapshot)
	ns.On("UI_INFO_MESSAGE", function(a, b)
		local msg = type(b) == "string" and b or a
		if trade and msg == (ERR_TRADE_COMPLETE or "Trade complete.") then
			snapshot()
			trade.completed = true
		end
	end)
	ns.On("TRADE_CLOSED", function()
		local t = trade
		if ns.Guards then ns.Guards.OnClose(t) end
		if t then C_Timer.After(1, function() finish(t) end) end
	end)
end)
