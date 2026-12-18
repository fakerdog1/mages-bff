-- Personal Trade matches. Only item targets and preferences go in SavedVariables.
-- No service requests, communication, trades or invitations originate here.
local ADDON, ns = ...
local M, T, L = ns.Mats, ns.Text, ns.L
local S = { lifetime = 900, limit = 80 }
ns.Sourcing = S
local posts, bagNames, lastAlert = {}, nil, -100
local function prefs()
	if not ns.char.sourcing then ns.char.sourcing = { targets = {} } end
	return ns.char.sourcing
end
function S.Enabled() return ns.db.listen.trade and not prefs().paused end
function S.Alerts() return prefs().alerts == true end
function S.SetAlerts(on) prefs().alerts = on and true or nil end
function S.BetterOnly() return prefs().better == true end
function S.SetBetterOnly(on) prefs().better = on and true or nil end
function S.Pause(on)
	prefs().paused = on and true or nil
	if on then posts = {} end
end
function S.Target(id, n)
	local targets = prefs().targets
	if n == nil then return targets[id] or 0 end
	if type(id) ~= "number" or id < 1 or id > 9999999 or id ~= math.floor(id) then return false end
	if type(n) ~= "number" or n < 0 or n > 99999 or n ~= math.floor(n) then return false end
	targets[id] = n > 0 and n or nil
	return true
end

-- Keep the larger of the manual floor and the shopping list after filling accepted jobs.
-- Customer supplies already in our bags are never available for sale.
function S.Stock()
	local stock = {}
	local function item(id, name)
		local row = stock[id]
		if not row then
			row = { id = id, name = name, keep = 0, shopping = 0, orders = 0, held = 0 }
			stock[id] = row
		end
		row.name = row.name or name
		return row
	end
	for id, n in pairs(prefs().targets) do item(id).keep = n end
	for _, id in ipairs(ns.moduleOrder) do
		local mod = ns.modules[id]
		if mod.stockTargets then
			for _, r in ipairs(mod.stockTargets()) do
				if r.id then
					local row = item(r.id, r.name)
					row.shopping = row.shopping + r.need
				end
			end
		end
	end
	for _, t in ipairs(ns.queue and ns.queue.tickets or {}) do
		local function hold(items)
			for id, n in pairs(items or {}) do
				local row = item(id)
				row.held = row.held + n
			end
		end
		hold(t.matsGot)
		hold(t.matsLoose)
		if t.stage ~= "lead" and t.stage ~= "done" then
			for _, line in ipairs(t.lines or {}) do
				local info = M.Info(line)
				if info and not info.theirs then
					for _, r in ipairs(info.reagents) do
						if r.id then
							local row = item(r.id, r.name)
							row.orders = row.orders + (r.count or 1)
						end
					end
				end
			end
		end
	end
	for id, row in pairs(stock) do
		row.name = M.ItemName(id) or row.name or ("#" .. id)
		row.goal = row.orders + math.max(row.keep, row.shopping)
	end
	return stock
end
function S.Balance(row)
	local have = M.Count(row.id)
	if not have then return nil end
	return math.max(0, have - (row.held or 0)) - (row.goal or 0), have
end

local function material(id)
	local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if not info then return false end
	local _, _, _, _, _, class = info(id)
	return class == 7 or class == 5 -- trade goods or reagents
end
local function namesInBags()
	if bagNames then return bagNames end
	local names = {}
	local slots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
	local at = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
	if slots and at then
		for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
			for slot = 1, slots(bag) or 0 do
				local id = at(bag, slot)
				if id and not names[id] and material(id) then names[id] = M.ItemName(id) end
			end
		end
	end
	bagNames = names
	return names
end
ns.On("BAG_UPDATE_DELAYED", function() bagNames = nil end)
ns.On("GET_ITEM_INFO_RECEIVED", function() bagNames = nil end)

