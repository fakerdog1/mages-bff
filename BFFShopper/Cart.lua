-- Shopper keeps a local shopping list even when the seller goes offline. Only edits go over
-- the private addon channel. Checkout is a normal whisper sent directly by a button click.
local ADDON, S = ...
local B, L = S.Book, S.L
local C = { LIMIT = 12 }
S.Cart = C
local function clock() return GetTime and GetTime() or time() end
local function after(delay, fn)
	if C_Timer and C_Timer.After then C_Timer.After(delay, fn) end
end
function C.Owner(sender)
	local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
	if not sender:find("-", 1, true) then sender = sender .. "-" .. realm:gsub("%s", "") end
	return ((UnitName("player") or "") .. "-" .. realm .. "/" .. sender):lower()
end
function C.BookForList(list)
	if not list.owner then return end
	for _, book in ipairs(B.recent) do
		if C.Owner(book.sender) == list.owner and B.Valid(book) then return book end
	end
end
local function encode(rows)
	local out = {}
	for i, v in ipairs(rows) do out[i] = v.id .. ":" .. v.n .. ":" .. v.role end
	return table.concat(out, ",")
end
local function get(rows, id)
	for i, v in ipairs(rows) do if v.id == id then return v, i end end
end

function C.Entry(book, row)
	return row and get(book.cart, row.id)
end

-- Keep only plain local data in SavedVariables. Details, sessions and checkout permission expire.
function C.Attach(book)
	if book.cart then return end
	book.cart, book.rev = {}, 0
	if book.demo then return end
	book.owner = C.Owner(book.sender)
	for _, l in ipairs(S.Lists()) do
		if l.owner == book.owner and l.cart and not l.ordered then
			for i, v in ipairs(l.cart) do
				book.cart[i] = { id = v.id, n = v.n, role = v.role, default = v.default, name = v.name, items = v.items, quote = v.quote }
			end
			book.list = l
			break
		end
	end
end

function C.Count(book)
	local n = 0
	for _, v in ipairs(book.cart or {}) do n = n + v.n end
	return n
end

