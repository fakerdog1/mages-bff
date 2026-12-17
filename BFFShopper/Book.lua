-- Private enchanting books. Recipe selection and cart review request details privately.
-- Only Order now and Checkout send visible whispers. The buyer's addon composes both locally.
local ADDON, S = ...
local L = S.L
local B = { recent = {} }
S.Book = B
local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
local catalog, serial = {}, 0
for _, data in ipairs(S.BookData) do catalog[data[1]] = data end
local function clock() return GetTime and GetTime() or time() end
local LIFE, PRICE_LIFE, ORDER_GAP = 900, 60, 5
local function after(delay, fn)
	if C_Timer and C_Timer.After then C_Timer.After(delay, fn) end
end
local function fr() return GetLocale and GetLocale() == "frFR" end
local function say(text)
	if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff40e659Shopper's BFF|r  " .. text) end
end

-- Six offers per printable character. No material lists or prices need to travel with the book.
local function decode(text)
	local token, flags, extra, stats = text:match("^E1;(%d+);([%w_%-]+);([%d,]*)(.*)$")
	if not token or #token > 12 or #flags ~= math.ceil(#S.BookData / 6) then return end
	local ids = {}
	for i = 1, #flags do
		local code = alphabet:find(flags:sub(i, i), 1, true)
		if not code then return end
		for j = 0, 5 do
			if math.floor((code - 1) / 2 ^ j) % 2 == 1 then
				local data = S.BookData[(i - 1) * 6 + j + 1]
				if not data then return end
				ids[data[1]] = true
			end
		end
	end
	if extra ~= "" then
		for raw in (extra .. ","):gmatch("([^,]*),") do
			local id = tonumber(raw)
			if not id or #raw > 8 or id < 1 or ids[id] or catalog[id] then return end
			ids[id] = true
		end
	end
	-- A seller's scan can refine a numeric value. Only accept numbers for spells in this book.
	if stats ~= "" then
		if stats:sub(1, 1) ~= ";" then return end
		for pair in (stats:sub(2) .. ","):gmatch("([^,]*),") do
			local id, value, percent = pair:match("^(%d+):(%d+)(p?)$")
			id = tonumber(id)
			if not id or ids[id] ~= true or #value > 3 or tonumber(value) < 1 then return end
			ids[id] = "+" .. value .. (percent == "p" and "%" or "")
		end
	end
	if next(ids) then return token, ids end
end

local function find(handle)
	for _, b in ipairs(B.recent) do if b.handle == handle then return b end end
end
function B.Valid(book)
	return book and (book.demo or (book.expires > clock() and find(book.handle) == book))
end
function B.Stale(book, row)
	return row and row.detail and not book.demo and clock() - row.detail.at >= PRICE_LIFE
end
function B.Sent(row)
	return row and row.sent and clock() - row.sent < ORDER_GAP
end

function B.Open(handle)
	local book = B.recent[1]
	if handle then book = find(handle) end
	if not book then say(L["Ask an enchanter for a book or whisper !ench."]) return end
	if not B.Valid(book) then say(L["Book expired. Ask for a new copy."]) return end
	B.Show(book)
end

function B.Register()
	if not (EventRegistry and EventRegistry.RegisterCallback) then return end
	EventRegistry:RegisterCallback("SetItemRef", function(_, link)
		if S.Secret(link) or type(link) ~= "string" then return end
		local handle = link:match("^addon:BFFShopper:book:(%d+)$")
		if handle then B.Open(tonumber(handle)) end
	end, B)
	B.links = true
end

local function arrived(text, sender)
	local token, ids = decode(text)
	if not token then return end
	local now, key, replace = clock(), sender:lower(), nil
	for i = #B.recent, 1, -1 do
		local old = B.recent[i]
		if old.key == key then
			if old.token == token then return end
			-- Double sends replace the seller's session. Keep the original link working.
			if now - old.at < 1 then replace = old.handle end
			table.remove(B.recent, i)
		elseif old.expires <= now then table.remove(B.recent, i) end
	end
	serial = serial + 1
	local book = { handle = replace or serial, key = key, sender = sender, token = token, ids = ids, at = now, expires = now + LIFE }
	table.insert(B.recent, 1, book)
	if #B.recent > 5 then table.remove(B.recent) end
	-- A local link can only open an existing book. It contains neither a chat target nor a spell.
	local title = L["Browse enchants"]
	if B.links then title = "|cff71d5ff|Haddon:BFFShopper:book:" .. serial .. "|h[" .. title .. "]|h|r" end
	if not replace then say(sender .. "   " .. title .. "   |cffaaaaaa/shopper book|r") end
	after(LIFE + 0.1, B.Refresh)
	B.Refresh()
end

local function spell(fn, id)
	if type(fn) ~= "function" then return end
	local ok, value = pcall(fn, id)
	if ok and not S.Secret(value) and type(value) == "string" and value ~= "" then return value end
end