local buy = { wtb=true, buying=true, buy=true, achete=true, achat=true, ach=true }
local sell = { wts=true, selling=true, sell=true, vends=true, vend=true, vente=true }
local units = { ea=true, each=true, piece=true, unite=true, u=true }
local function quantity(s)
	local n = tonumber(s)
	if n and n > 0 and n <= 99999 then return n end
end
-- Preserve decimals through normalization. A bare amount is ambiguous (stack or each).
local function price(s)
	if s:find(" stack") or s:find(" lot") or s:find(" total ") or s:find(" all ") or s:find(" or ") or s:find(" ou ") then return end
	local each = false
	for word in s:gmatch("%a+") do if units[word] then each = true end end
	if not each and not s:find(" per item ") and not s:find(" per unit ") and not s:match(" per $") then return end
	local parts, prev = {}, math.huge
	s = s:gsub("bffpoint", ".")
	for number, coin in s:gmatch("(%d+%.?%d*)%s*(%a+)") do
		local scale = ns.Pricing.parseMoney("1" .. coin)
		if not scale or scale >= prev then return end
		prev = scale
		parts[#parts + 1] = number .. coin
	end
	local n = ns.Pricing.parseMoney(table.concat(parts, " "))
	if n and n > 0 and n < 10000000000 then return n end
end

-- Single-material posts only. Prefer exact link IDs. Plain names must be known to
-- this character and adjacent to the buy/sell verb or quantity.
function S.Parse(text, stock, names)
	if type(text) ~= "string" or #text > 1024 then return end
	local link, count = nil, 0
	text = text:gsub("|H([^|]+)|h.-|h", function(data)
		count, link = count + 1, tonumber(data:match("^item:(%d+)"))
		return " bffitem "
	end)
	if count > 1 or (count == 1 and (not link or link < 1 or link > 9999999)) then return end
	local s = T.normalize((text:gsub("(%d)[.,](%d)", "%1bffpoint%2"):gsub("(%d)[xX](%a)", "%1x %2")))
	local verb, side
	for word in s:gmatch("%a+") do
		if buy[word] or sell[word] then
			if verb then return end
			verb, side = word, buy[word] and "buyer" or "seller"
		end
	end
	if not verb or not s:find(" " .. verb .. " ", 1, true) then return end
	if verb ~= "wtb" and verb ~= "wts" and not s:match("^ " .. verb .. " ")
		and not s:find(" want to " .. verb .. " ", 1, true) and not s:match("^ j " .. verb .. " ")
		and not s:match("^ je " .. verb .. " ") then return end
	stock = stock or S.Stock()
	local id = link
	if link then
		if not stock[id] and not material(id) then return end
	else
		local longest
		local function consider(key, name)
			if not name or name:sub(1, 1) == "#" then return end
			local pattern = T.normalize(name)
			if #pattern > 3 and s:find(pattern, 1, true) and (not longest or #pattern > #longest) then
				id, longest = key, pattern
			end
		end
		for key, row in pairs(stock) do consider(key, row.name) end
		for key, name in pairs(names or namesInBags()) do consider(key, name) end
		if not id then return end
		s = s:gsub(longest, " bffitem ", 1)
	end
	local before, after = s:match("^(.-) bffitem (.*)$")
	if not before or after:find(" and ") or after:find(" et ") or after:find(" bffitem ") then return end
	-- An unlinked name must end at the item, never halfway through a longer name.
	if not link and after ~= "" and not after:match("^%d") and not after:match("^x%s*%d") then
		local word = after:match("^%a+")
		if word ~= verb and word ~= "for" and word ~= "at" and word ~= "pst" and word ~= "en" and word ~= "a"
			and word ~= "pour" and word ~= "whisper" and word ~= "mp" and word ~= "bulk" then return end
	end
	local prefix = before:match("(%d+)%s*x?$") or before:match("x%s*(%d+)$")
	local suffix = after:match("^x%s*(%d+)") or after:match("^(%d+)%s*x ")
		or after:match("^(%d+) %d") or after:match("^(%d+) $")
	local n = quantity(prefix or suffix)
	local stack = before:find("stack") or before:find("lot ") or after:match("^%d+ stacks? ")
	if stack then n = nil end
	local head = before:match(" " .. verb .. " (.+)$")
	if head and not (head:match("^x?%s*%d+%s*x?$") or stack or head == "bulk" or head == "all") then return end
	if not link and not (before:match(verb .. "$") or prefix or after:match("^" .. verb .. " ") or stack or head == "bulk" or head == "all") then return end
	local rest = " " .. after:gsub("^x%s*%d+ ", ""):gsub("^%d+%s*x ", "")
	return { id = id, side = side, qty = n, price = not stack and price(rest) or nil }, stock
end

local function prune(now)
	for i = #posts, 1, -1 do
		if now - posts[i].at >= S.lifetime then table.remove(posts, i) end
	end
end
-- Cache per refresh only. Many posts for one reagent need one bag count and AH lookup.
local function match(p, stock)
	local row = stock[p.id]
	if not row then
		row = { id = p.id }
		stock[p.id] = row
	end
	if not row.checked then
		row.checked, row.balance = true, S.Balance(row)
		row.name = row.name or M.ItemName(p.id) or ("#" .. p.id)
	end
	local balance = row.balance
	if not balance or (p.side == "buyer" and balance <= 0) or (p.side == "seller" and balance >= 0) then return end
	local n = math.abs(balance)
	if row.ah == nil then row.ah = ns.Auction.Price(p.id) or false end
	local ah = row.ah or nil
	local qty = math.min(p.qty or n, n)
	local delta = p.price and ah and (p.side == "seller" and (ah - p.price) or (p.price - ah))
	if S.BetterOnly() and (not delta or delta <= 0) then return end
	return { post = p, name = row.name, balance = balance,
		qty = qty, ah = ah, delta = delta, total = p.qty and delta and delta * qty }
end
function S.Matches()
	local list = {}
	if not S.Enabled() then return list end
	prune(GetTime())
	local stock = S.Stock()
	for _, p in ipairs(posts) do
		if not ns.Customers.Blocked(ns.KeyOf(p.sender)) then
			local row = match(p, stock)
			if row then list[#list + 1] = row end
		end
	end
	return list
end
local function hear(text, sender, _, channelName, _, _, zoneID, _, baseName)
	if not S.Enabled() or ns.Secret(zoneID) or ns.Secret(channelName) or ns.Secret(baseName) then return end
	if type(text) ~= "string" or type(sender) ~= "string" or sender == "" or ns.IsMe(sender) then return end
	if ns.Radar.ChannelKind(baseName and baseName ~= "" and baseName or channelName) ~= "trade" then return end
	if zoneID ~= 2 and zoneID ~= 42 and zoneID ~= 46 then return end
	if ns.Customers.Blocked(ns.KeyOf(sender)) then return end
	local p, stock = S.Parse(text)
	if not p then return end
	local now = GetTime()
	prune(now)
	local repeatAt
	for i, old in ipairs(posts) do
		if old.id == p.id and old.sender == sender and old.side == p.side then
			repeatAt = old.alertAt
			table.remove(posts, i)
			break
		end
	end
	p.at, p.sender, p.alertAt = now, sender, repeatAt
	table.insert(posts, 1, p)
	if #posts > S.limit then table.remove(posts) end
	if S.Alerts() and now - lastAlert >= 10 and (not repeatAt or now - repeatAt >= 300) then
		local row = match(p, stock)
		if row then
			p.alertAt, lastAlert = now, now
			local action = p.side == "seller" and L["Buy from %s"] or L["Sell to %s"]
			local each = p.price and (" · " .. L["Each %s"]:format(ns.Pricing.money(p.price, ns.Lang()))) or ""
			local qty = p.qty and (" × " .. row.qty) or ""
			ns.Print(("%s%s · %s%s · /bff mats"):format(row.name, qty, action:format(sender), each))
		end
	end
	ns.Signal("SOURCING_CHANGED")
end
ns.Listen("READY", function() ns.On("CHAT_MSG_CHANNEL", hear) end)
