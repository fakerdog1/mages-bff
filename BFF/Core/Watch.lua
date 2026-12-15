-- The market around you. Watch: other sellers' adverts in public channels (who, what, at what price), kept for the
-- session only. Demand: how many requests came in each hour of the day, by service and city or item, saved for 30
-- days (account-wide, db.demand). Pure Lua apart from the two listeners at the bottom.
local ADDON, ns = ...
local L = ns.L
local T = ns.Text
ns.AddStrings("frFR", {
	["Portals"] = "Portails", ["Water"] = "Eau", ["Food"] = "Nourriture", ["Enchanting"] = "Enchantement",
	["no other seller in the last 15 minutes"] = "aucun autre vendeur depuis 15 minutes",
	["%d seller"] = "%d vendeur", ["%d sellers"] = "%d vendeurs",
})

local W = {}
ns.Watch = W
W.WINDOW = 900     -- seconds: "active" means an advert in the last 15 minutes
W.MAX_SELLERS = 30 -- per service
W.MAX_PRICES = 5   -- quoted prices kept per seller

-- Words that make a public line an advert, and the words of each service. Modules may add theirs.
W.sell = { "wts", "selling", "sell", "sells", "offering", "lfw", "looking for work", "your mats", "free port", "free ports",
	"free portal", "free portals", "portals up", "vends", "vend", "vente", "propose", "dispo pour", "tes compos", "vos compos" }
