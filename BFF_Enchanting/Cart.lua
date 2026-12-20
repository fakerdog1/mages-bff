-- One private, temporary cart per buyer, shared by whisper commands and Shopper's BFF.
-- Editing a cart never creates a ticket. Only an explicit checkout whisper can do that.
local ADDON, E = ...
local BFF, B = BFF, E.Browse
local C = {}
E.Cart = C
local LIMIT, LIFE, MAX_BUYERS = 12, 1800, 80
local carts, preview = {}, {}
local function cartFor(sender)
	if not sender then return preview end -- isolated /bff test commands
	local now, key = GetTime(), B.FullName(sender)
	local c = carts[key]
	if not c or now - c.at >= LIFE then
		local oldest, n = nil, 0
		for k, v in pairs(carts) do
			if now - v.at >= LIFE then carts[k] = nil
			else
				n = n + 1
				if not oldest or v.at < carts[oldest].at then oldest = k end
			end
		end
		if n >= MAX_BUYERS then carts[oldest] = nil end
		c = {}
		carts[key] = c
	end
	c.at = now
	return c
end

function C.Focus(sender, r)
	if sender and not r and not carts[B.FullName(sender)] then return end
	local c = cartFor(sender)
	c.last = r and r.key
end

local en = { add = "add", remove = "remove", cart = "cart", clear = "clear", checkout = "checkout" }
local fr = { ajouter = "add", ajoute = "add", retirer = "remove", retire = "remove",
	panier = "cart", vider = "clear", commander = "checkout" }
function C.Parse(first, rest, raw)
	local op = en[first] or fr[first]
	local page = rest:match("^p(%d+)$") or rest:match(" p(%d+)$")
	if first == "mats" or first == "compos" or first == "composants" then
		if rest ~= "" and not rest:match("^p%d+$") and rest ~= "cart" and rest ~= "panier" then return end
		op = "mats"
	end
	if not op then return end
	local q = { cart = op, fr = fr[first] ~= nil or first == "compos" or first == "composants", page = tonumber(page) or 1 }
	if op == "add" or op == "remove" then
		q.term = rest
		-- Normalization strips punctuation. Never turn a negative or fractional quantity into a valid one.
		if raw:find("%s%-%s*%d") or raw:find("%d[.,/]%d") then q.cart = "help" end
	elseif op == "cart" or op == "mats" then
		if rest ~= "" and not rest:match("^p%d+$") and rest ~= "cart" and rest ~= "panier" then q.cart = "help" end
	elseif not raw:lower():match("^%s*!" .. first .. "%s*$") then
		-- A question like "!checkout?" must never submit the cart.
		q.cart = "help"
	end
	return q
end

local function count(c)
	local n = 0
	for _, v in ipairs(c) do n = n + v.n end
	return n
end
local function empty(f)
	return f and "Panier vide. Tapez !ench pour choisir." or "Cart empty. Whisper !ench to browse."
end
local function help(f)
	return f and "Après une recette, tapez !ajouter. Vérifiez !panier avant !commander."
		or "Whisper !add after a recipe. Review !cart before !checkout."
end
local function short(key, lang)
	local r = E.recipeOf(key)
	if not r then return E.say(key, lang) end
	if r.amount then return B.CartName(r, lang) end
	return B.Command(r, lang):sub(2)
end
local function unavailable(f)
	return f and "Cet enchantement n'est plus disponible. Vérifiez !panier ou !vider."
		or "That enchant is unavailable. Check !cart or !clear."
end

