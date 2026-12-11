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
	["All of it (%d)"] = "Tout (%d)",
	["Not sent: nothing is missing for %s."] = "Rien envoyé : il ne manque rien pour %s.",
	["Asked %s for: %s"] = "Demandé à %s : %s",
	["Ask for mats"] = "Demander les compos",
	["%s handed over the materials for more: %s on their order now. A tip? Remove it in their window."] = "%s a donné les compos pour davantage : %s sur sa commande maintenant. Un pourboire ? Retirez-le dans sa fenêtre.",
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
function M.OnTradeOpened() window.items, window.kept = {}, nil end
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
	local items = window.kept or window.items
	window.items, window.kept = {}, nil
	if not (t and next(items)) then return end
	local used = {}
	for _, l in ipairs(t.lines or {}) do
		local info = M.Info(l)
		if info and info.theirs then
			for _, r in ipairs(info.reagents) do if r.id then used[r.id] = true end end
		end
	end
	for id, n in pairs(items) do
		if used[id] then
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
-- The sum for a ticket. What they handed over (and what lies in the trade window with it now) is shared out over
-- their open lines on their materials, in order; our own bags the same way over the lines on our materials.
--   { lines = { [line] = { theirs, need = { { id, name, count, got } }, short = { { id, name, count } }, cost } },
--     short = everything still missing from the customer, need = everything they must bring,
--     received = something already came in, cost = our material cost (nil when a price is missing) }
function M.Order(t)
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
-- For the scam guard (Guards.lua): what their open lines on their materials still need from them, less what they
-- handed over before. { [itemID] = { count = , name = } }, a material fully covered kept with count 0 (more of it
-- is not a wrong item); nil when no line of theirs takes materials.
function M.Needed(t)
	local need, any = {}, false
	for _, l in ipairs(t and t.lines or {}) do
		local info = M.Info(l)
		if info and info.theirs then
			for _, r in ipairs(info.reagents) do
				if r.id then
					local e = need[r.id] or { count = 0, name = r.name }
					e.count = e.count + (tonumber(r.count) or 1)
					need[r.id] = e
					any = true
				end
			end
		end
	end
	if not any then return nil end
	for id, n in pairs(t.matsGot or {}) do
		local e = need[id]
		if e then e.count = math.max(0, e.count - n) end
	end
	return need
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
function M.Tell(t, text)
	local name = t.name or t.short or t.key
	if ns.Group and ns.Group.UnitFor and t.key and ns.Group.UnitFor(t.key) then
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
	local how = M.Tell(t, text)
	M.SendList(t, list, spells)
	return text, how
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
