-- Keeping the saved data small, and letting the player delete it. Everything the addon stores between sessions
-- is in BFFDB: customer cards, the payment ledger, per-day totals, settings. This file trims what grows without
-- limit and offers the deletions the Settings tab shows.
local ADDON, ns = ...
local Da = {}
ns.Data = Da

local DAY = 86400
local LIMITS = { cards = 1500, strangerDays = 14, days = 120, ledger = 500, chats = 40 }
Da.LIMITS = LIMITS

local function plain(c) -- a card nobody would miss: never bought, never paid, no note, no tag, not owing
	return (c.visits or 0) == 0 and (c.paid or 0) == 0 and not c.note and not c.owes and not (c.tags and next(c.tags))
end
local function stamp(c) return math.max(c.lastAt or 0, c.seenAt or 0) end

function Da.Counts()
	local db, cards, strangers, days = ns.db, 0, 0, 0
	for _, c in pairs(db.customers) do
		cards = cards + 1
		if plain(c) then strangers = strangers + 1 end
	end
	for _ in pairs(db.days) do days = days + 1 end
	return { cards = cards, strangers = strangers, payments = #db.ledger, days = days }
end

-- Run at login: drop contacts who never bought after two weeks, per-day totals older than four months, and, if
-- there are still too many cards, the oldest ones that never paid.
function Da.Trim()
	local db, now, removed = ns.db, time and time() or 0, 0
	for key, c in pairs(db.customers) do
		if plain(c) and not db.ignore[key] and now - stamp(c) > LIMITS.strangerDays * DAY then
			db.customers[key] = nil
			removed = removed + 1
		end
	end
	local list = {}
	for key, c in pairs(db.customers) do list[#list + 1] = { key = key, c = c } end
	if #list > LIMITS.cards then
		table.sort(list, function(a, b)
			local pa, pb = (a.c.paid or 0) > 0, (b.c.paid or 0) > 0
			if pa ~= pb then return pb end -- never paid goes first
			return stamp(a.c) < stamp(b.c)
		end)
		for i = 1, #list - LIMITS.cards do
			db.customers[list[i].key] = nil
			removed = removed + 1
		end
	end
	if date and time then
		local oldest = date("%Y-%m-%d", now - LIMITS.days * DAY)
		for day in pairs(db.days) do
			if day < oldest then db.days[day] = nil end
		end
	end
	while #db.ledger > LIMITS.ledger do table.remove(db.ledger) end
	return removed
end

local function done()
	ns.Signal("LEDGER_CHANGED")
	ns.Signal("DESK_CHANGED")
end
function Da.DeleteStrangers()
	local n = 0
	for key, c in pairs(ns.db.customers) do
		if plain(c) then ns.db.customers[key] = nil n = n + 1 end
	end
	done()
	return n
end
function Da.DeleteCustomer(key)
	ns.db.customers[key] = nil
	ns.db.ignore[key] = nil
	for i = #ns.db.ledger, 1, -1 do
		if ns.db.ledger[i].key == key then table.remove(ns.db.ledger, i) end
	end
	if ns.Chats then ns.Chats.Forget(key) end
	done()
end
function Da.DeleteCustomers()
	ns.db.customers, ns.db.ignore = {}, {}
	if ns.Chats then ns.Chats.Forget() end
	done()
end
function Da.DeleteLedger()
	ns.db.ledger, ns.db.days = {}, {}
	ns.session.gold = 0
	for _, c in pairs(ns.db.customers) do c.paid, c.tips = 0, 0 end
	done()
end
-- Everything back to a fresh install: settings, prices, messages, customers, ledger. Applied by reloading.
function Da.DeleteEverything()
	_G[ns.accountKey] = nil
	if ReloadUI then ReloadUI() end
end

ns.Listen("READY", function() Da.Trim() end)
