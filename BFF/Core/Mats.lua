-- The materials of an order, for every module that makes things for a customer (Enchanting, and every other
-- profession): what each open line takes, what the customer already handed over, what lies in the trade window
-- now, what is still missing, and the one line that tells them, as item links ("2x[Dust] 1x[Essence]") with the
-- same list going to their Shopper's BFF (ShopList.lua). No frames are made here.
--
-- A module describes one open line of a ticket with matsFor(line) -> nil, or {
--   reagents = { { id = , count = , name = } },  everything what is left of the line still takes (counts multiplied)
--   theirs = true when the customer brings the materials (false: ours, from our bags),
--   spell = the recipe's spell id (Shopper's BFF names its list after it), or nil,
--   say = function(lang) -> what the line is in a chat line ("weapon Crusader", "2 x Mooncloth Bag"),
--   cost = copper our materials cost for it (nil when a price is missing), icon = texture for the send icon }
-- t.matsGot = { [itemID] = n }: what this customer handed over in finished trades that nothing made for them has
-- used up yet. It lives on the ticket, so it goes when the ticket goes. A module calls Mats.Use when it makes or
-- casts something for them out of it.
local ADDON, ns = ...
local L = ns.L
local M = {}
ns.Mats = M

ns.AddStrings("frFR", {
	["Send the materials"] = "Envoyer les compos",
	["One click: the materials for what they ordered go to this customer, as item links. Only what is still missing when part of it arrived."] = "Un clic : les compos de ce qu'il a commandé partent vers ce client, en liens d'objets. Seulement ce qui manque encore si une partie est arrivée.",
	["Nothing to send yet: nothing they ordered takes materials."] = "Rien à envoyer pour l'instant : rien de ce qu'il a commandé ne demande de compos.",
	["Right-click: the materials of one order only."] = "Clic droit : les compos d'une seule commande.",
	["Right-click to send all the recipes in one section."] = "Faites un clic droit pour envoyer toutes les recettes d'une rubrique.",
	["All of it (%d)"] = "Tout (%d)",
	["Not sent: nothing is missing for %s."] = "Rien envoyé : il ne manque rien pour %s.",
	["Asked %s for: %s"] = "Demandé à %s : %s",
	["Ask for mats"] = "Demander les compos",
	["%s handed over the materials for more: %s on their order now. A tip? Remove it in their window."] = "%s a donné les compos pour davantage : %s sur sa commande maintenant. Un pourboire ? Retirez-le dans sa fenêtre.",
	["%s handed over the materials for %s: it is on their order."] = "%s a donné les compos pour %s : c'est sur sa commande.",
	["%s handed over the materials for %s, probably: it is on their order with a ?. Accept or dismiss it in their window."] = "%s a donné les compos pour %s, sans doute : c'est sur sa commande avec un ?. Acceptez ou refusez dans sa fenêtre.",
	["%s handed over %s: no recipe of yours takes exactly that. Asked them what it is for."] = "%s a donné %s : aucune de vos recettes ne demande exactement ça. On lui a demandé pour quoi c'est.",
	["%s handed over %s: no recipe of yours takes exactly that. Nothing was asked: that one is yours."] = "%s a donné %s : aucune de vos recettes ne demande exactement ça. Rien n'a été demandé : à vous de voir.",
	["Sends one line naming only the materials still missing: in party chat when they are in your group, else in a whisper."] = "Envoie une ligne qui ne nomme que les compos encore manquants : dans le chat de groupe s'il est dans votre groupe, sinon en chuchotement.",
})

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if not r[1] then return nil end
	return unpack(r, 2)
end

