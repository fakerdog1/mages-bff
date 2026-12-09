-- The books: what the Earnings tab's analysis is counted from. Nothing here is estimated: income comes from the
-- payments and the per-day totals, costs from what was booked (runes used, materials you supplied), time from
-- the minutes the shop was open. One call, Books.Report(days), gives every figure for the last `days` days.
local ADDON, ns = ...
local B = {}
ns.Books = B

B.PERIODS = { 7, 30, 120 }
-- Costs booked before they carried their service: the kind tells which service paid for them.
B.COST_SERVICE = { rune = "portal", materials = "enchant" }
B.UNSORTED = "~" -- income of a day whose payments are no longer kept one by one

local DAY = 86400
local function dayOf(t) return date("%Y-%m-%d", t) end

-- How one payment divides over what was sold: { { service, item, copper }, ... }. The tip is shared equally
-- between the parts; a payment without an order is one part under "?".
function B.Split(e)
	local out = {}
	if type(e.parts) == "table" and #e.parts > 0 then
		local share = (e.tip or 0) / #e.parts
		for _, p in ipairs(e.parts) do out[#out + 1] = { p[1] == nil and "?" or p[1], p[2], (p[3] or 0) + share } end
	else
		out[1] = { "?", nil, e.copper or 0 }
	end
	return out
end

-- A payment entered (sign 1) or taken out (sign -1): the day remembers what each service brought in, so the
-- analysis still knows after the payment itself has left the list of the last 500.
function B.Booked(e, sign)
	if type(e) ~= "table" or not e.day then return end
	local d = ns.db.days[e.day]
	if not d then return end
	d.income, d.sales = d.income or {}, d.sales or {}
	for _, p in ipairs(B.Split(e)) do
		local id = tostring(p[1])
		d.income[id] = math.max(0, (d.income[id] or 0) + sign * p[3])
		d.sales[id] = math.max(0, (d.sales[id] or 0) + sign)
		if d.sales[id] == 0 then d.income[id], d.sales[id] = nil, nil end
	end
	d.pay = math.max(0, (d.pay or 0) + sign)
end

-- Costs of one day by service: { portal = copper, ["?"] = copper }.
function B.CostsOf(d)
	local out = {}
	if type(d) ~= "table" then return out end
	if type(d.by) == "table" then
		for id, copper in pairs(d.by) do out[id] = copper end
	else
		for what, copper in pairs(d.what or {}) do
			local id = B.COST_SERVICE[what] or "?"
			out[id] = (out[id] or 0) + copper
		end
	end
	return out
end

-- The shop was open for a while: counted per day, for "profit per hour open".
function B.Tick(seconds)
	if not (ns.db and ns.db.open and date) then return end
	local d = ns.Customers.Day()
	d.open = (d.open or 0) + seconds
end

function B.Title(id)
	for _, m in pairs(ns.modules) do
		for _, s in ipairs(m.services or {}) do
			if s.id == id then return s.title, m.id end
		end
	end
	return nil
end

local function totals(from, to)
	local income, cost = 0, 0
	for day, d in pairs(ns.db.days) do
		if day >= from and day <= to then income = income + (d.gold or 0) end
	end
	for day, d in pairs(ns.db.costs or {}) do
		if day >= from and day <= to then cost = cost + (d.total or 0) end
	end
	return income, cost
end

-- Every figure for the last `span` days, today included. `now` is for the tests.
function B.Report(span, now)
	span = math.max(1, math.floor(tonumber(span) or 30))
	now = now or (time and time()) or 0
	local db = ns.db
	local r = { span = span, days = {}, income = 0, cost = 0, tips = 0, payments = 0, customers = 0, open = 0, active = 0,
		services = {}, items = {}, weekdays = {}, hours = {}, orders = { served = 0, paid = 0, unpaid = 0, dismissed = 0 }, lost = 0 }
	for wd = 0, 6 do r.weekdays[wd] = { days = 0, income = 0, profit = 0 } end
	for h = 0, 23 do r.hours[h] = { income = 0, n = 0 } end

	-- the calendar days of the period, oldest first
	local index = {}
	for i = span - 1, 0, -1 do
		local t = now - i * DAY
		local day = dayOf(t)
		if not index[day] then
			local e = { day = day, wd = tonumber(date("%w", t)) or 0, income = 0, cost = 0, profit = 0, customers = 0 }
			r.days[#r.days + 1] = e
			index[day] = e
		end
	end
	r.from, r.to = r.days[1].day, r.days[#r.days].day

	-- the payments still kept, sorted into their days
	local kept, payers = {}, {}
	local items = {}
	for _, e in ipairs(db.ledger) do
		local de = index[e.day or ""]
		if de then
			local k = kept[e.day]
			if not k then k = { sum = 0, n = 0, by = {}, sales = {} } kept[e.day] = k end
			k.sum, k.n = k.sum + (e.copper or 0), k.n + 1
			for _, p in ipairs(B.Split(e)) do
				local id = tostring(p[1])
				k.by[id] = (k.by[id] or 0) + p[3]
				k.sales[id] = (k.sales[id] or 0) + 1
				if p[2] ~= nil then
					local key = id .. ": " .. tostring(p[2])
					local it = items[key]
					if not it then it = { id = key, service = id, item = p[2], income = 0, n = 0 } items[key] = it end
					it.income, it.n = it.income + p[3], it.n + 1
				end
			end
			if e.key then payers[e.key] = (payers[e.key] or 0) + (e.copper or 0) end
			if date and e.at and e.at > 0 then
				local h = r.hours[tonumber(date("%H", e.at)) or 0]
				h.income, h.n = h.income + (e.copper or 0), h.n + 1
			end
		end
	end

	local svc = {}
	local function service(id)
		local s = svc[id]
		if not s then s = { id = id, income = 0, cost = 0, n = 0 } svc[id] = s end
		return s
	end
	for _, de in ipairs(r.days) do
		local d, k = db.days[de.day], kept[de.day]
		if d then
			de.income, de.customers, de.open = d.gold or 0, d.customers or 0, d.open or 0
			r.tips = r.tips + (d.tips or 0)
			-- what each service brought in: the payments themselves when they are all still kept, the day's own
			-- record otherwise, and whatever neither accounts for as "not itemised"
			local by, sales, n = d.income, d.sales, d.pay
			if k and math.abs(k.sum - de.income) < 1 then by, sales, n = k.by, k.sales, k.n
			elseif not by and k then by, sales, n = k.by, k.sales, k.n end
			local seen = 0
			for id, copper in pairs(by or {}) do
				local s = service(id)
				s.income, s.n = s.income + copper, s.n + ((sales and sales[id]) or 0)
				seen = seen + copper
			end
			if de.income - seen >= 1 then service(B.UNSORTED).income = service(B.UNSORTED).income + (de.income - seen) end
			r.payments = r.payments + (n or (k and k.n) or 0)
		end
		local c = db.costs and db.costs[de.day]
		if c then
			de.cost = c.total or 0
			local seen = 0
			for id, copper in pairs(B.CostsOf(c)) do
				service(id).cost = service(id).cost + copper
				seen = seen + copper
			end
			if de.cost - seen >= 1 then service("?").cost = service("?").cost + (de.cost - seen) end
		end
		de.profit = de.income - de.cost
		r.income, r.cost, r.customers, r.open = r.income + de.income, r.cost + de.cost, r.customers + de.customers, r.open + (de.open or 0)
		if de.income > 0 or de.cost > 0 then
			r.active = r.active + 1
			local w = r.weekdays[de.wd]
			w.days, w.income, w.profit = w.days + 1, w.income + de.income, w.profit + de.profit
			if not r.best or de.profit > r.best.profit then r.best = de end
			if not r.worst or de.profit < r.worst.profit then r.worst = de end
		end
	end
	r.profit = r.income - r.cost
	r.margin = r.income > 0 and r.profit / r.income or nil
	-- running total, for the line of the graph
	local run = 0
	for _, de in ipairs(r.days) do
		run = run + de.profit
		de.run = run
	end

	for _, s in pairs(svc) do
		s.income, s.cost = math.floor(s.income + 0.5), math.floor(s.cost + 0.5)
		s.profit = s.income - s.cost
		s.margin = s.income > 0 and s.profit / s.income or nil
		s.each = s.n > 0 and math.floor(s.profit / s.n + 0.5) or nil
		r.services[#r.services + 1] = s
	end
	table.sort(r.services, function(a, b)
		if a.profit ~= b.profit then return a.profit > b.profit end
		return tostring(a.id) < tostring(b.id)
	end)
	for _, it in pairs(items) do
		it.income = math.floor(it.income + 0.5)
		it.each = math.floor(it.income / it.n + 0.5)
		r.items[#r.items + 1] = it
	end
	table.sort(r.items, function(a, b)
		if a.income ~= b.income then return a.income > b.income end
		return a.id < b.id
	end)

	r.perPayment = r.payments > 0 and math.floor(r.income / r.payments + 0.5) or nil
	r.profitPerPayment = r.payments > 0 and math.floor(r.profit / r.payments + 0.5) or nil
	r.perDay = r.active > 0 and math.floor(r.profit / r.active + 0.5) or nil
	r.perHour = r.open >= 600 and math.floor(r.profit / r.open * 3600 + 0.5) or nil

	-- who paid: how many came back, and who brought the most
	r.payers, r.returning = 0, 0
	for key, copper in pairs(payers) do
		r.payers = r.payers + 1
		local c = db.customers[key]
		if c and (c.visits or 0) > 1 then r.returning = r.returning + 1 end
		if not r.top or copper > r.top.copper then r.top = { key = key, name = c and c.name or key, copper = copper } end
	end

	-- orders by outcome, and what unpaid orders left on the table
	local fromAt = now - span * DAY
	for _, o in ipairs(ns.Customers.Orders()) do
		if (o.at or 0) > fromAt and r.orders[o.outcome or ""] then
			r.orders[o.outcome] = r.orders[o.outcome] + 1
			if o.outcome == "unpaid" then r.lost = r.lost + math.max(0, (o.due or 0) - (o.paid or 0)) end
		end
	end

	-- the same number of days just before, to compare with
	local pf, pt = dayOf(now - (2 * span - 1) * DAY), dayOf(now - span * DAY)
	local pi, pc = totals(pf, pt)
	r.prev = { income = pi, cost = pc, profit = pi - pc, from = pf, to = pt }
	return r
end

ns.Listen("READY", function()
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function() pcall(B.Tick, 60) end) end
end)