-- Page on complete entries. A request returns a single readable whisper even for a full cart.
local function page(parts, head, cmd, n, tail)
	local pages, line = {}, head
	for i, part in ipairs(parts) do
		local nextLine = line .. (line == head and "" or ", ") .. part
		-- Show the next page first. Offer checkout only after the full list.
		local room = i < #parts and (#cmd + 10) or #tail
		if #nextLine + room > B.PAGE_SIZE and line ~= head then
			pages[#pages + 1], line = line, head .. part
		else line = nextLine end
	end
	pages[#pages + 1] = line
	local i = math.min(math.max(n, 1), #pages)
	if i < #pages then return pages[i] .. " ... " .. cmd .. " p" .. (i + 1) end
	return #line + #tail <= BFF.Text.MAX_CHAT and line .. tail or line
end

local function checkoutTip(f)
	return f and "  ·  !commander pour être invité" or "  ·  !checkout for an invite"
end

local function totals(c, lang, n)
	local f = lang == "fr"
	local materials, at, unknown = {}, {}, false
	for _, v in ipairs(c) do
		local r = E.recipeOf(v.key)
		if not r or #r.reagents == 0 then unknown = true end
		for _, m in ipairs(r and r.reagents or {}) do
			local key = m.id or m.name
			if key then
				if not at[key] then
					at[key] = { id = m.id, name = m.name, count = 0 }
					materials[#materials + 1] = at[key]
				end
				at[key].count = at[key].count + v.n * (m.count or 1)
			else unknown = true end
		end
	end
	local mats = {}
	for _, m in ipairs(materials) do
		local name = m.name or (m.id and E.itemName(m.id))
		if not name or #name > 150 then name = "#" .. tostring(m.id or "?") end
		mats[#mats + 1] = m.count .. " " .. name
	end
	if unknown then mats[#mats + 1] = f and "compos incomplets" or "some mats unknown" end
	return page(mats, f and "Compos - " or "Mats - ", f and "!compos" or "!mats", n, checkoutTip(f))
end

local function summary(c, lang, n)
	local f, entries = lang == "fr", {}
	for _, v in ipairs(c) do
		local caption = (v.n > 1 and (v.n .. "x ") or "") .. short(v.key, lang)
		if not B.Offered(E.recipeOf(v.key)) then caption = caption .. (f and " (indisponible)" or " (unavailable)") end
		entries[#entries + 1] = caption
	end
	local head = (f and "Panier (" or "Cart (") .. count(c) .. ") - "
	local first = E.recipeOf(c[1].key)
	local example = first and B.CartName(first, lang) or short(c[1].key, lang)
	local tail = f and (" · !retirer " .. example .. " · !vider · !compos · !commander")
		or (" · !remove " .. example .. " · !clear · !mats · !checkout")
	return page(entries, head, f and "!panier" or "!cart", n, tail .. " · !ench")
end

-- Match only names from this book. Do not feed a cart edit through the chat request matcher.
-- Rebuild the table on a new scan. Availability and cart membership are checked on each edit.
local indexedBook, terms, choices
local function index()
	local known = E.known()
	if indexedBook == known then return end
	indexedBook, terms, choices = known, {}, {}
	local function register(map, name, key)
		name = BFF.Text.normalize(name):match("^%s*(.-)%s*$")
		map[name] = map[name] or {}
		map[name][key] = true
	end
	for _, r in ipairs(known) do
		register(terms, r.name, r.key)
		for _, lang in ipairs({ "en", "fr" }) do
			local cmd = B.Command(r, lang)
			register(terms, cmd, r.key)
			local name = B.CartName(r, lang, cmd)
			register(terms, name, r.key)
			if lang == "en" and r.effect == "stats" then
				register(terms, name:gsub(" all stats$", " stats"), r.key)
			end
			local group = cmd:match("^(.+) %d+$")
			if group then register(choices, group, r.key) end
		end
	end
end

local function resolve(c, term, candidates)
	if term == "" then
		if not c.last then return end
		for _, r in ipairs(candidates) do if r.key == c.last then return { r }, 1 end end
		return {}, 1
	end
	index()
	-- A complete printed recipe like "chest int 8" means one cast. A quantity always follows
	-- the whole recipe, e.g. "chest 8 int 2". The older explicit x2 suffix works as well.
	local key, n = term, 1
	if not terms[key] then
		local name, qty = term:match("^(.+) x?(%d+)$")
		if name and terms[name] then key, n = name, tonumber(qty) end
	end
	local matches = terms[key] or choices[key]
	if not matches then return end
	local found = {}
	for _, r in ipairs(candidates) do
		if matches[r.key] then found[#found + 1] = r end
	end
	return found, n, not terms[key]
end

local function change(c, q, list, lang)
	local f, adding = lang == "fr", q.cart == "add"
	local candidates = list
	if not adding then
		candidates = {}
		for _, v in ipairs(c) do candidates[#candidates + 1] = E.recipeOf(v.key) end
	end
	local found, qty, incomplete = resolve(c, q.term, candidates)
	if q.term ~= "" then c.last = nil end
	if not found then return help(f) end
	if qty < 1 or qty > LIMIT or (adding and count(c) + qty > LIMIT) then
		return f and "12 enchantements maximum. Vérifiez !panier." or "Up to 12 enchants per cart. Check !cart."
	end
	if #found == 0 then return adding and unavailable(f) or (f and "Absent du panier. Tapez !panier." or "Not in your cart. Try !cart.") end
	if incomplete or #found > 1 then
		local cmd = adding and (f and "!ajouter " or "!add ") or (f and "!retirer " or "!remove ")
		local options = {}
		for i = 1, math.min(3, #found) do
			local option = cmd .. B.CartName(found[i], lang) .. " 1"
			if #table.concat(options, ", ") + #option > 216 then break end
			options[i] = option
		end
		return (f and "Précisez, par exemple " or "Please be specific, e.g. ") .. table.concat(options, ", ")
	end
	local r, entry, index = found[1]
	for i, v in ipairs(c) do if v.key == r.key then entry, index = v, i break end end
	if adding then
		if not entry then
			entry = { key = r.key, id = r.id, n = 0 }
			c[#c + 1] = entry
		end
		entry.n = entry.n + qty
		c.last = r.key
	else
		qty = math.min(qty, entry.n)
		entry.n = entry.n - qty
		if entry.n <= 0 then table.remove(c, index) end
	end
	local name = short(r.key, lang)
	if qty > 1 then name = qty .. "x " .. name end
	local lead = adding and (f and "Ajouté " or "Added ") or (f and "Retiré " or "Removed ")
	local nextStep = f and "  ·  !panier (" or "  ·  !cart ("
	local n = count(c)
	local line = lead .. name .. nextStep .. n .. ")" .. (n > 0 and checkoutTip(f) or "  ·  !ench")
	if adding then
		local slots = B.OtherSlots(list, lang, r.slot)
		if #line + #slots <= BFF.Text.MAX_CHAT then
			line = line .. slots
		elseif #line + #" · !ench" <= BFF.Text.MAX_CHAT then
			line = line .. " · !ench"
		end
	end
	return line, true
end

-- K1 is the seller's cart snapshot. C1 is a Shopper edit of the revision the buyer last saw.
-- The default supplier matters even on a free quote, e.g. a regular's fee has been waived.
local sources = { customer = "c", seller = "s" }
local function defaultSource()
	return E.customerBrings({}) and "c" or "s"
end
local function snapshot(sender, s, c, state)
	if not s then return end
	local rows = {}
	for _, v in ipairs(c) do
		if not v.id or s.ids[v.id] ~= v.key then
			return BFF.ShopList.SendPayload(sender, "K1;" .. s.token .. ";" .. s.rev .. ";unavailable;")
		end
		rows[#rows + 1] = v.id .. ":" .. v.n .. ":" .. (sources[v.who] or "d")
	end
	local source = #rows > 0 and (";" .. defaultSource()) or ""
	BFF.ShopList.SendPayload(sender, "K1;" .. s.token .. ";" .. s.rev .. ";" .. state .. ";" .. table.concat(rows, ",") .. source)
end
function C.Attach(sender, s)
	if not carts[B.FullName(sender)] then return end
	local c = cartFor(sender)
	if #c > 0 then
		s.rev = 1
		snapshot(sender, s, c, "updated")
	end
end

function C.Receive(text, sender)
	if not B.Enabled() or not B.Allowed(sender) then return end
	local token, rev, data = text:match("^C1;(%d+);(%d+);([%d:,csd]*)$")
	local s = token and E.BookSession(sender)
	if not s or s.token ~= token or GetTime() < (s.editAt or 0) then return end
	s.editAt = GetTime() + 0.15
	local c = cartFor(sender)
	if tonumber(rev) ~= s.rev then return snapshot(sender, s, c, "changed") end
	local n, rows, seen = 0, {}, {}
	if data ~= "" then
		for row in (data .. ","):gmatch("([^,]*),") do
			local id, qty, role = row:match("^(%d+):(%d+):([csd])$")
			id, qty = tonumber(id), tonumber(qty)
			if not id or not qty or qty < 1 or qty + n > LIMIT or seen[id] or not s.ids[id] then return end
			n, seen[id] = n + qty, true
			local r = E.recipeOf(s.ids[id])
			if not B.Offered(r) or r.id ~= id then return snapshot(sender, s, c, "unavailable") end
			local quote = s.quotes[id]
			if not quote or E.BookQuote(r, sender) ~= quote then return snapshot(sender, s, c, "prices") end
			if role ~= "d" and not quote:match("^[^;]+,") then return end
			local who = role == "c" and "customer" or role == "s" and "seller" or nil
			rows[#rows + 1] = { key = r.key, id = id, n = qty, who = who, quote = quote,
				default = not who and defaultSource() or nil }
		end
	end
	-- An edit either replaces the whole cart or changes nothing. It can never check out.
	carts[B.FullName(sender)] = rows
	rows.at, rows.last = GetTime(), c.last
	s.rev = s.rev + 1
	snapshot(sender, s, rows, "saved")
end

local function checkout(c, sender, lang)
	local f = lang == "fr"
	if not sender then return f and "Aperçu. Aucune commande envoyée." or "Preview only. No order placed." end
	local s = E.BookSession(sender)
	local lines, stock = {}, {}
	for _, v in ipairs(c) do
		local r = E.recipeOf(v.key)
		if not B.Offered(r) or r.id ~= v.id then
			snapshot(sender, s, c, "unavailable")
			return unavailable(f)
		end
		if (v.quote and E.BookQuote(r, sender) ~= v.quote) or (v.default and v.default ~= defaultSource()) then
			snapshot(sender, s, c, "prices")
			return f and "L'offre a changé. Actualisez le panier avant de commander." or "Offer changed. Refresh your cart before checkout."
		end
		local line = E.line(v.key, v.who)
		if not E.customerBrings(line) or E.opt("castNow") then
			for _, m in ipairs(r.reagents) do
				if m.id then stock[m.id] = (stock[m.id] or 0) + v.n * (m.count or 1) end
			end
		end
		for i = 1, v.n do
			local l = BFF.Enchanting.Line(v.key, v.who)
			if l.state ~= "ready" then
				snapshot(sender, s, c, "stock")
				return f and "Il me manque des compos. Panier conservé." or "I'm short of materials. Your cart is saved."
			end
			lines[#lines + 1] = l
		end
	end
	for id, needed in pairs(stock) do
		if (E.itemCount(id) or 0) < needed then
			snapshot(sender, s, c, "stock")
			return f and "Il me manque des compos. Panier conservé." or "I'm short of materials. Your cart is saved."
		end
	end
	local desk, key = BFF.Desk, BFF.KeyOf(sender)
	local old = BFF.queue:find(key)
	if old and old.name and B.FullName(old.name) ~= B.FullName(sender) then return unavailable(f) end
	-- Use one fully judged request. Desk handles busy/party rules, quotes, trade tracking and the invite.
	local req = { lines = lines, lang = lang, confidence = "sure", cart = true }
	desk.Handle(sender, req, BFF.L["Whisper"], true, f and "!commander" or "!checkout")
	local t = BFF.queue:find(key)
	if not t then return unavailable(f) end
	carts[B.FullName(sender)] = nil
	if s then
		s.rev = s.rev + 1
		snapshot(sender, s, {}, "ordered")
	end
	if old or not t.accepted then
		return f and "Commande reçue. Je vois votre liste." or "Order received. I have your list."
	end
end

function C.Answer(q, list, lang, sender)
	local c, f = cartFor(sender), lang == "fr"
	local line, changed
	if q.cart == "help" then return help(f) end
	if q.cart == "add" or q.cart == "remove" then
		line, changed = change(c, q, list, lang)
	elseif #c == 0 then return empty(f)
	elseif q.cart == "checkout" then return checkout(c, sender, lang)
	elseif q.cart == "clear" then
		for i = #c, 1, -1 do c[i] = nil end
		c.last = nil
		line, changed = f and "Panier vidé. !ench pour continuer." or "Cart cleared. !ench to keep browsing.", true
	elseif q.cart == "mats" then return totals(c, lang, q.page)
	else return summary(c, lang, q.page) end
	if changed and sender then
		local s = E.BookSession(sender)
		if s then
			s.rev = s.rev + 1
			snapshot(sender, s, c, "updated")
		end
	end
	return line
end

-- Keep a large checkout in a single invitation. The Desk still has one line per cast.
function C.Quote(out, ticket, lang)
	local lines = BFF.Desk.Open(ticket)
	if #lines < 2 then return end
	local total, cost, buyer, seller, tips = 0, false, false, false, false
	local names, counts = {}, {}
	for _, line in ipairs(lines) do
		if line.service ~= E.SERVICE or not line.item then return end
		if not counts[line.item] then names[#names + 1] = line.item end
		counts[line.item] = (counts[line.item] or 0) + 1
		local price = BFF.Desk.PriceOf(line, ticket)
		total = total + BFF.Pricing.required(price)
		cost = cost or price.mode == "own_mats"
		if E.customerBrings(line) then buyer = true else seller = true end
		tips = tips or price.mode == "mats_tip" or price.mode == "tips" or price.mode == "fixed_tip"
	end
	for i, key in ipairs(names) do
		names[i] = (counts[key] > 1 and counts[key] .. "x " or "") .. short(key, lang)
	end
	local f = lang == "fr"
	out.service = table.concat(names, ", ")
	if #out.service > 95 then out.service = #lines .. (f and " enchantements" or " enchants") end
	if out.bothways ~= "" then return end
	if cost then out.price = (f and "prix des compos + " or "material cost + ") .. BFF.Pricing.money(total, lang)
	elseif total > 0 then out.price = BFF.Pricing.money(total, lang) .. (f and " au total" or " total")
	elseif tips then out.price = f and "pourboire bienvenu" or "tips welcome"
	else out.price = f and "gratuit" or "free" end
	if buyer and seller then out.price = (f and "compos partagés, " or "shared mats, ") .. out.price
	elseif buyer then out.price = (f and "vos compos, " or "your mats, ") .. out.price end
end