-- The quote selected by the buyer applies to every cast of the same enchant.
local function setDetail(v, row)
	local rank = row.effect:match("^%+%d+%%?")
	v.name = row.name .. (rank and not row.name:find(rank, 1, true) and " (" .. rank .. ")" or "")
	local d = row.detail
	if not d then return end
	if #d.quotes == 1 then v.role = "d" end
	local seller = v.role == "s" or (v.role == "d" and v.default == "s")
	v.quote = d.quotes[seller and #d.quotes or 1]
	v.items = d.items
end
local function supplied(v)
	if v.role ~= "d" then return v.role == "s" end
	if v.default then return v.default == "s" end
	local mode = v.quote and v.quote.mode
	return mode and mode ~= "mats_fee" and mode ~= "mats_tip"
end
C.Supplied = supplied

function C.Totals(book)
	local items, index, money, missing, cost, tips = {}, {}, 0, false, false, false
	for _, v in ipairs(book.cart) do
		local seller = supplied(v)
		if not v.items or #v.items == 0 then missing = true end
		for _, it in ipairs(v.items or {}) do
			local m = index[it.id]
			if not m then
				m = { id = it.id, name = it.name, count = 0, bring = 0 }
				index[it.id], items[#items + 1] = m, m
			end
			m.count = m.count + it.count * v.n
			if not seller then m.bring = m.bring + it.count * v.n end
		end
		if v.quote then
			local mode = v.quote.mode
			if mode == "own_mats" then cost = true end
			if mode == "mats_tip" or mode == "tips" or mode == "fixed_tip" then tips = true end
			if mode ~= "free" and mode ~= "tips" and mode ~= "mats_tip" then
				money = money + v.n * v.quote.amount
			end
		end
	end
	return items, money, missing, cost, tips
end

local function save(book, ordered)
	local items, _, missing = C.Totals(book)
	if book.demo then
		local l = book.list or { from = book.sender, preview = true }
		l.items, l.cart, l.spells, l.got = items, book.cart, {}, {}
		for i, v in ipairs(l.cart) do l.spells[i] = v.id end
		book.list = l
	else
		book.list = S.SaveCart(book.owner, book.sender, book.cart, items, ordered)
	end
	if book.list then book.list.incomplete = missing end
	if S.IsOpen() then S.Paint() end
end
function C.Stale(book)
	for _, v in ipairs(book.cart) do
		local r = book.byID[v.id]
		if not r or r.pending or not r.detail or B.Stale(book, r) then return true end
	end
	return false
end

local function sync(book)
	if book.demo or not B.Valid(book) or book.saving or book.ordering or book.refreshing then return end
	if C.Stale(book) then return end
	local signature = encode(book.cart)
	if book.synced == signature then return end
	local pending = { signature = signature }
	book.saving, book.cartError = pending, nil
	local function timeout()
		if book.saving ~= pending then return end
		book.saving = nil
		book.cartError = L["Saved locally. Refresh to retry with the seller."]
		B.Refresh()
	end
	local function send()
		if book.saving ~= pending or not B.Valid(book) then return timeout() end
		local text = "C1;" .. book.token .. ";" .. book.rev .. ";" .. signature
		local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
		book.editAt = clock() + 0.25
		local ok, result = pcall(fn, S.PREFIX, text, "WHISPER", book.sender)
		if not ok or not (result == nil or result == true or result == 0) then timeout()
		else after(5, timeout) end
	end
	local wait = (book.editAt or 0) - clock()
	if wait > 0 then after(wait, send) else send() end
end

local function changed(book)
	book.cartError, book.receipt = nil, nil
	save(book)
	sync(book)
	B.Refresh()
end

function C.Add(book, row, choice)
	if not B.Valid(book) or book.ordering or book.refreshing or not row or book.byID[row.id] ~= row
		or not row.detail or row.pending or B.Stale(book, row) or C.Count(book) >= C.LIMIT then return false end
	local v = get(book.cart, row.id)
	if not v then
		v = { id = row.id, n = 0 }
		book.cart[#book.cart + 1] = v
	end
	v.n, v.role = v.n + 1, #row.detail.quotes == 2 and (choice == 2 and "s" or "c") or "d"
	setDetail(v, row)
	changed(book)
	return true
end
function C.Adjust(book, v, delta)
	if book.ordering or book.refreshing or not B.Valid(book) then return end
	local found, i = get(book.cart, v.id)
	if found ~= v then return end
	if delta > 0 and C.Count(book) >= C.LIMIT then return end
	v.n = v.n + delta
	if v.n < 1 then table.remove(book.cart, i) end
	changed(book)
end
function C.Clear(book)
	if book.ordering or book.refreshing or not B.Valid(book) then return end
	book.cart = {}
	changed(book)
end

-- Refresh a whole cart sequentially so one click cannot flood the enchanter or lose a price
-- to the book's rapid-selection throttle. Nothing here can send a visible whisper.
local function nextPrice(book, job)
	if job ~= book.refreshing then return end
	job.index = job.index + 1
	local v = book.cart[job.index]
	if not v then
		book.refreshing = nil
		save(book)
		sync(book)
		B.Refresh()
		return
	end
	local row = book.byID[v.id]
	if not B.Valid(book) or not row then
		book.refreshing, book.cartError = nil, L["This enchant is no longer available."]
		B.Refresh()
		return
	end
	job.row = row
	B.Request(book, row, true)
end
function C.Refresh(book)
	if not B.Valid(book) or book.demo or book.refreshing or book.saving or book.ordering then return end
	book.cartError, book.synced, book.refreshing = nil, nil, { index = 0 }
	nextPrice(book, book.refreshing)
	B.Refresh()
end
function C.Detail(book, row)
	if not book.cart then return end
	local v = get(book.cart, row.id)
	if not v then return end
	if row.detail then
		setDetail(v, row)
		book.synced = nil
	end
	local job = book.refreshing
	if job and job.row == row then
		if not row.detail then
			book.refreshing, book.cartError = nil, row.error
			return
		end
		after(0.4, function() nextPrice(book, job) end)
	elseif row.detail and B.Valid(book) then
		save(book)
		sync(book)
	end
end

local function parse(book, raw)
	local rows, seen, n = {}, {}, 0
	if raw == "" then return rows end
	for part in (raw .. ","):gmatch("([^,]*),") do
		local id, qty, role = part:match("^(%d+):(%d+):([csd])$")
		id, qty = tonumber(id), tonumber(qty)
		if not id or not qty or qty < 1 or qty + n > C.LIMIT or not book.ids[id] or seen[id] then return end
		seen[id], n = true, n + qty
		rows[#rows + 1] = { id = id, n = qty, role = role }
	end
	return rows
end

function C.Receive(text, sender)
	local source = text:match(";([cs])$")
	local payload = source and text:sub(1, -3) or text
	local token, rev, state, data = payload:match("^K1;(%d+);(%d+);([a-z]+);([%d:,csd]*)$")
	if not token or #rev > 9 then return end
	local book
	for _, b in ipairs(B.recent) do
		if b.key == sender:lower() and b.token == token and B.Valid(b) then book = b break end
	end
	rev = tonumber(rev)
	if not book or rev < (book.rev or 0) then return end
	local rows = parse(book, data)
	if not rows then return end
	if not book.cart then
		-- A buyer can finish by whisper before ever clicking the book. Keep only the newest
		-- state so opening the link later cannot resurrect an already submitted order.
		if (state == "updated" or (state == "ordered" and data == "")) and rev > (book.pendingRev or 0) then
			book.pendingCart, book.pendingRev = text, rev
		end
		return
	end
	if state == "saved" then
		if not book.saving or book.saving.signature ~= data or rev <= book.rev then return end
		book.saving, book.rev, book.synced, book.cartError = nil, rev, data, nil
		if encode(book.cart) ~= data then sync(book)
		elseif source then
			local changed = false
			for _, v in ipairs(book.cart) do
				if v.role == "d" and v.default ~= source then
					v.default, changed = source, true
					setDetail(v, book.byID[v.id])
				end
			end
			if changed then save(book) end
		end
	elseif state == "updated" or state == "changed" then
		if rev <= book.rev then return end
		for _, v in ipairs(rows) do
			local old = get(book.cart, v.id)
			if old then v.items, v.quote = old.items, old.quote end
			v.default = source
			setDetail(v, book.byID[v.id])
		end
		book.saving, book.refreshing, book.ordering = nil, nil, nil
		book.cart, book.rev, book.synced = rows, rev, data
		book.receipt, book.cartError = nil, nil
		save(book)
	elseif state == "ordered" then
		if rev <= book.rev or data ~= "" then return end
		if #book.cart == 0 then
			book.rev, book.synced = rev, ""
			return
		end
		save(book, true)
		book.cart, book.ordering, book.saving, book.refreshing = {}, nil, nil, nil
		book.synced, book.rev, book.receipt, book.cartError = "", rev, book.list, nil
	elseif state == "unavailable" or state == "prices" or state == "stock" then
		book.saving, book.ordering, book.synced, book.rev = nil, nil, nil, rev
		book.cartError = state == "prices" and L["Offer changed. Refresh the cart."] or
			(state == "stock" and L["The seller needs more materials."] or L["This enchant is no longer available."])
	else return end
	B.Refresh()
end

function C.Ready(book)
	return not book.demo and B.Valid(book) and #book.cart > 0 and not book.refreshing and not book.ordering
		and not book.saving and not book.cartError and book.synced == encode(book.cart) and not C.Stale(book)
end
function C.Checkout(book)
	if not C.Ready(book) then return false end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	local pending = {}
	book.ordering = pending
	local ok, result = pcall(send, L["!checkout"], "WHISPER", nil, book.sender)
	if not ok or not (result == nil or result == true or result == 0) then
		book.ordering, book.cartError = nil, L["Could not send. Whisper the seller directly."]
		B.Refresh()
		return false
	end
	after(8, function()
		if book.ordering ~= pending then return end
		book.ordering, book.synced = nil, nil
		book.cartError = L["No confirmation. Check with the seller before retrying."]
		B.Refresh()
	end)
	B.Refresh()
	return true
end