W.buy = { "wtb", "buying", "lf", "need", "any", "anyone", "who", "cherche", "recherche", "besoin", "achete", "qui", "qqn" }
W.services = {}
W.order = {}
function W.AddService(id, title, words)
	if not W.services[id] then W.order[#W.order + 1] = id end
	W.services[id] = { title = title, words = words }
end
W.AddService("portal", "Portals", { "portal", "portals", "port", "ports", "portail", "portails", "tp", "teleport" })
W.AddService("water", "Water", { "water", "eau", "drinks", "boissons" })
W.AddService("food", "Food", { "food", "bread", "bouffe", "pain", "nourriture" })
W.AddService("enchant", "Enchanting", { "enchant", "enchants", "enchanting", "enchanter", "ench", "enchanteur",
	"enchanteresse", "enchantement", "enchantements", "enchantment", "enchantments" })

-- The first price quoted in a line ("5g", "50 silver", "2po 50pa"), in copper, or nil.
local UNITS = { { "g", 10000 }, { "gold", 10000 }, { "po", 10000 }, { "s", 100 }, { "silver", 100 }, { "pa", 100 } }
function W.priceIn(t)
	local best, at
	for _, u in ipairs(UNITS) do
		local from, _, n = t:find(" (%d+) ?" .. u[1] .. " ")
		if from and (not at or from < at) and tonumber(n) < 10000 then best, at = tonumber(n) * u[2], from end
	end
	if not best then return nil end
	-- "2g 50s": the silver right behind the gold belongs to the same price
	if best >= 10000 then
		local s = t:sub(at):match("^ %d+ ?%a+ (%d+) ?s ") or t:sub(at):match("^ %d+ ?%a+ (%d+) ?silver ")
			or t:sub(at):match("^ %d+ ?%a+ (%d+) ?pa ")
		if s and tonumber(s) < 100 then best = best + tonumber(s) * 100 end
	end
	return best
end

-- Reads a public line as a seller's advert: { services = { "portal", ... }, price = copper or nil }, or nil.
-- "WTB port, selling nothing" style lines with a buying word in front are requests, not adverts.
function W.Read(message)
	if type(message) ~= "string" or message == "" then return nil end
	local t = T.normalize(message)
	local sells = T.hasAny(t, W.sell)
	if not sells then return nil end
	local sellAt = t:find(" " .. sells .. " ", 1, true)
	for _, b in ipairs(W.buy) do
		local at = t:find(" " .. b .. " ", 1, true)
		if at and at < sellAt then return nil end
	end
	local found = {}
	for _, id in ipairs(W.order) do
		if T.hasAny(t, W.services[id].words) then found[#found + 1] = id end
	end
	if #found == 0 then return nil end
	return { services = found, price = W.priceIn(t) }
end

W.sellers = {} -- service -> list of { key, name, at, prices = { copper, ... }, channel }, newest first
function W.Note(sender, message, channel, now)
	local ad = W.Read(message)
	if not ad then return nil end
	local key = ns.KeyOf and ns.KeyOf(sender) or tostring(sender):lower()
	if not key then return nil end
	now = now or (GetTime and GetTime()) or 0
	for _, id in ipairs(ad.services) do
		local list = W.sellers[id] or {}
		W.sellers[id] = list
		local entry
		for i, e in ipairs(list) do
			if e.key == key then entry = table.remove(list, i) break end
		end
		entry = entry or { key = key, name = ns.FirstName and ns.FirstName(sender) or sender, prices = {} }
		entry.at, entry.channel = now, channel
		if ad.price then
			table.insert(entry.prices, 1, ad.price)
			while #entry.prices > W.MAX_PRICES do table.remove(entry.prices) end
		end
		table.insert(list, 1, entry)
		while #list > W.MAX_SELLERS do table.remove(list) end
	end
	if ns.Signal then ns.Signal("WATCH_CHANGED") end
	return ad
end

-- The sellers of a service seen in the last 15 minutes: count, lowest and highest quoted price, the list.
function W.Active(service, now)
	now = now or (GetTime and GetTime()) or 0
	local n, low, high, who = 0, nil, nil, {}
	for _, e in ipairs(W.sellers[service] or {}) do
		if now - e.at <= W.WINDOW then
			n = n + 1
			who[#who + 1] = e
			local p = e.prices[1]
			if p then
				low = (not low or p < low) and p or low
				high = (not high or p > high) and p or high
			end
		end
	end
	return n, low, high, who
end

-- One line per service with active sellers: { service, title, count, low, high, names }.
function W.Rows(now)
	local rows = {}
	for _, id in ipairs(W.order) do
		local n, low, high, who = W.Active(id, now)
		if n > 0 then
			local names = {}
			for i = 1, math.min(#who, 4) do names[i] = who[i].name end
			rows[#rows + 1] = { service = id, title = L[W.services[id].title], count = n, low = low, high = high,
				names = table.concat(names, ", ") }
		end
	end
	return rows
end

-- "Portals: 3 sellers (20s - 1g) · Enchanting: 1 seller". `coins` formats money (BFF.Coins by default).
function W.Summary(now, coins)
	coins = coins or ns.Coins or tostring
	local parts = {}
	for _, r in ipairs(W.Rows(now)) do
		local s = r.title .. ": " .. (r.count == 1 and L["%d seller"] or L["%d sellers"]):format(r.count)
		if r.low then
			s = s .. " (" .. coins(r.low) .. ((r.high and r.high ~= r.low) and (" - " .. coins(r.high)) or "") .. ")"
		end
		parts[#parts + 1] = s
	end
	if #parts == 0 then return L["no other seller in the last 15 minutes"] end
	return table.concat(parts, " \194\183 ")
end

-- ---------------------------------------------------------------------------------------------
-- Demand by hour. db.demand.days["2026-12-07"][hour 0-23]["portal:SW"] = requests.
local D = {}
ns.Demand = D
D.DAYS = 30
D.KEYS = 40 -- different service:item keys counted in one hour; the rest go to "service" alone

function D.Store()
	local db = ns.db
	if not db then return nil end
	if type(db.demand) ~= "table" then db.demand = {} end
	if type(db.demand.days) ~= "table" then db.demand.days = {} end
	return db.demand
end
-- Keeps the newest 30 days.
function D.Trim(store)
	local days = {}
	for day in pairs(store.days) do days[#days + 1] = day end
	table.sort(days)
	for i = 1, #days - D.DAYS do store.days[days[i]] = nil end
end
-- Counts one ticket's lines in the bucket of `day` ("2026-12-07") and `hour` (0-23).
function D.Count(ticket, day, hour, store)
	store = store or D.Store()
	if not store or type(ticket) ~= "table" then return end
	hour = math.max(0, math.min(23, math.floor(tonumber(hour) or 0)))
	day = tostring(day or "?")
	local fresh = store.days[day] == nil
	local d = store.days[day] or {}
	store.days[day] = d
	local bucket = d[hour] or {}
	d[hour] = bucket
	for _, line in ipairs(ticket.lines or {}) do
		if line.service then
			local key = line.service .. (line.item and (":" .. tostring(line.item)) or "")
			if bucket[key] == nil then
				local n = 0
				for _ in pairs(bucket) do n = n + 1 end
				if n >= D.KEYS then key = line.service end
			end
			bucket[key] = (bucket[key] or 0) + 1
		end
	end
	if fresh then D.Trim(store) end
end
-- What other sellers with the addon heard in other zones (Core/Net.lua), kept in the background: db.demand.far, the
-- same shape as the days above and the same thirty days. It is never added to your own numbers; the Market panel
-- draws it behind them. Sellers in one zone hear the same chat, so for one zone, thing and hour the highest count
-- any of them reported is kept, not their sum.
-- What became of our invitations, per day: sent, joined, declined, and "already in a group" (somebody else had
-- them first, or they were grouped when they asked). "instant" = sent on our own within a second of their line,
-- so it tells whether the ones we lose are lost by speed or by asking first. All services together.
local FIELDS = { "sent", "instant", "joined", "other", "otherInstant", "declined" }
function D.InviteStore()
	local store = D.Store()
	if not store then return nil end
	if type(store.inv) ~= "table" then store.inv = {} end
	return store.inv
end
local function bump(what, day)
	local inv = D.InviteStore()
	if not inv then return end
	day = day or (date and date("%Y-%m-%d")) or "?"
	if type(inv[day]) ~= "table" then
		inv[day] = {}
		local days = {}
		for d in pairs(inv) do days[#days + 1] = d end
		table.sort(days)
		for i = 1, #days - D.DAYS do inv[days[i]] = nil end -- the newest 30 days
	end
	inv[day][what] = (tonumber(inv[day][what]) or 0) + 1
end
function D.Invited(instant, day)
	bump("sent", day)
	if instant then bump("instant", day) end
end
-- how = "joined" | "other" | "declined"
function D.Answered(how, instant, day)
	bump(how, day)
	if how == "other" and instant then bump("otherInstant", day) end
end
-- Totals over the newest `days` days that have anything (default 7).
function D.InviteSum(days)
	local inv, sum, list = D.InviteStore(), {}, {}
	for _, f in ipairs(FIELDS) do sum[f] = 0 end
	if not inv then return sum end
	for day in pairs(inv) do list[#list + 1] = day end
	table.sort(list, function(a, b) return a > b end)
	for i = 1, math.min(days or 7, #list) do
		for _, f in ipairs(FIELDS) do sum[f] = sum[f] + (tonumber(inv[list[i]][f]) or 0) end
	end
	sum.days = math.min(days or 7, #list)
	return sum
end
function D.FarStore()
	local store = D.Store()
	if not store then return nil end
	if type(store.far) ~= "table" then store.far = {} end
	if type(store.far.days) ~= "table" then store.far.days = {} end
	return store.far
end
local farSeen, farKept = {}, {} -- this session: slot -> sender -> count, and slot -> what is saved of it
function D.Far(from, zone, key, n, day, hour, store)
	n = tonumber(n) or 0
	if n <= 0 or type(key) ~= "string" or key == "" then return 0 end
	store = store or D.FarStore()
	if not store then return 0 end
	day = tostring(day or (date and date("%Y-%m-%d")) or "?")
	hour = math.max(0, math.min(23, math.floor(tonumber(hour or (date and date("%H"))) or 0)))
	local slot = day .. "|" .. hour .. "|" .. tostring(zone) .. "|" .. key
	local seen = farSeen[slot] or {}
	farSeen[slot] = seen
	seen[tostring(from)] = (seen[tostring(from)] or 0) + n
	local best = 0
	for _, v in pairs(seen) do if v > best then best = v end end
	local more = best - (farKept[slot] or 0)
	if more <= 0 then return 0 end
	farKept[slot] = best
	local fresh = store.days[day] == nil
	local d = store.days[day] or {}
	store.days[day] = d
	local bucket = d[hour] or {}
	d[hour] = bucket
	if bucket[key] == nil then
		local count = 0
		for _ in pairs(bucket) do count = count + 1 end
		if count >= D.KEYS then key = key:match("^([^:]+)") or key end
	end
	bucket[key] = (bucket[key] or 0) + more
	if fresh then D.Trim(store) end
	return more
end
-- Asked for, and no request is listed for it (a service you switched off): counted all the same, so the Market
-- panel knows what is asked while you are not selling it. Somebody who repeats the line every half minute is
-- counted once in ten minutes for the same thing.
D.AGAIN = 600
local counted = {}
function D.Extra(who, lines, at)
	at = at or (GetTime and GetTime()) or 0
	local fresh = {}
	for _, line in ipairs(lines or {}) do
		if line.service then
			local key = tostring(who) .. "|" .. line.service .. ":" .. tostring(line.item)
			if not counted[key] or at - counted[key] >= D.AGAIN then
				counted[key] = at
				fresh[#fresh + 1] = line
			end
		end
	end
	if #fresh == 0 then return 0 end
	D.Count({ lines = fresh }, date and date("%Y-%m-%d") or "?", date and tonumber(date("%H")) or 0)
	ns.Signal("DEMAND_CHANGED")
	return #fresh
end
local function serviceOf(key) return key:match("^([^:]+)") end
-- Requests per hour of the day over the saved days: hours[0..23], the highest value, the total.
-- service = nil for everything. weekday = 1 (Monday) to 7: that day of the week only.
function D.ByHour(service, store, weekday)
	store = store or D.Store()
	local hours, max, total = {}, 0, 0
	for h = 0, 23 do hours[h] = 0 end
	for day, d in pairs(store and store.days or {}) do
		for h, bucket in pairs(weekday and D.Weekday(day) ~= weekday and {} or d) do
			if hours[h] then
				for key, n in pairs(bucket) do
					if not service or serviceOf(key) == service then hours[h] = hours[h] + n end
				end
			end
		end
	end
	for h = 0, 23 do
		total = total + hours[h]
		if hours[h] > max then max = hours[h] end
	end
	return hours, max, total
end
-- The most asked service:item keys: { { key, service, item, count }, ... }, at most `max`.
function D.Top(max, service, store)
	store = store or D.Store()
	local sum = {}
	for _, d in pairs(store and store.days or {}) do
		for _, bucket in pairs(d) do
			for key, n in pairs(bucket) do
				if not service or serviceOf(key) == service then sum[key] = (sum[key] or 0) + n end
			end
		end
	end
	local list = {}
	for key, n in pairs(sum) do
		list[#list + 1] = { key = key, service = serviceOf(key), item = key:match(":(.+)$"), count = n }
	end
	table.sort(list, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.key < b.key end)
	while #list > (max or 8) do table.remove(list) end
	return list
end
-- The day of the week of "2026-12-07": 1 Monday ... 7 Sunday, or nil. Worked out from the date itself, so the
-- same answer everywhere.
local SHIFT = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
function D.Weekday(day)
	local y, m, d = tostring(day):match("^(%d+)-(%d+)-(%d+)$")
	y, m, d = tonumber(y), tonumber(m), tonumber(d)
	if not (y and m and d) or m < 1 or m > 12 then return nil end
	if m < 3 then y = y - 1 end
	local w = (y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + SHIFT[m] + d) % 7 -- 0 Sunday
	return w == 0 and 7 or w
end
-- Requests per day of the week and hour over the saved days: grid[1..7][0..23] (1 Monday), the highest value,
-- the total, and the total of each day. service = nil for everything.
function D.ByWeek(service, store)
	store = store or D.Store()
	local grid, perDay, max, total = {}, {}, 0, 0
	for w = 1, 7 do
		grid[w], perDay[w] = {}, 0
		for h = 0, 23 do grid[w][h] = 0 end
	end
	for day, d in pairs(store and store.days or {}) do
		local row = grid[D.Weekday(day) or 0]
		if row then
			for h, bucket in pairs(d) do
				if row[h] then
					for key, n in pairs(bucket) do
						if not service or serviceOf(key) == service then row[h] = row[h] + n end
					end
				end
			end
		end
	end
	for w = 1, 7 do
		for h = 0, 23 do
			local n = grid[w][h]
			perDay[w], total = perDay[w] + n, total + n
			if n > max then max = n end
		end
	end
	return grid, max, total, perDay
end
-- The busiest hours of the week: { { day = 1..7, hour = 0..23, count = }, ... }, at most `max`.
function D.Best(max, service, store)
	local grid = D.ByWeek(service, store)
	local list = {}
	for w = 1, 7 do
		for h = 0, 23 do
			if grid[w][h] > 0 then list[#list + 1] = { day = w, hour = h, count = grid[w][h] } end
		end
	end
	table.sort(list, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		if a.day ~= b.day then return a.day < b.day end
		return a.hour < b.hour
	end)
	while #list > (max or 3) do table.remove(list) end
	return list
end
-- What is asked most, in two lists: what you can do and what you cannot. can(row) says which: true, false, or nil
-- for a row that belongs in neither ("LF enchanter" names nothing). At most `max` rows each.
function D.Split(max, service, can, store)
	local have, lack = {}, {}
	for _, row in ipairs(D.Top(100000, service, store)) do
		local ok, mine = pcall(can, row)
		local list = ok and ((mine == true and have) or (mine == false and lack)) or nil
		if list and #list < (max or 6) then list[#list + 1] = row end
	end
	return have, lack
end
-- The services that have been asked for, sorted.
function D.Services(store)
	store = store or D.Store()
	local seen, list = {}, {}
	for _, d in pairs(store and store.days or {}) do
		for _, bucket in pairs(d) do
			for key in pairs(bucket) do
				local s = serviceOf(key)
				if s and not seen[s] then seen[s] = true list[#list + 1] = s end
			end
		end
	end
	table.sort(list)
	return list
end
function D.Days(store)
	store = store or D.Store()
	local n = 0
	for _ in pairs(store and store.days or {}) do n = n + 1 end
	return n
end

ns.Listen("READY", function()
	local store = D.Store()
	if store then D.Trim(store) end
	if D.FarStore() then D.Trim(D.FarStore()) end
	ns.Listen("NEW_REQUEST", function(ticket)
		local day = date and date("%Y-%m-%d") or "?"
		local hour = date and tonumber(date("%H")) or 0
		D.Count(ticket, day, hour)
		ns.Signal("DEMAND_CHANGED")
	end)
	local function heard(text, sender, channel)
		if ns.IsMe(sender) then return end
		W.Note(sender, text, channel)
	end
	ns.On("CHAT_MSG_CHANNEL", function(text, sender, _, channelName, _, _, _, _, baseName)
		heard(text, sender, (baseName and baseName ~= "") and baseName or channelName)
	end)
	ns.On("CHAT_MSG_SAY", function(text, sender) heard(text, sender, "say") end)
	ns.On("CHAT_MSG_YELL", function(text, sender) heard(text, sender, "yell") end)
end)
