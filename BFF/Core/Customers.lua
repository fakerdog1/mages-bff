-- The CRM part: a card per customer that survives between sessions, and the ledger of what was paid.
local ADDON, ns = ...
local C = {}
ns.Customers = C

local function today() return date and date("%Y-%m-%d") or "?" end
local function stamp() return time and time() or 0 end
-- Saved tables this file adds to BFFDB, made the first time they are needed.
local function saved(name)
	if type(ns.db[name]) ~= "table" then ns.db[name] = {} end
	return ns.db[name]
end
local function retag(key) if ns.Tags then ns.Tags.Recompute(key) end end
C.ORDERS_MAX, C.COST_DAYS = 300, 120

-- The card of a player (made when missing and `create` is set).
function C.Card(key, name, create)
	local all = ns.db.customers
	local c = all[key]
	if not c and create then
		c = { name = name or key, first = today(), visits = 0, paid = 0, tips = 0, services = {} }
		all[key] = c
	end
	return c
end

-- First contact: someone we invited, or who whispered us for something. They get a card straight away, so they
-- can be found, noted, tagged and talked to before any money has changed hands.
function C.Contact(key, name)
	local c = C.Card(key, name, true)
	c.seenAt = time and time() or 0
	c.last = c.last or today()
	return c
end

-- A finished visit: what they got. services = { portal = 1, water = 2 }. ticket (optional) = the ticket itself, so
-- the order is written to the history at once (without it, the watcher below finds it on the next change).
function C.Visit(key, name, services, ticket)
	local c = C.Card(key, name, true)
	c.name = name or c.name
	c.visits = (c.visits or 0) + 1
	c.last, c.lastAt = today(), time and time() or 0
	local what = {}
	for id, n in pairs(services or {}) do
		c.services[id] = (c.services[id] or 0) + n
		what[#what + 1] = id
	end
	table.sort(what)
	c.lastWhat = table.concat(what, ", ")
	local day = C.Day()
	day.customers = (day.customers or 0) + 1
	day.orders = (day.orders or 0) + 1
	day.services = day.services or {}
	for id, n in pairs(services or {}) do day.services[id] = (day.services[id] or 0) + n end
	retag(key)
	if type(ticket) == "table" then C.LogTicket(ticket) end
end

-- Money received in a trade. tip = the part above what was due.
-- parts (optional) = how the money divides over the lines of the ticket: { { service, item, copper }, ... }, the
-- tip not included. The trade bookkeeping hands it over through C.pending when the caller does not.
function C.Payment(key, name, copper, tip, what, parts)
	if not copper or copper <= 0 then return end
	local c = C.Card(key, name, true)
	c.paid = (c.paid or 0) + copper
	c.tips = (c.tips or 0) + (tip or 0)
	local owed = c.owes
	c.owes = nil
	local pend = C.pending
	if not parts and pend and pend.key == key then parts, C.pending = pend.parts, nil end
	local log = ns.db.ledger
	table.insert(log, 1, { at = stamp(), day = today(), key = key, name = c.name, copper = copper, tip = tip or 0, what = what,
		parts = (type(parts) == "table" and #parts > 0) and parts or nil })
	while #log > 500 do table.remove(log) end
	local day = C.Day()
	day.gold = (day.gold or 0) + copper
	day.tips = (day.tips or 0) + (tip or 0)
	if ns.Books then ns.Books.Booked(log[1], 1) end
	retag(key)
	if owed and owed > 0 then ns.Signal("CUSTOMER_SETTLED", key, c.name, copper, C.Blocked(key)) end
	ns.session.gold = ns.session.gold + copper
	ns.Signal("LEDGER_CHANGED")
end

-- Take a payment out of the books (a refund, or a trade that was not a sale).
function C.RemovePayment(index)
	local e = ns.db.ledger[index]
	if not e then return end
	table.remove(ns.db.ledger, index)
	local c = ns.db.customers[e.key]
	if c then
		c.paid = math.max(0, (c.paid or 0) - (e.copper or 0))
		c.tips = math.max(0, (c.tips or 0) - (e.tip or 0))
	end
	local day = ns.db.days[e.day or ""]
	if day then
		day.gold = math.max(0, (day.gold or 0) - (e.copper or 0))
		day.tips = math.max(0, (day.tips or 0) - (e.tip or 0))
		if ns.Books and day.income then ns.Books.Booked(e, -1) end
	end
	retag(e.key)
	if e.day == today() then ns.session.gold = math.max(0, ns.session.gold - (e.copper or 0)) end
	ns.Signal("LEDGER_CHANGED")
end

-- They left while still owing a fixed price.
-- Only a fixed price can be owed (tips are never chased), so this is also where blocking is offered.
function C.Owes(key, name, copper)
	copper = tonumber(copper) or 0
	if copper <= 0 then return end
	local c = C.Card(key, name, true)
	c.owes, c.owed = copper, true -- owed: they once left owing (the "slow payer" tag)
	retag(key)
	if not C.Blocked(key) then ns.Signal("CUSTOMER_OWES", key, c.name, copper) end
end
-- "They paid another way": the debt is forgotten, nothing is added to the earnings.
function C.Settle(key, forget)
	local c = ns.db.customers[key]
	if not c then return end
	c.owes = nil
	if forget then c.owed = nil end
	retag(key)
	ns.Signal("DESK_CHANGED")
end

function C.Day(day)
	day = day or today()
	ns.db.days[day] = ns.db.days[day] or {}
	return ns.db.days[day]
end

-- Tags you set by hand on a card: regular (served first), free (pays nothing), payFirst.
-- Tags set by rule (Core/Tags.lua: regular after a few visits, guildmate, friend...) count the same; "free" is also
-- true for someone whose tag makes everything free.
function C.HandTag(key, tag) local c = ns.db.customers[key] return c and c.tags and c.tags[tag] or false end
function C.Tag(key, tag)
	local c = ns.db.customers[key]
	if not c then return false end
	if (c.tags and c.tags[tag]) or (c.auto and c.auto[tag]) then return true end
	if tag == "free" and ns.Tags then
		local deal = ns.Tags.Deal(key)
		return deal ~= nil and deal.kind == "free"
	end
	return false
end
function C.SetTag(key, name, tag, on)
	local c = C.Card(key, name, true)
	c.tags = c.tags or {}
	c.tags[tag] = on and true or nil
	ns.Signal("DESK_CHANGED")
end
function C.Tags(key)
	local c, out = ns.db.customers[key], {}
	for tag in pairs(c and c.tags or {}) do out[tag] = true end
	for tag in pairs(c and c.auto or {}) do out[tag] = true end
	return out
end
function C.Blocked(key) return ns.db.ignore[key] and true or false end
function C.Block(key, name, on)
	if on then C.Card(key, name, true) end
	ns.db.ignore[key] = on and true or nil
	ns.Signal("DESK_CHANGED")
end
-- Payments by one player, newest first.
function C.History(key, max)
	local out = {}
	for _, e in ipairs(ns.db.ledger) do
		if e.key == key then
			out[#out + 1] = e
			if #out >= (max or 8) then break end
		end
	end
	return out
end

-- Cards, most recent first. Blocked players without a card are listed too, so a block can always be undone.
function C.List()
	local list = {}
	for key, c in pairs(ns.db.customers) do list[#list + 1] = { key = key, card = c } end
	for key in pairs(ns.db.ignore) do
		if not ns.db.customers[key] then list[#list + 1] = { key = key, card = { name = key:gsub("^%l", string.upper), visits = 0, paid = 0, tips = 0 } } end
	end
	table.sort(list, function(a, b)
		local la, lb = math.max(a.card.lastAt or 0, a.card.seenAt or 0), math.max(b.card.lastAt or 0, b.card.seenAt or 0)
		if la ~= lb then return la > lb end
		return a.key < b.key
	end)
	return list
end

ns.session = { gold = 0, start = 0 }
ns.Listen("READY", function() ns.session.start = GetTime and GetTime() or 0 end)

-- ---------------------------------------------------------------------------------------------
-- Orders: every finished ticket, newest first: { at, key, name, what, lines, due, paid, tip, outcome }.
--   outcome  "served" (nothing was due), "paid", "unpaid" (left owing), "dismissed" (sent away or never served)
local function lineLabel(l, lang)
	local m = ns.modules[l.module or ""]
	if m and m.short then
		local ok, _, label = pcall(m.short, l, lang)
		if ok and type(label) == "string" and label ~= "" then return label end
	end
	if m and m.describe then
		local ok, text = pcall(m.describe, l, lang)
		if ok and type(text) == "string" and text ~= "" then return text end
	end
	return tostring(l.item or l.service)
end
C.LineLabel = lineLabel

function C.Orders() return saved("orders") end
function C.LogTicket(t, dismissed)
	if type(t) ~= "table" or not t.key or type(t.lines) ~= "table" then return nil end
	local served, parts, lang = false, {}, ns.Lang()
	for _, l in ipairs(t.lines) do
		served = served or (l.done and true or false)
		if #parts < 8 then
			parts[#parts + 1] = lineLabel(l, lang) .. ((l.qty or 1) > 1 and (" x" .. l.qty) or "") .. (l.done and "" or " (-)")
		end
	end
	local due, paid = 0, tonumber(t.paid) or 0
	if ns.Desk and ns.Desk.Required then
		local ok, n = pcall(ns.Desk.Required, t)
		if ok and type(n) == "number" then due = n end
	end
	local outcome = "dismissed"
	if served and not dismissed then outcome = due <= 0 and "served" or (paid >= due and "paid" or "unpaid") end
	local e, list = t.orderLog, saved("orders")
	if not e then
		e = { at = stamp(), key = t.key, name = t.short or t.name or t.key }
		t.orderLog = e
		table.insert(list, 1, e)
		while #list > C.ORDERS_MAX do table.remove(list) end
		if outcome ~= "dismissed" then
			-- what they had, for "the usual": the last three visits are remembered on the card
			local c = C.Card(t.key, t.short, true)
			c.recent = c.recent or {}
			for _, l in ipairs(t.lines) do
				if l.done then
					table.insert(c.recent, 1, { s = l.service, i = l.item, m = l.module })
					break
				end
			end
			while #c.recent > 3 do table.remove(c.recent) end
		end
	end
	local what = table.concat(parts, ", ")
	if ns.Desk and ns.Desk.Describe then
		local ok, text = pcall(ns.Desk.Describe, t.lines, lang)
		if ok and type(text) == "string" and text ~= "" then what = text end
	end
	e.what, e.lines, e.due, e.paid, e.tip, e.outcome = what, table.concat(parts, ", "), due, paid, math.max(0, paid - due), outcome
	return e
end

-- The watcher: the Desk does not tell us when a ticket ends, so every change is looked at. A ticket that reaches
-- "done" is written (and kept up to date: a tip can come after the portal); one that was taken on and then
-- disappears from the queue was dismissed.
local watched = setmetatable({}, { __mode = "k" })
local function watch()
	local q = ns.queue
	if not q or not ns.db then return end
	local here = {}
	for _, t in ipairs(q.tickets) do
		here[t] = true
		if t.stage ~= "lead" then
			watched[t] = true
			if t.stage == "done" then C.LogTicket(t) end
		end
	end
	for t in pairs(watched) do
		if not here[t] then
			watched[t] = nil
			if not t.orderLog then C.LogTicket(t, true) end
		end
	end
end
ns.Listen("DESK_CHANGED", watch)

-- What they always ask for: the same thing on each of the last three visits. Returns a line-like table
-- { service, item, module } and its short name ("Stormwind"), or nil.
function C.Usual(key, lang)
	local c = ns.db.customers[key]
	local r = c and c.recent
	if not r or #r < 3 or r[1].i == nil then return nil end
	for i = 2, 3 do
		if r[i].s ~= r[1].s or r[i].i ~= r[1].i then return nil end
	end
	local line = { service = r[1].s, item = r[1].i, module = r[1].m, qty = 1 }
	return line, lineLabel(line, lang or ns.Lang())
end
-- The same, but only when this ticket asks for that service again (same item, or none named yet).
function C.UsualFor(t, lang)
	local usual, label = C.Usual(t and t.key, lang or (t and t.lang))
	if not usual then return nil end
	for _, l in ipairs(t.lines or {}) do
		if not l.done and l.service == usual.service and (l.item == nil or l.item == usual.item) then return label, usual end
	end
	return nil
end
-- The invite for a returning customer (opt-in: db.msgOn.inviteUsual). {usual} = the short name of their usual order.
local MD = ns.MSG_DEFAULTS
if MD and MD.en and MD.fr then
	MD.en.inviteUsual = MD.en.inviteUsual or "hey {name}, {usual} again? inviting you - {price}"
	MD.fr.inviteUsual = MD.fr.inviteUsual or "salut {name}, encore {usual} ? je t'invite - {price}"
	MD.en.inviteUsualParty = MD.en.inviteUsualParty or "{name}, {usual} again?"
	MD.fr.inviteUsualParty = MD.fr.inviteUsualParty or "{name}, encore {usual} ?"
end

-- ---------------------------------------------------------------------------------------------
-- Costs: runes used, materials we supplied. db.costs[day] = { total = copper, what = { rune = copper },
-- by = { portal = copper } }: by kind, and by the service that caused them (for the profit of each service).
function C.Cost(copper, what, service)
	copper = math.floor(tonumber(copper) or 0)
	if copper <= 0 then return end
	local all, day = saved("costs"), today()
	if not all[day] then
		all[day] = { total = 0, what = {} }
		C.TrimCosts()
	end
	local d = all[day]
	what = tostring(what or "other"):sub(1, 40)
	if d.what[what] == nil then
		local n = 0
		for _ in pairs(d.what) do n = n + 1 end
		if n >= 12 then what = "other" end
	end
	if type(d.by) ~= "table" then d.by = ns.Books and ns.Books.CostsOf(d) or {} end -- earlier costs of today, sorted by kind
	service = tostring(service or (ns.Books and ns.Books.COST_SERVICE[what]) or "?")
	d.by[service] = (d.by[service] or 0) + copper
	d.total = d.total + copper
	d.what[what] = (d.what[what] or 0) + copper
	ns.session.costs = (ns.session.costs or 0) + copper
	ns.Signal("LEDGER_CHANGED")
end
function C.TrimCosts()
	if not (date and time) then return end
	local oldest = date("%Y-%m-%d", time() - C.COST_DAYS * 86400)
	for day in pairs(saved("costs")) do
		if day < oldest then ns.db.costs[day] = nil end
	end
end
-- Costs between two days (inclusive, "YYYY-MM-DD"); both nil = everything kept.
function C.Costs(from, to)
	local total = 0
	for day, d in pairs(saved("costs")) do
		if (not from or day >= from) and (not to or day <= to) then total = total + (d.total or 0) end
	end
	return total
end
-- Net income of a day: what came in minus what it cost.
function C.Net(day)
	day = day or today()
	local d = ns.db.days[day]
	return (d and d.gold or 0) - C.Costs(day, day)
end

-- ---------------------------------------------------------------------------------------------
-- How one payment divides over the services: "Stormwind 20s, water 10s". Shown in the Earnings tab.
function C.PartsText(e)
	if type(e) ~= "table" or type(e.parts) ~= "table" or #e.parts < 2 then return nil end
	local out, mods = {}, {}
	for id, m in pairs(ns.modules) do
		for _, s in ipairs(m.services or {}) do mods[s.id] = id end
	end
	for _, p in ipairs(e.parts) do
		local label = lineLabel({ service = p[1], item = p[2], module = mods[p[1]], qty = 1 }, ns.Lang())
		out[#out + 1] = label .. ((p[3] or 0) > 0 and (" " .. ns.Coins(p[3])) or "")
	end
	return table.concat(out, ", ")
end
-- Money per service / per item / per hour of the day over the payments kept. The tip of a payment is shared
-- equally between its parts. kind = "service" | "item" | "hour". Returns { { id = , copper = , n = } } biggest first.
function C.Breakdown(kind)
	local sum, count = {}, {}
	local function add(id, copper)
		id = id == nil and "?" or id
		sum[id] = (sum[id] or 0) + copper
		count[id] = (count[id] or 0) + 1
	end
	for _, e in ipairs(ns.db.ledger) do
		if kind == "hour" then
			add((date and e.at and e.at > 0) and (tonumber(date("%H", e.at)) or 0) or 0, e.copper or 0)
		elseif type(e.parts) == "table" and #e.parts > 0 then
			local share = (e.tip or 0) / #e.parts
			for _, p in ipairs(e.parts) do
				local id = p[1]
				if kind == "item" then id = p[2] ~= nil and (tostring(p[1]) .. ": " .. tostring(p[2])) or p[1] end
				add(id, (p[3] or 0) + share)
			end
		else
			add("?", e.copper or 0)
		end
	end
	local out = {}
	for id, copper in pairs(sum) do out[#out + 1] = { id = id, copper = math.floor(copper + 0.5), n = count[id] } end
	table.sort(out, function(a, b)
		if kind == "hour" then return a.id < b.id end
		if a.copper ~= b.copper then return a.copper > b.copper end
		return tostring(a.id) < tostring(b.id)
	end)
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Export and import as text. One line per customer, fields separated by ";", lists by ",". Nothing is ever run:
-- every field is read as text or as a number.
local HEAD = "BFF-CUSTOMERS 1"
local function esc(v) return (tostring(v == nil and "" or v):gsub("[%%;,=\r\n|]", function(ch) return ("%%%02X"):format(ch:byte()) end)) end
local function unesc(v) return (tostring(v or ""):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function split(text, sep)
	local out = {}
	for piece in (text .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = piece end
	return out
end
function C.Export()
	local keys, lines = {}, { HEAD }
	for key in pairs(ns.db.customers) do keys[#keys + 1] = key end
	for key in pairs(ns.db.ignore) do
		if not ns.db.customers[key] then keys[#keys + 1] = key end
	end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local c = ns.db.customers[key] or { name = key }
		local tags, services = {}, {}
		for tag in pairs(c.tags or {}) do tags[#tags + 1] = esc(tag) end
		for id, n in pairs(c.services or {}) do services[#services + 1] = esc(id) .. "=" .. (tonumber(n) or 0) end
		table.sort(tags)
		table.sort(services)
		lines[#lines + 1] = table.concat({ esc(key), esc(c.name), c.visits or 0, c.paid or 0, c.tips or 0, esc(c.first), esc(c.last),
			c.lastAt or c.seenAt or 0, c.owes or 0, (C.Blocked(key) and "b" or "") .. (c.owed and "o" or ""),
			table.concat(tags, ","), table.concat(services, ","), esc(c.note) }, ";")
	end
	return table.concat(lines, "\n")
end
-- Merges: a new name gets a card, a known one keeps the larger totals (importing the same text twice changes
-- nothing), tags and blocks are added, your own note is kept. Returns added, merged, skipped.
function C.Import(text)
	local added, merged, skipped, seen = 0, 0, 0, 0
	local max = ns.Data and ns.Data.LIMITS and ns.Data.LIMITS.cards or 1500
	local have = 0
	for _ in pairs(ns.db.customers) do have = have + 1 end
	local function num(v) return math.max(0, math.floor(tonumber(v) or 0)) end
	for line in tostring(text or ""):gmatch("[^\r\n]+") do
		line = line:gsub("^%s+", ""):gsub("%s+$", "")
		if line ~= "" and line ~= HEAD then
			seen = seen + 1
			if seen > 3000 then break end
			local f = split(line, ";")
			local key = unesc(f[1]):lower():sub(1, 60)
			if #f < 10 or key == "" or key:find("[%c|]") then
				skipped = skipped + 1
			else
				local c = ns.db.customers[key]
				if not c and have >= max then
					skipped = skipped + 1
				else
					if c then merged = merged + 1 else
						added, have = added + 1, have + 1
						c = C.Card(key, unesc(f[2]):gsub("[%c|]", ""):sub(1, 40), true)
						if c.name == "" then c.name = key end
						c.first = unesc(f[6]):sub(1, 10)
					end
					c.visits, c.paid, c.tips = math.max(c.visits or 0, num(f[3])), math.max(c.paid or 0, num(f[4])), math.max(c.tips or 0, num(f[5]))
					local last = unesc(f[7]):sub(1, 10)
					if last ~= "" and (not c.last or last > c.last) then c.last = last end
					if num(f[8]) > math.max(c.lastAt or 0, c.seenAt or 0) then c.seenAt = num(f[8]) end
					if num(f[9]) > 0 and not c.owes then c.owes = num(f[9]) end
					local flags = f[10] or ""
					if flags:find("b", 1, true) then ns.db.ignore[key] = true end
					if flags:find("o", 1, true) then c.owed = true end
					for _, tag in ipairs(split(f[11] or "", ",")) do
						tag = unesc(tag):sub(1, 24)
						if tag:match("^%a[%w]*$") then
							c.tags = c.tags or {}
							c.tags[tag] = true
						end
					end
					c.services = c.services or {}
					for _, pair in ipairs(split(f[12] or "", ",")) do
						local id, n = pair:match("^(.-)=(%d+)$")
						id = id and unesc(id):sub(1, 40)
						if id and id ~= "" then c.services[id] = math.max(c.services[id] or 0, num(n)) end
					end
					local note = unesc(f[13]):gsub("[%c|]", " "):sub(1, 120)
					if note ~= "" and not c.note then c.note = note end
					retag(key)
				end
			end
		end
	end
	ns.Signal("DESK_CHANGED")
	return added, merged, skipped
end

-- The session goal, in copper (nil = none).
function C.Goal() return tonumber(ns.db.goal) end
function C.SetGoal(copper)
	copper = tonumber(copper)
	ns.db.goal = (copper and copper > 0) and math.floor(copper) or nil
	ns.Signal("LEDGER_CHANGED")
end

ns.Listen("READY", function()
	saved("orders") saved("costs") saved("phrases") saved("priceFor")
	while #ns.db.orders > C.ORDERS_MAX do table.remove(ns.db.orders) end
	C.TrimCosts()
	ns.Listen("CUSTOMER_ACCEPTED", function(t) ns.Pricing.freeze(t) end)
	-- The deletions of the Settings tab (Core/Data.lua) also clear what this file added to the saved data.
	local Da = ns.Data
	local function after(name, fn)
		local old = Da and Da[name]
		if type(old) ~= "function" then return end
		Da[name] = function(...)
			pcall(fn, ...)
			return old(...)
		end
	end
	after("DeleteLedger", function()
		ns.db.orders, ns.db.costs = {}, {}
		ns.session.costs = 0
	end)
	after("DeleteCustomers", function() ns.db.orders = {} end)
	after("DeleteCustomer", function(key)
		local list = saved("orders")
		for i = #list, 1, -1 do
			if list[i].key == key then table.remove(list, i) end
		end
	end)
end)