-- ---------------------------------------------------------------------------------------------
-- Items
function M.ItemLink(id)
	if not id then return nil end
	local _, link = call((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
	return (type(link) == "string" and link:find("|H", 1, true)) and link or nil
end
function M.ItemName(id)
	if not id then return nil end
	local n = call(C_Item and C_Item.GetItemNameByID, id) or call(GetItemInfo, id)
	return type(n) == "string" and n or nil
end
function M.Count(id)
	if not id then return nil end
	return tonumber((call((C_Item and C_Item.GetItemCount) or GetItemCount, id)))
end
-- "2 Large Brilliant Shard, 1 Righteous Orb"; with links = true (what a customer is told) it reads the way
-- players write it: "2x[Large Brilliant Shard] 1x[Righteous Orb]", a material without a link yet as "2x Name".
function M.Text(list, links)
	local parts = {}
	for _, m in ipairs(list or {}) do
		local link = links and M.ItemLink(m.id)
		local name = tostring(m.name or (m.id and M.ItemName(m.id)) or "?")
		if links then parts[#parts + 1] = m.count .. "x" .. (link or (" " .. name))
		else parts[#parts + 1] = m.count .. " " .. name end
	end
	return table.concat(parts, links and " " or ", ")
end

-- What a module says about one line, or nil (done, no module, nothing it takes).
function M.Info(l)
	if type(l) ~= "table" or l.done then return nil end
	local m = ns.modules and ns.modules[l.module or ""]
	if not (m and m.matsFor) then return nil end
	local ok, info = pcall(m.matsFor, l)
	if ok and type(info) == "table" and type(info.reagents) == "table" and #info.reagents > 0 then return info end
	return nil
end
local function say(info, lang)
	local ok, text = pcall(info.say or function() return nil end, lang)
	return ok and type(text) == "string" and text or "?"
end

-- ---------------------------------------------------------------------------------------------
-- The trade window: what the other side has put in it now. Read on every change; the last look before the trade
-- went through (someone pressed Trade) is kept, because the window is empty by the time the trade completes.
local window = { items = {} }
local function readWindow()
	local items = {}
	for i = 1, (MAX_TRADABLE_ITEMS or 6) do
		local link = call(GetTradeTargetItemLink, i)
		local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
		if id then
			local _, _, n = call(GetTradeTargetItemInfo, i)
			items[id] = (items[id] or 0) + (tonumber(n) or 1)
		end
	end
	return items
end
function M.OnTradeOpened() window.items, window.kept, window.loose = {}, nil, nil end
function M.OnTradeItems(accepting)
	local items = readWindow()
	window.items = items
	if accepting and next(items) then window.kept = items end
end
local function tradeTicket()
	local tr = ns.Trade and ns.Trade.Current and ns.Trade.Current()
	return tr and tr.ticket or nil
end
-- What lies in the window for this ticket now ({} when the open trade is someone else's).
function M.Window(t)
	if t and tradeTicket() == t then return window.items end
	return {}
end
-- The trade went through: what they handed over is kept on the ticket, only what their open lines on their own
-- materials use (anything else is payment in kind). Reads the window once: a second call does nothing.
function M.Received(t)
	local items, loose = window.kept or window.items, window.loose or {}
	window.items, window.kept, window.loose = {}, nil, nil
	if not (t and next(items)) then return end
	for _, l in ipairs(t.lines or {}) do l.fresh = nil end
	local used = {}
	for _, l in ipairs(t.lines or {}) do
		local info = M.Info(l)
		if info and info.theirs then
			for _, r in ipairs(info.reagents) do if r.id then used[r.id] = true end end
		end
	end
	for id, n in pairs(items) do
		n = n - (loose[id] or 0) -- that part is kept apart until we know what it is for (M.Discover)
		if used[id] and n > 0 then
			t.matsGot = t.matsGot or {}
			t.matsGot[id] = (t.matsGot[id] or 0) + n
		end
	end
end
-- Something was made for them out of what they handed over: reagents = { { id, count } } for one make, `times`.
function M.Use(t, reagents, times)
	if not (t and t.matsGot) then return end
	for _, r in ipairs(reagents or {}) do
		local have = r.id and t.matsGot[r.id]
		if have then
			local left = have - (r.count or 1) * (times or 1)
			t.matsGot[r.id] = left > 0 and left or nil
		end
	end
	if not next(t.matsGot) then t.matsGot = nil end
end
function M.Held(t) return t and t.matsGot or nil end

-- More than the order takes. They asked for one enchant and handed over the materials for two (a pair of weapons),
-- or for five potions with the materials for ten: a whole set more for an open line on their materials is that
-- thing once more. Every module that makes things takes part through three answers:
--   m.moreOf(t, line, n, lang) puts it on the order n more times (Enchanting: the same enchant again; a profession:
--     n more makes) and returns what the order now has of it, for the chat line ("2 x weapon Fiery");
--   m.moreUnit(line) -> the materials of one more ({ { id, count } }); without it, the line's own (a line is one);
--   m.moreMax: how many more at most (default MORE_MAX).
-- When the thing takes a single material, only an exact multiple counts: a stack of dust handed over for an enchant
-- of dust is more likely a tip than an order.
-- items = what they hand over now ({ [itemID] = n }, nil: the trade window). Returns { { line = , n = } }.
M.MORE_MAX = 3
function M.Extra(t, items)
	local added = {}
	if not (t and t.lines) then return added end
	items = items or window.kept or window.items or {}
	local pool = {}
	for id, n in pairs(t.matsGot or {}) do pool[id] = n end
	for id, n in pairs(items) do pool[id] = (pool[id] or 0) + n end
	if not next(pool) then return added end
	-- first, what every open line on their materials takes
	local open, same = {}, {}
	for _, l in ipairs(t.lines) do
		local info = M.Info(l)
		if info and info.theirs then
			for _, r in ipairs(info.reagents) do
				if r.id then pool[r.id] = (pool[r.id] or 0) - (tonumber(r.count) or 1) end
			end
			open[#open + 1] = { line = l, info = info }
			local k = tostring(l.module) .. ":" .. tostring(l.item)
			same[k] = (same[k] or 0) + 1
		end
	end
	local seen = {}
	for _, e in ipairs(open) do
		local l = e.line
		local m = ns.modules and ns.modules[l.module or ""]
		local k = tostring(l.module) .. ":" .. tostring(l.item)
		if m and m.moreOf and l.item and not seen[k] then
			seen[k] = true
			local unit = e.info.reagents
			if m.moreUnit then
				local ok, u = pcall(m.moreUnit, l)
				unit = ok and type(u) == "table" and #u > 0 and u or nil
			end
			local n, kinds = tonumber(m.moreMax) or M.MORE_MAX, 0
			for _, r in ipairs(unit or {}) do
				if not r.id then n = 0 break end
				kinds = kinds + 1
				n = math.min(n, math.floor(math.max(0, pool[r.id] or 0) / (tonumber(r.count) or 1)))
			end
			if kinds == 1 then
				local r = unit[1]
				if pool[r.id] ~= n * (tonumber(r.count) or 1) then n = 0 end
			end
			local lang = ns.Lang and ns.Lang() or "en"
			local ok, now = false, nil
			if kinds > 0 and n > 0 then ok, now = pcall(m.moreOf, t, l, n, lang) end
			if ok then
				for _, r in ipairs(unit) do pool[r.id] = pool[r.id] - n * (tonumber(r.count) or 1) end
				added[#added + 1] = { line = l, n = n }
				if type(now) ~= "string" then now = (same[k] + n) .. " x " .. say(e.info, lang) end
				ns.Print(L["%s handed over the materials for more: %s on their order now. A tip? Remove it in their window."]
					:format(t.short or t.name or "?", now))
			end
		end
	end
	if #added > 0 then ns.Signal("DESK_CHANGED") end
	return added
end

-- ---------------------------------------------------------------------------------------------
-- What are these materials for? A customer hands over materials that nothing on their order takes (a second trade,
-- after the first enchant; or before they said what they want). The recipes we know are searched:
--   one that takes exactly that: it goes on their order, with the materials counted as received;
--   the same for a whole number of makes, or for two or three recipes together, when only one answer is possible;
--     those, and a recipe of a single material (a stack of dust may be a tip), are marked with a "?" to accept or
--     dismiss in their window;
--   several recipes it could be: they are asked which; none: they are asked what they need it for.
-- A module takes part with makes() -> { { key = , reagents = { { id, count } }, off = not sold, most = how many makes
-- at most, lines = function(n) -> the order lines for n makes } }, and says with workedInTrade() that it did
-- something for them in this trade (what they hand over besides is then more likely a tip: nobody is asked).
-- t.matsLoose = { [itemID] = n }: materials in our bags that we do not know the purpose of yet.
local function everyRecipe()
	local out, material = {}, {}
	for _, m in ipairs(ns.ActiveModules()) do
		if m.makes then
			local ok, list = pcall(m.makes)
			for _, r in ipairs(ok and type(list) == "table" and list or {}) do
				local whole = #(r.reagents or {}) > 0
				for _, g in ipairs(r.reagents or {}) do
					if g.id then material[g.id] = true else whole = false end
				end
				if whole and not r.off then
					r.module = m
					out[#out + 1] = r
				end
			end
		end
	end
	return out, material
end
local TRADE_GOODS = 7 -- Enum.ItemClass.Tradegoods
local function isMaterial(id, material)
	if material[id] then return true end
	local class = select(6, call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id))
	return class == TRADE_GOODS
end
-- pool = { [id] = n }. Returns the ways to use up exactly that, best kind first and only of the best kind:
-- { { { r = recipe, n = makes }, ... }, ... } and which kind ("one", "more", "several").
function M.Solve(pool, recipes)
	local kinds, fits = 0, {}
	for _ in pairs(pool) do kinds = kinds + 1 end
	if kinds == 0 then return {} end
	local one, more = {}, {}
	for _, r in ipairs(recipes) do
		local n, inside = nil, true
		local need, k = {}, 0
		for _, g in ipairs(r.reagents) do
			if not need[g.id] then k = k + 1 end
			need[g.id] = (need[g.id] or 0) + (tonumber(g.count) or 1)
		end
		for id, c in pairs(need) do
			local have = pool[id] or 0
			if have < c then inside = false break end
			if n == nil then n = have / c elseif n ~= have / c then n = 0 end
		end
		if inside then
			fits[#fits + 1] = { r = r, need = need }
			if k == kinds and n and n >= 1 and n == math.floor(n) and n <= (r.most or 1) then
				local list = n == 1 and one or more
				list[#list + 1] = { { r = r, n = n } }
			end
		end
	end
	if #one > 0 then return one, "one" end
	if #more > 0 then return more, "more" end
	-- two or three recipes that use all of it together
	local several, steps = {}, 0
	local left = {}
	for id, n in pairs(pool) do left[id] = n end
	local function try(from, chosen)
		if #several > 3 or steps > 20000 then return end
		for i = from, #fits do
			steps = steps + 1
			local ok = true
			for id, c in pairs(fits[i].need) do if left[id] < c then ok = false break end end
			if ok then
				local rest = 0
				for id, c in pairs(fits[i].need) do left[id] = left[id] - c end
				for _, n in pairs(left) do rest = rest + n end
				chosen[#chosen + 1] = { r = fits[i].r, n = 1 }
				if rest == 0 then
					local copy = {}
					for k, v in ipairs(chosen) do copy[k] = v end
					several[#several + 1] = copy
				elseif #chosen < 3 then try(i, chosen) end
				chosen[#chosen] = nil
				for id, c in pairs(fits[i].need) do left[id] = left[id] + c end
			end
		end
	end
	try(1, {})
	return several, "several"
end

-- Materials we kept without knowing what for go to the lines that take them now ("crusader", they answered).
function M.Claim(t)
	local loose = t and t.matsLoose
	if not loose then return end
	for _, l in ipairs(t.lines or {}) do
		local info = M.Info(l)
		if info and not info.theirs and l.mats == nil then
			-- they gave us all it takes: it is made of their materials, whatever our usual way is
			local all = true
			for _, r in ipairs(info.reagents) do all = all and r.id ~= nil and (loose[r.id] or 0) >= (tonumber(r.count) or 1) end
			if all then
				l.mats = "customer"
				info = M.Info(l)
			end
		end
		if info and info.theirs then
			for _, r in ipairs(info.reagents) do
				if r.id and loose[r.id] then
					t.matsGot = t.matsGot or {}
					t.matsGot[r.id] = (t.matsGot[r.id] or 0) + loose[r.id]
					loose[r.id] = nil
				end
			end
		end
	end
	if not next(loose) then t.matsLoose = nil end
end

-- The other way round: something was taken off the order. Materials of theirs that nothing on it takes any more are
-- kept apart again (a tip, or for what they name next).
function M.Release(t)
	if not (t and t.matsGot) then return end
	local used = {}
	for _, l in ipairs(t.lines or {}) do
		local info = M.Info(l)
		if info and info.theirs then
			for _, r in ipairs(info.reagents) do if r.id then used[r.id] = true end end
		end
	end
	for id, n in pairs(t.matsGot) do
		if not used[id] then
			t.matsLoose = t.matsLoose or {}
			t.matsLoose[id] = (t.matsLoose[id] or 0) + n
			t.matsGot[id] = nil
		end
	end
	if not next(t.matsGot) then t.matsGot = nil end
end

local function listOf(pool)
	local out = {}
	for id, n in pairs(pool) do out[#out + 1] = { id = id, name = M.ItemName(id) or ("#" .. id), count = n } end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end
M.ListOf = listOf
-- Called when a trade went through, before it is booked. gave = we handed something over in it as well.
-- Returns "added", "asked" or nil.
function M.Discover(name, gave)
	local D = ns.Desk
	local items = window.kept or window.items
	local t = D.FindByUnitName(name)
	if not next(items) or (t and ns.db.ignore[t.key]) then return nil end
	-- what is left of it once the open order has what it takes
	local open = t and t.stage ~= "done" and t or nil
	local pool = {}
	for id, n in pairs(open and open.matsGot or {}) do pool[id] = n end
	for id, n in pairs(items) do pool[id] = (pool[id] or 0) + n end
	for _, l in ipairs(open and open.lines or {}) do
		local info = M.Info(l)
		if info and info.theirs then
			for _, r in ipairs(info.reagents) do
				if r.id and pool[r.id] then pool[r.id] = pool[r.id] - (tonumber(r.count) or 1) end
			end
		end
	end
	local recipes, material = everyRecipe()
	local now = {} -- of this trade
	for id, n in pairs(items) do
		local left = math.min(n, math.max(0, pool[id] or 0))
		if left > 0 and isMaterial(id, material) then now[id] = left end
	end
	if not next(now) then return nil end
	local all = {} -- and what we were still keeping from before
	for id, n in pairs(open and open.matsLoose or {}) do all[id] = n end
	for id, n in pairs(now) do all[id] = (all[id] or 0) + n end
	-- exactly what they just gave, or that and what we were keeping; after that whatever else either can be
	local ways, kind = M.Solve(all, recipes)
	if kind ~= "one" then
		local w, k = M.Solve(now, recipes)
		if k == "one" or #ways == 0 then ways, kind = w, k end
	end
	local done = gave and true or false
	for _, m in ipairs(ns.ActiveModules()) do
		if m.workedInTrade then
			local ok, yes = pcall(m.workedInTrade)
			done = done or (ok and yes and true or false)
		end
	end
	local here = ns.KeyOf(name) ~= nil and (ns.Group.UnitFor((t and t.key) or ns.KeyOf(name)) ~= nil)
	-- several it could be: the one they had from us before, if it is among them
	local pick = #ways == 1 and ways[1] or nil
	if not pick and #ways > 1 and kind ~= "several" then
		for _, w in ipairs(ways) do
			for _, l in ipairs(t and t.lines or {}) do
				if l.done and l.item == w[1].r.key then pick = w end
			end
		end
	end
	local sure = #ways == 1 and kind == "one" and #ways[1][1].r.reagents > 1 -- (a single material may be a tip)
	if done and not sure then return nil end -- they were served in this trade: the rest is a tip
	if not (t or here) and not (sure and ns.db.open) then return nil end -- a stranger who trades us a stack of cloth
	local who, lang = (t and t.name) or name, (t and t.lang) or ns.Lang()
	if pick then
		-- a guess of ours that none of this is for: they just showed what they meant
		for i = #(open and open.lines or {}), 1, -1 do
			local l = open.lines[i]
			local info = l.guess and M.Info(l)
			if info and info.theirs then
				local fed = false
				for _, r in ipairs(info.reagents) do fed = fed or (r.id ~= nil and (items[r.id] or (open.matsGot or {})[r.id]) ~= nil) end
				if not fed then table.remove(open.lines, i) end
			end
		end
		local says = {}
		for _, w in ipairs(pick) do
			for _, line in ipairs(w.r.lines(w.n)) do
				line.mats, line.fresh, line.fromMats = "customer", true, true
				line.guess = (not sure or done) and true or nil
				t = D.Pick(who, line, true)
				local ok, text = pcall(w.r.module.describe, line, ns.Lang())
				says[#says + 1] = ok and type(text) == "string" and text or tostring(line.service)
			end
		end
		M.Claim(t) -- what we had kept from before belongs to it
		local text = (not sure or done) and L["%s handed over the materials for %s, probably: it is on their order with a ?. Accept or dismiss it in their window."]
			or L["%s handed over the materials for %s: it is on their order."]
		ns.Print(text:format(t.short or t.name or "?", table.concat(says, " + ")))
		ns.Signal("DESK_CHANGED")
		return "added"
	end
	-- nothing takes exactly that, or several do: kept on their order, and they are asked
	t = open or (here and D.Reopen(who)) or nil
	local list = listOf(now)
	if t then
		t.matsLoose = all
		window.loose = now
		if #t.lines == 0 and t.stage == "waiting" then t.waitingFor = "answer" end
	end
	local key, vars = "matsWhat", { mats = M.Text(list, true), name = (t and t.short) or ns.FirstName(who) }
	if #ways > 1 and #ways <= 3 and kind ~= "several" then
		local names = {}
		for _, w in ipairs(ways) do
			local line, mod = w[1].r.lines(w[1].n)[1], w[1].r.module
			local ok, text = pcall(mod.describeChat or mod.describe, line, lang)
			names[#names + 1] = ok and type(text) == "string" and text or nil
		end
		key, vars.options = "matsWhich", table.concat(names, lang == "fr" and " ou " or " or ")
	end
	ns.Signal("DESK_CHANGED")
	if not t or D.Auto() < 2 or ns.db.msgOff[key] then
		ns.Print(L["%s handed over %s: no recipe of yours takes exactly that. Nothing was asked: that one is yours."]:format(vars.name, M.Text(list)))
		return nil
	end
	local text = ns.Fill(ns.Msg(key, lang), vars)
	if D.CustomersInGroup(t) > 0 and not text:lower():find(tostring(t.short):lower(), 1, true) then text = t.short .. ": " .. text end
	M.Tell(t, text)
	t.seen = GetTime and GetTime() or t.seen
	ns.Print(L["%s handed over %s: no recipe of yours takes exactly that. Asked them what it is for."]:format(vars.name, M.Text(list)))
	return "asked"
end

-- ---------------------------------------------------------------------------------------------
-- The sum for a ticket. What they handed over (and what lies in the trade window with it now) is shared out over
-- their open lines on their materials, in order; our own bags the same way over the lines on our materials.
--   { lines = { [line] = { theirs, need = { { id, name, count, got } }, short = { { id, name, count } }, cost } },
--     short = everything still missing from the customer, need = everything they must bring,
--     received = something already came in, cost = our material cost (nil when a price is missing) }
function M.Order(t)
	if t and t.matsLoose then M.Claim(t) end
	local pool, bags, received = {}, {}, false
	for id, n in pairs(t and t.matsGot or {}) do pool[id] = n received = true end
	for id, n in pairs(M.Window(t)) do pool[id] = (pool[id] or 0) + n end
	local out = { lines = {}, short = {}, need = {}, received = received, cost = 0 }
	local shortAt, needAt = {}, {}
	local function sum(list, at, id, name, n)
		local k = id or name
		if not at[k] then
			at[k] = { id = id, name = name, count = 0 }
			list[#list + 1] = at[k]
		end
		at[k].count = at[k].count + n
	end
	for _, l in ipairs(t and t.lines or {}) do
		local info = M.Info(l)
		if info then
			local theirs = info.theirs and true or false
			local row = { theirs = theirs, need = {}, short = {}, cost = info.cost }
			for _, r in ipairs(info.reagents) do
				local count = tonumber(r.count) or 1
				local name = r.name or (r.id and M.ItemName(r.id)) or ("#" .. tostring(r.id))
				local from = pool
				if not theirs then
					from = bags
					if r.id and bags[r.id] == nil then bags[r.id] = M.Count(r.id) or 0 end
				end
				local got = math.min(count, r.id and from[r.id] or 0)
				if r.id then from[r.id] = (from[r.id] or 0) - got end
				row.need[#row.need + 1] = { id = r.id, name = name, count = count, got = got }
				if got < count then row.short[#row.short + 1] = { id = r.id, name = name, count = count - got } end
				if theirs then
					sum(out.need, needAt, r.id, name, count)
					if got < count then sum(out.short, shortAt, r.id, name, count - got) end
				end
			end
			if not theirs and out.cost then out.cost = info.cost and (out.cost + info.cost) or nil end
			out.lines[l] = row
		end
	end
	return out
end
-- The order's materials as a list to look at (the Materials view of a conversation window) and to shop from:
--   theirs, ours = { { id, name, need, have } }: what they bring (have = received, or in the trade window now) and
--     what comes from our bags;  loose = materials we hold for them without knowing what for: { { id, name, count } };
--   buy = { { id, name, count } }: everything still missing, whoever brings it;  kinds / ready = how many different
--     materials there are, and how many of them are complete.
function M.Sheet(t)
	local out = { theirs = {}, ours = {}, loose = {}, buy = {}, kinds = 0, ready = 0 }
	if not t then return out end
	local order, at = M.Order(t), {}
	for _, l in ipairs(t.lines or {}) do
		local row = order.lines[l]
		for _, n in ipairs(row and row.need or {}) do
			local list = row.theirs and out.theirs or out.ours
			local key = (row.theirs and "t" or "o") .. tostring(n.id or n.name)
			local e = at[key]
			if not e then
				e = { id = n.id, name = n.name, need = 0, have = 0 }
				at[key] = e
				list[#list + 1] = e
			end
			e.need, e.have = e.need + n.count, e.have + n.got
		end
	end
	local buyAt = {}
	for _, list in ipairs({ out.theirs, out.ours }) do
		for _, e in ipairs(list) do
			out.kinds = out.kinds + 1
			if e.have >= e.need then out.ready = out.ready + 1
			else
				local k = e.id or e.name
				if not buyAt[k] then
					buyAt[k] = { id = e.id, name = e.name, count = 0 }
					out.buy[#out.buy + 1] = buyAt[k]
				end
				buyAt[k].count = buyAt[k].count + e.need - e.have
			end
		end
	end
	out.loose = t.matsLoose and M.ListOf(t.matsLoose) or {}
	return out
end
-- The recipes of the open lines on their materials (a shopping list is named after them).
function M.Spells(t)
	local out = {}
	for _, l in ipairs(t and t.lines or {}) do
		local info = M.Info(l)
		if info and info.theirs and info.spell then out[#out + 1] = info.spell end
	end
	return out
end
-- Does anything open on this ticket take materials (theirs or ours)?
function M.Any(t)
	for _, l in ipairs(t and t.lines or {}) do
		if M.Info(l) then return true end
	end
	return false
end

-- ---------------------------------------------------------------------------------------------
-- Telling the customer. Party chat when they are in the group (the one-whisper rule), a whisper otherwise; the
-- same list goes to their Shopper's BFF when they run it.
-- A manual send from a conversation can pass its channel choice from Chats.Route.
function M.Tell(t, text, via, service)
	local name = t.name or t.short or t.key
	if ns.Sign then text = ns.Sign("mats", text, t, t.lang, service) end
	if via == "p" or (via ~= "w" and ns.Group and ns.Group.UnitFor and t.key and ns.Group.UnitFor(t.key)) then
		ns.GroupSay(text, name)
		return "party"
	end
	ns.Whisper(name, text)
	return "whisper"
end
function M.SendList(t, list, spells)
	if t and ns.ShopList and ns.ShopList.Send then pcall(ns.ShopList.Send, t.name or t.short or t.key, list, spells) end
end
-- The one line that asks for materials, or nil when nothing is missing: only what is still short. Also returns
-- that list and the recipes it is for, for the customer's shopping list.
function M.AskLine(t, lang)
	local m = M.Order(t)
	if #m.short == 0 then return nil end
	local head
	if lang == "fr" then head = m.received and "il manque encore : " or "compos à apporter : "
	else head = m.received and "still missing: " or "mats to bring: " end
	return head .. M.Text(m.short, true), m.short, M.Spells(t)
end
-- The "Ask for mats" button. Returns the text and "party" | "whisper", or nil when there was nothing to ask.
function M.Ask(t)
	if not t then return nil end
	local text, list, spells = M.AskLine(t, t.lang)
	if not text then
		ns.Print(L["Not sent: nothing is missing for %s."]:format(tostring(t.short)))
		return nil
	end
	local how = M.Tell(t, text)
	M.SendList(t, list, spells)
	ns.Print(L["Asked %s for: %s"]:format(tostring(t.short), text))
	return text, how
end
-- What is still to bring when something is; else the whole list of what their order takes.
function M.ChatLine(t)
	local text, list, spells = M.AskLine(t, t.lang)
	if text then return text, list, spells end
	local all, at, ids = {}, {}, {}
	for _, l in ipairs(t.lines or {}) do
		local info = M.Info(l)
		if info then
			if info.spell then ids[#ids + 1] = info.spell end
			for _, r in ipairs(info.reagents) do
				local k = r.id or r.name
				if not at[k] then
					at[k] = { id = r.id, name = r.name, count = 0 }
					all[#all + 1] = at[k]
				end
				at[k].count = at[k].count + (tonumber(r.count) or 1)
			end
		end
	end
	if #all == 0 then return nil end
	return (t.lang == "fr" and "compos : " or "mats: ") .. M.Text(all, true), all, ids
end
function M.Chat(t)
	if not t then return nil end
	local text, list, spells = M.ChatLine(t)
	if not text then return nil end
	local how = M.Tell(t, text)
	M.SendList(t, list, spells)
	return text, how
end
-- 'whisper "link mats" for a list of mats': what the invitation says at its end (Desk.lua, D.Tell) to someone who is
-- to bring materials. Nil when there is nothing to bring, when they said themselves that they have the materials,
-- when they asked for the list already, and when we would not answer (Texts: unticked; shop closed or away).
local function answers()
	return not ns.db.msgOff.matsHint and ns.Desk.Auto() >= 2
end
function M.Hint(t, lang)
	if not t or t.matsAsked or not answers() or (ns.db.listen and ns.db.listen.whisper == false) then return nil end
	local bring = false
	for _, l in ipairs(ns.Desk.Open(t)) do
		local info = M.Info(l)
		if info and info.theirs and l.mats ~= "customer" then bring = true end
	end
	if not bring or not M.AskLine(t, lang) then return nil end -- (reading the list also makes the game load the item links)
	local text = ns.Msg("matsHint", lang)
	return text ~= "" and text or nil
end
-- They asked for it ("link mats"): the list goes to them, as from the send button. It is an answer, so it does not
-- count as our one whisper. Not for a guess at what they ordered, and not twice in a few seconds. True when dealt with.
M.ASK_GAP = 15
function M.Asked(t)
	if not t or not answers() or ns.db.ignore[t.key] then return false end
	for _, l in ipairs(t.lines or {}) do
		if l.guess and M.Info(l) then return false end
	end
	local clock = GetTime and GetTime() or 0
	if t.matsAskedAt and clock - t.matsAskedAt < M.ASK_GAP then return true end
	if not M.Chat(t) then return false end
	t.matsAsked, t.matsAskedAt, t.seen = true, clock, clock
	return true
end
-- The same for one line of the order: what is still missing for it once part arrived, else all it takes.
function M.ChatLineOf(t, line)
	local info = M.Info(line)
	if not info then return nil end
	local row = M.Order(t).lines[line]
	local part = row ~= nil and row.theirs and #row.short > 0 and #row.short < #row.need
	if not part and row and row.theirs then
		for i, n in ipairs(row.need) do part = part or (row.short[i] and row.short[i].count < n.count) end
	end
	local list = {}
	if part then
		list = row.short
	else
		for _, r in ipairs(info.reagents) do list[#list + 1] = { id = r.id, name = r.name, count = tonumber(r.count) or 1 } end
	end
	if #list == 0 then return nil end
	local what = say(info, t.lang)
	local head
	if t.lang == "fr" then head = (part and "il manque encore pour %s : " or "compos pour %s : "):format(what)
	else head = (part and "still missing for %s: " or "mats for %s: "):format(what) end
	return head .. M.Text(list, true), list, info.spell and { info.spell } or {}
end
function M.ChatOf(t, line)
	if not t then return nil end
	local text, list, spells = M.ChatLineOf(t, line)
	if not text then return nil end
	local how = M.Tell(t, text, nil, line.service)
	M.SendList(t, list, spells)
	return text, how
end

-- Save the heading while the right profession is open. A book can contain hundreds of recipes but only
-- a handful of headings, so look each one up once per scan.
function M.BookHeading(info, headings)
	if type(info) ~= "table" then return nil end
	if type(info.categoryName) == "string" and info.categoryName ~= "" then return info.categoryName end
	local id = info.categoryID
	if not id or id == 0 then return nil end
	if headings[id] == nil then
		local category = call(C_TradeSkillUI and C_TradeSkillUI.GetCategoryInfo, id)
		local name = type(category) == "table" and category.name
		headings[id] = type(name) == "string" and name ~= "" and name or false
	end
	return headings[id] or nil
end

-- Recipe links in a conversation. Keep the game's own links when reading the book: the same lookup
-- can return nothing once the window is closed. Never substitute a trade (whole-book) link.
local function validLink(link)
	if type(link) ~= "string" or (ns.Secret and ns.Secret(link)) or link:find("|Htrade:", 1, true) then return nil end
	return link:find("|H.-|h.-|h") and link or nil
end
function M.ReadRecipeLink(id, link, saved)
	return validLink(link) or validLink(saved) or (id and validLink(call(C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink, id)))
end
function M.RecipeLink(id, saved)
	local link = M.ReadRecipeLink(id, saved)
	if link or not id then return link end
	return validLink(call(C_Spell and C_Spell.GetSpellLink, id)) or validLink(call(GetSpellLink, id))
end

local function sendSection(name, t, recipes, service)
	local links = {}
	for i, r in ipairs(recipes) do
		links[i] = M.RecipeLink(r.id, r.link) or M.ItemLink(r.item) or ("[" .. r.name .. "]")
	end
	-- Follow the conversation's channel choice. Both routes use the paced queue, which splits between links.
	local via = ns.Chats and ns.Chats.Route(name)
	return M.Tell(t or { name = name, key = ns.KeyOf(name) }, table.concat(links, " "), via, service)
end

-- A module passes this character's learned recipes in book order. Build the groups only on right-click.
function M.BookMenu(name, t, recipes, sectionOf, service)
	local groups, options = {}, {}
	for _, recipe in ipairs(recipes) do
		local title = sectionOf(recipe) or L["Other"]
		local group = groups[title]
		if not group then
			group = {}
			groups[title] = group
			options[#options + 1] = { text = title, pick = function() return sendSection(name, t, group, service) end }
		end
		group[#group + 1] = recipe
	end
	for _, o in ipairs(options) do o.text = o.text .. " (" .. #groups[o.text] .. ")" end
	return options
end

-- The materials icon at the end of a conversation window's typing line (a module puts it in its chatSends; the
-- window shows it once whichever modules offer it). Right-click: one line of several only.
function M.SendIcon(name, t)
	local open, icon = {}, nil
	for _, l in ipairs(t and t.lines or {}) do
		local info = M.Info(l)
		if info then
			open[#open + 1] = { line = l, info = info }
			icon = icon or info.icon
		end
	end
	local menu
	if #open > 1 then
		menu = function()
			local options = { { text = L["All of it (%d)"]:format(#open), pick = function() M.Chat(t) end } }
			for _, o in ipairs(open) do
				local label = say(o.info, ns.Lang and ns.Lang() or "en")
				options[#options + 1] = { text = label:sub(1, 1):upper() .. label:sub(2), pick = function() M.ChatOf(t, o.line) end }
			end
			return options
		end
	end
	return { id = "mats", icon = icon or "Interface\\Icons\\INV_Misc_Bag_10", title = L["Send the materials"], off = #open == 0,
		tip = #open > 0 and L["One click: the materials for what they ordered go to this customer, as item links. Only what is still missing when part of it arrived."]
			or L["Nothing to send yet: nothing they ordered takes materials."],
		menu = menu, menuTip = L["Right-click: the materials of one order only."],
		run = function() if t then M.Chat(t) end end }
end