local accents = { ["à"]="a", ["â"]="a", ["ç"]="c", ["é"]="e", ["è"]="e", ["ê"]="e", ["ë"]="e",
	["î"]="i", ["ï"]="i", ["ô"]="o", ["ù"]="u", ["û"]="u", ["ü"]="u", ["É"]="e", ["À"]="a" }
local function words(text)
	return (text:lower():gsub("\195[\128-\191]", accents):gsub("[^a-z0-9]", " "):gsub(" +", " "))
end
local function prepare(book)
	book.all, book.byID, book.counts = {}, {}, {}
	for id, stat in pairs(book.ids) do
		local d = catalog[id]
		local slot = d and d[2] or 0
		local name = spell(C_Spell and C_Spell.GetSpellName, id) or spell(GetSpellInfo, id)
		local effect = d and d[fr() and 5 or 4] or ""
		local both = d and table.concat(d, " ", 3, 5) .. " " .. table.concat(S.BookSlots[slot], " ") or ""
		if type(stat) == "string" then
			effect = stat .. " " .. effect:gsub("^%+%d+%%? ", "")
			both = both:gsub("%+%d+%%? ", "")
		end
		if not name and d then name = fr() and (S.BookSlots[slot][2] .. " - " .. effect) or d[3] end
		local row = { id = id, slot = slot, name = name or ("#" .. id), effect = effect, fallback = d and d[3] or name }
		row.search = " " .. words(row.name .. " " .. effect .. " " .. both) .. " "
		if row.search:find(" spell power ", 1, true) then row.search = row.search .. "sp " end
		if slot == 4 then row.search = row.search .. "bracers wrist " end
		if slot == 9 then row.search = row.search .. "offhand " end
		book.byID[id], book.all[#book.all + 1] = row, row
		book.counts[slot] = (book.counts[slot] or 0) + 1
	end
	table.sort(book.all, function(a, b)
		if a.slot ~= b.slot then return a.slot < b.slot end
		if a.name ~= b.name then return a.name < b.name end
		return a.id < b.id
	end)
end

local searchWords = { agy = "agility", clok = "cloak" }
function B.Search(book, text, slot)
	if not book.all then prepare(book) end
	local terms, out = {}, {}
	for part in words(text or ""):gmatch("%S+") do
		terms[#terms + 1] = searchWords[part] or (part:match("^%d+$") and (" " .. part .. " ") or part)
	end
	for _, r in ipairs(book.all) do
		local match = not slot or slot == r.slot
		for _, t in ipairs(terms) do
			if not match or not r.search:find(t, 1, true) then match = false break end
		end
		if match then out[#out + 1] = r end
	end
	return out
end

local modes = { free = true, tips = true, fixed = true, fixed_tip = true, mats_tip = true, mats_fee = true, own_mats = true }
local function detail(prices, items)
	local quotes, reagents, seen = {}, {}, {}
	for pair in (prices .. ","):gmatch("([^,]*),") do
		local mode, amount = pair:match("^([a-z_]+):(%d+)$")
		if not modes[mode] or #amount > 12 or #quotes >= 2 then return end
		quotes[#quotes + 1] = { mode = mode, amount = tonumber(amount) }
	end
	if #quotes == 0 then return end
	if #quotes == 2 and not ((quotes[1].mode == "mats_fee" or quotes[1].mode == "mats_tip") and quotes[2].mode == "fixed") then return end
	if items ~= "" then
		for pair in (items .. ","):gmatch("([^,]*),") do
			local id, count = pair:match("^(%d+):(%d+)$")
			if not id or #id > 8 or #count > 3 or #reagents >= 12 then return end
			id, count = tonumber(id), tonumber(count)
			if id == 0 or count == 0 or seen[id] then return end
			seen[id] = true
			reagents[#reagents + 1] = { id = id, count = count }
		end
	end
	return { quotes = quotes, items = reagents, at = clock() }
end

function B.Receive(text, sender, channel)
	if S.Secret(channel) or channel ~= "WHISPER" or type(text) ~= "string" or #text > 255 then return end
	if #sender > 100 or sender == "" or sender:find("[|%c]") then return end
	if text:sub(1, 3) == "E1;" then return arrived(text, sender) end
	if text:sub(1, 3) == "K1;" and S.Cart then return S.Cart.Receive(text, sender) end
	local token, id, prices, items = text:match("^R1;(%d+);(%d+);([a-z_:%d,]+);([%d:,]*)$")
	if not token then token, id = text:match("^X1;(%d+);(%d+)$") end
	if not token then return end
	for _, b in ipairs(B.recent) do
		if b.key == sender:lower() and b.token == token and B.Valid(b) then
			local row = b.byID and b.byID[tonumber(id)]
			if not row or not row.pending then return end
			if prices then
				local info = detail(prices, items)
				if not info then return end
				row.detail = info
				after(PRICE_LIFE + 0.1, B.Refresh)
			else row.error = L["This enchant is no longer available."] end
			row.pending = nil
			if S.Cart then S.Cart.Detail(b, row) end
			B.Refresh()
			return
		end
	end
end

function B.Request(book, row, refresh)
	if not B.Valid(book) or not row or book.byID[row.id] ~= row or row.pending then return end
	if book.demo or (not refresh and row.detail and not B.Stale(book, row)) then return end
	local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
	local pending = {}
	row.pending, row.detail, row.error = pending, nil, nil
	local function timeout()
		if row.pending ~= pending then return end
		row.pending, row.error = nil, L["No reply. Retry or ask the enchanter."]
		if S.Cart then S.Cart.Detail(book, row) end
		B.Refresh()
	end
	-- Coalesce rapid clicks so the last selection still gets a reply from a throttled seller.
	if book.waiting then book.waiting.pending = nil end
	book.waiting = row
	local function request()
		if row.pending ~= pending then return end
		book.waiting = nil
		if not B.Valid(book) then timeout() return end
		book.nextAt = clock() + 0.35
		local ok, result = pcall(send, S.PREFIX, "D1;" .. book.token .. ";" .. row.id, "WHISPER", book.sender)
		if not ok or not (result == nil or result == true or result == 0) then timeout()
		else after(5, timeout) end
	end
	local wait = (book.nextAt or 0) - clock()
	if wait > 0 and C_Timer and C_Timer.After then after(wait, request) else request() end
end

local function money(copper)
	local parts = {}
	local units = fr() and { "po", "pa", "pc" } or { "g", "s", "c" }
	for i, n in ipairs({ math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100 }) do
		if n > 0 or (i == 3 and #parts == 0) then parts[#parts + 1] = n .. units[i] end
	end
	return table.concat(parts, " ")
end
B.Money = money
function B.Price(q)
	local m, amount = q.mode, money(q.amount)
	if m == "free" then return L["Free"] end
	if m == "tips" then return L["Tips welcome"] end
	if m == "mats_tip" then return L["Your mats, tips welcome"] end
	if m == "mats_fee" then return L["Your mats + %s"]:format(amount) end
	if m == "own_mats" then return L["Material cost + %s"]:format(amount) end
	if m == "fixed_tip" then return L["%s + optional tip"]:format(amount) end
	return L["Seller's mats included, %s"]:format(amount)
end

function B.Order(book, row, choice)
	if not B.Valid(book) or book.demo or not row or book.byID[row.id] ~= row or not row.detail then return false end
	if B.Sent(row) or B.Stale(book, row) then return false end
	local link = spell(C_Spell and C_Spell.GetSpellLink, row.id) or spell(GetSpellLink, row.id)
	if link and tonumber(link:match("|Hspell:(%d+)") or link:match("|Henchant:(%d+)")) ~= row.id then link = nil end
	local name = link or row.fallback
	if not name then return false end
	local suffix = ""
	if #row.detail.quotes == 2 then suffix = choice == 2 and L[", your mats"] or L[", my mats"] end
	local text = L["I'd like %s%s please."]:format(name, suffix)
	if #text > 255 then return false end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	local ok, result = pcall(send, text, "WHISPER", nil, book.sender)
	if not ok or result == false then return false end
	row.sent = clock()
	after(ORDER_GAP + 0.1, B.Refresh)
	return true
end

-- On an enchanter, show the character's own scan. This stays outside the received books
-- and demo mode blocks both price requests and orders, even if a real book is open too.
local function ownBook()
	local seller = _G.BFF and _G.BFF.Enchanting
	if not (seller and seller.PreviewBook) then return end
	local payload, details, names = seller.PreviewBook()
	if not payload then return end
	local _, ids = decode(payload)
	if not ids then return end
	local book = { demo = true, sender = L["My book (preview)"], ids = ids }
	prepare(book)
	for _, row in ipairs(book.all) do
		local d = details[row.id]
		row.hidden, row.detail = d.hidden, detail(d.prices, d.items)
		if row.detail then
			for _, item in ipairs(row.detail.items) do item.name = names[item.id] end
		end
	end
	return book
end

function B.Test()
	local own = ownBook()
	if own then return B.Show(own) end
	-- Standalone shoppers and characters without a scan can still try a small sample.
	local sample = { [20034] = "14344:4,12811:2", [20023] = "16203:8", [13935] = "11175:1",
		[13890] = "11177:1,7909:1,11174:1", [20020] = "11176:6", [13898] = "11177:2,7078:1", [7779] = "10940:1,10938:2" }
	local book = { demo = true, sender = "Shopper's BFF (" .. L["test"] .. ")", ids = {}, sample = true }
	for id in pairs(sample) do book.ids[id] = true end
	book.ids[13890] = "+4%"
	prepare(book)
	for _, row in ipairs(book.all) do row.detail = detail("mats_tip:0,fixed:45000", sample[row.id]) end
	B.Show(book)
end
