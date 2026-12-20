-- Text rules shared by every parser. Pure Lua.
local ADDON, ns = ...
local T = {}
ns.Text = T

-- Accented Latin letters written without the accent, so "Forgefer" and "forgefér", "l'eau" and "l eau" read alike
-- and the word lists can be written in plain a-z. Explicit bytes, never %w or :lower() on them: both follow the
-- machine's locale.
local FOLD = {}
local function fold(lead, from, to, letter)
	for b = from, to do FOLD[string.char(lead, b)] = letter end
end
fold(195, 128, 133, "a") fold(195, 160, 165, "a")
fold(195, 135, 135, "c") fold(195, 167, 167, "c")
fold(195, 136, 139, "e") fold(195, 168, 171, "e")
fold(195, 140, 143, "i") fold(195, 172, 175, "i")
fold(195, 145, 145, "n") fold(195, 177, 177, "n")
fold(195, 146, 150, "o") fold(195, 178, 182, "o")
fold(195, 153, 156, "u") fold(195, 185, 188, "u")
fold(195, 191, 191, "y")
FOLD["\197\146"], FOLD["\197\147"] = "oe", "oe"

-- Lower case, colour codes and links reduced to their text, accents folded, everything but a-z and 0-9 turned into
-- one space, padded with a space at both ends so a whole word is found with a plain search for " word ".
-- One chat line is normalized by several readers (the parser, the market watch, where-they-are, each module): the
-- last texts are kept, so it is worked out once.
local NORM, OLD, normed = {}, {}, 0
function T.normalize(message)
	local t = type(message) == "string" and message or tostring(message or "")
	local done = NORM[t] or OLD[t]
	if done then return done end
	local key = t
	if t:find("|", 1, true) then
		t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
	end
	if t:find("[\195\197]") then t = t:gsub("[\195\197][\128-\191]", FOLD) end
	t = (" " .. t:lower() .. " "):gsub("[^a-z0-9]+", " ")
	-- two halves, so the line being read is still there after a long line's words went through
	if normed >= 64 then OLD, NORM, normed = NORM, {}, 0 end
	NORM[key], normed = t, normed + 1
	return t
end

-- How far two words are apart: letters added, dropped or changed, two neighbours swapped counting once.
-- Anything above max comes back as max + 1.
-- Only cells within max of the diagonal can affect the bounded answer.
-- Three rows cover adjacent swaps. No callbacks run during the comparison.
local rowA, rowB, rowC = {}, {}, {}
function T.distance(a, b, max)
	if a == b then return 0 end
	local la, lb, over = #a, #b, max + 1
	if math.abs(la - lb) > max then return over end
	if lb == 0 then return la end
	local prev2, prev, cur = rowA, rowB, rowC
	for j = 0, math.min(lb, max + 1) do prev[j] = j end
	local last
	for i = 1, la do
		local lo, hi = math.max(1, i - max), math.min(lb, i + max)
		local ca, best = a:byte(i), over
		cur[lo - 1], cur[hi + 1] = lo == 1 and i or over, over
		for j = lo, hi do
			local cb = b:byte(j)
			local v = prev[j - 1] + (ca == cb and 0 or 1)
			if prev[j] + 1 < v then v = prev[j] + 1 end
			if cur[j - 1] + 1 < v then v = cur[j - 1] + 1 end
			if i > 1 and j > 1 and last == cb and ca == b:byte(j - 1) and prev2[j - 2] + 1 < v then
				v = prev2[j - 2] + 1
			end
			cur[j] = v
			if v < best then best = v end
		end
		if best > max then return over end
		prev2, prev, cur, last = prev, cur, prev2, ca
	end
	return math.min(prev[lb], over)
end

function T.hasWord(t, word)
	return t:find(" " .. word .. " ", 1, true) ~= nil
end

-- ---- Word lists, indexed. A line is cut into its words once, and each word is looked up in the list's index (by the
-- first word of every entry), in place of searching the line once per entry. The answers are the very same as a
-- search per entry gives: tests/same.lua reads thousands of lines both ways.
-- The words of a text with their places; kept for the last texts read (one chat line is looked at many times).
-- Recycle private scratch space as short chat lines expire. A scan handed
-- to another module can outlive the cache and must never be overwritten.
local SCAN, slots, cursor = {}, {}, 0
local function scan(t)
	local s = SCAN[t]
	if s then return s end
	cursor = cursor % 64 + 1
	s = slots[cursor]
	if s then SCAN[s.text] = nil end
	if not s or s.shared or s.n > 64 then
		s = { pos = {}, tok = {}, n = 0, hit = {} }
		slots[cursor] = s
	end
	local tok, pos, n = s.tok, s.pos, 0
	for a, w in t:gmatch("()(%S+)") do n = n + 1 pos[n], tok[n] = a, w end
	for i = n + 1, s.n do tok[i], pos[i] = nil, nil end
	s.text, s.n, s.stamp = t, n, nil
	SCAN[t] = s
	return s
end
function T.scan(t)
	local s = scan(t)
	s.shared = true
	return s
end
-- The index of a list: by[first word] = its entries in the order of the list, each { i = place in the list, word = ,
-- pad = " word ", len = , one = it is a single word }. Built once per list, again when the list has grown.
-- odd: entries that are no plain words (empty, a space in front): those are searched the plain way.
local INDEX = setmetatable({}, { __mode = "k" })
-- Which lists can be in a line at all: STARTS[word] = the indexes that have an entry starting with it. A line's
-- words are looked up once (marks, below), and every list none of them starts is answered without a search.
-- STAMP counts the indexes built, so a line read before a list was indexed is marked again.
-- Should lists ever be made anew for every line, this would only grow: past LISTS_MAX it is switched off.
local STARTS, STAMP, LISTS_MAX = {}, 0, 400
local function index(list)
	local idx = INDEX[list]
	local n = #list
	if idx and idx.n == n then return idx end
	idx = { n = n, by = {} }
	for i = 1, n do
		local word = list[i]
		local first = type(word) == "string" and word:match("^(%S+)") or nil
		if first then
			local c = idx.by[first]
			if not c then c = {} idx.by[first] = c end
			c[#c + 1] = { i = i, word = word, pad = " " .. word .. " ", len = #word, one = first == word }
		else
			idx.odd = idx.odd or {}
			idx.odd[#idx.odd + 1] = i
		end
	end
	INDEX[list] = idx
	STAMP = STAMP + 1
	if STARTS then
		if STAMP > LISTS_MAX then
			STARTS = nil
		else
			for word in pairs(idx.by) do
				local l = STARTS[word]
				if not l then l = {} STARTS[word] = l end
				l[#l + 1] = idx
			end
		end
	end
	return idx
end
T.index = index
function T.Lists() return STAMP, STARTS ~= nil end -- how many lists were indexed, and is the short way on
-- The indexes that one of the line's words starts an entry of: s.hit[idx] is the only candidate position, or zero for several.
local function marks(s)
	local hit, tok = s.hit, s.tok
	for idx in pairs(hit) do hit[idx] = nil end
	for k = 1, s.n do
		local l = STARTS[tok[k]]
		if l then
			for j = 1, #l do hit[l[j]] = hit[l[j]] and 0 or k end
		end
	end
	s.stamp = STAMP
	return hit
end
-- Is the entry e in t at the word that starts at a?
local function at(t, a, e)
	if e.one then return t:byte(a - 1) == 32 and t:byte(a + e.len) == 32 end
	return t:sub(a - 1, a + e.len) == e.pad
end
T.at = at

-- The first entry of `list` found in t as whole words: its place in the list, or nil.
function T.first(t, list)
	local idx = INDEX[list]
	if not idx or idx.n ~= #list then idx = index(list) end
	local s = SCAN[t] or scan(t)
	local best
	-- none of the line's words starts an entry of this list: nothing to look for
	local may = 0
	if STARTS then
		local hit = s.stamp == STAMP and s.hit or marks(s)
		may = hit[idx]
		if not may and not idx.odd then return nil end
	end
	if may then
		local by, pos, tok = idx.by, s.pos, s.tok
		for k = may > 0 and may or 1, may > 0 and may or s.n do
			local c = by[tok[k]]
			if c then
				local a = pos[k]
				for j = 1, #c do
					local e = c[j]
					if best and e.i >= best then break end
					if at(t, a, e) then best = e.i break end
				end
			end
		end
	end
	if idx.odd then
		for _, i in ipairs(idx.odd) do
			if best and i >= best then break end
			if t:find(" " .. list[i] .. " ", 1, true) then best = i break end
		end
	end
	return best
end
local first = T.first
-- The first entry of `list` found in t as whole words, or nil.
function T.hasAny(t, list)
	local i = first(t, list)
	return i and list[i] or nil
end
-- The entry of `list` that stands first in t: where (the space before it), the entry, its place in the list.
-- At the same place the entry listed first.
function T.earliest(t, list)
	local idx = INDEX[list]
	if not idx or idx.n ~= #list then idx = index(list) end
	if idx.odd then
		local best, bestI
		for i = 1, #list do
			local p = t:find(" " .. list[i] .. " ", 1, true)
			if p and (not best or p < best) then best, bestI = p, i end
		end
		if best then return best, list[bestI], bestI end
		return nil
	end
	local s = SCAN[t] or scan(t)
	local by, pos, tok = idx.by, s.pos, s.tok
	for k = 1, s.n do
		local c = by[tok[k]]
		if c then
			local a = pos[k]
			for j = 1, #c do
				local e = c[j]
				if at(t, a, e) then return a - 1, e.word, e.i end
			end
		end
	end
	return nil
end

function T.wordCount(t)
	local s = SCAN[t]
	if s then return s.n end
	return select(2, t:gsub("%S+", ""))
end

-- ---------------------------------------------------------------------------------------------
-- Any alphabet. The user's own trigger and ignore words may be Cyrillic, Greek, accented: they are compared on the
-- text as typed, lower-cased by hand (string.lower only knows a-z).
local LOWER = {}
for b = 128, 158 do if b ~= 151 then LOWER["\195" .. string.char(b)] = "\195" .. string.char(b + 32) end end -- À-Þ
for b = 144, 159 do LOWER["\208" .. string.char(b)] = "\208" .. string.char(b + 32) end -- А-П
for b = 160, 175 do LOWER["\208" .. string.char(b)] = "\209" .. string.char(b - 32) end -- Р-Я
for b = 128, 143 do LOWER["\208" .. string.char(b)] = "\209" .. string.char(b + 16) end -- Ѐ-Џ
for b = 145, 159 do LOWER["\206" .. string.char(b)] = "\206" .. string.char(b + 32) end -- Α-Ο
for b = 160, 169 do if b ~= 162 then LOWER["\206" .. string.char(b)] = "\207" .. string.char(b - 32) end end -- Π-Ω
function T.lower(s)
	s = tostring(s or ""):gsub("%u", string.lower)
	return (s:gsub("[\195\206\208][\128-\191]", LOWER))
end
-- The line as typed: colour codes gone, links reduced to their text, lower case in any alphabet.
function T.raw(message)
	local t = tostring(message or "")
	t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
	return T.lower(t)
end
local function letter(byte) -- part of a word: a-z, 0-9 or any byte of a multi-byte character
	return byte ~= nil and (byte >= 128 or (byte >= 48 and byte <= 57) or (byte >= 97 and byte <= 122)
		or (byte >= 65 and byte <= 90))
end
-- Is `word` (already T.lower'ed) in `raw` (from T.raw) as a whole word?
function T.hasRaw(raw, word)
	if word == "" then return false end
	local from = 1
	while true do
		local a, b = raw:find(word, from, true)
		if not a then return false end
		if not letter(raw:byte(a - 1)) and not letter(raw:byte(b + 1)) then return true end
		from = a + 1
	end
end

-- ---------------------------------------------------------------------------------------------
-- Long lines. The game refuses a chat line over 255 bytes and one with half a link in it.
T.MAX_CHAT = 255

-- The byte length of the whole character that starts at position i.
local function charLen(s, i)
	local b = s:byte(i)
	if not b or b < 192 then return 1 end
	local n = b >= 240 and 4 or b >= 224 and 3 or 2
	for k = 1, n - 1 do
		local c = s:byte(i + k)
		if not c or c < 128 or c > 191 then return 1 end
	end
	return n
end
-- Cuts plain text (no codes) into pieces of at most `max` bytes without cutting a character.
local function hardCut(s, max, out)
	local i, start, n = 1, 1, #s
	while i <= n do
		local len = charLen(s, i)
		if i + len - start > max then
			out[#out + 1] = s:sub(start, i - 1)
			start = i
		end
		i = i + len
	end
	if start <= n then out[#out + 1] = s:sub(start) end
end

-- The pieces of a line that must stay whole: a link (with the colour around it), a coloured span, a word.
-- Returns a list of { text = , code = true when it holds a link or a colour }.
function T.atoms(text)
	local atoms, i, n = {}, 1, #text
	local cur, code = {}, false
	local function flush()
		if #cur > 0 then atoms[#atoms + 1] = { text = table.concat(cur), code = code } end
		cur, code = {}, false
	end
	while i <= n do
		local c = text:sub(i, i)
		if c == " " then
			flush()
			i = i + 1
		elseif c == "|" then
			local two = text:sub(i, i + 1)
			local stop
			if two == "|c" then
				-- |cAARRGGBB ... |r : one piece, whatever is inside (a link, several words)
				local _, e = text:find("|r", i + 10, true)
				stop = e
			elseif two == "|H" then
				local _, e = text:find("|h.-|h", i + 2)
				stop = e
			elseif two == "|T" then
				local _, e = text:find("|t", i + 2, true)
				stop = e
			end
			if stop then
				cur[#cur + 1] = text:sub(i, stop)
				code = true
				i = stop + 1
			else
				cur[#cur + 1] = two
				i = i + 2
			end
		else
			local len = charLen(text, i)
			cur[#cur + 1] = text:sub(i, i + len - 1)
			i = i + len
		end
	end
	flush()
	return atoms
end

-- A line as several lines of at most `max` bytes (255), cut between words, never inside a link, a colour code or
-- a multi-byte character. A single link longer than the limit is reduced to its text.
function T.split(text, max)
	text = tostring(text or "")
	max = max or T.MAX_CHAT
	if #text <= max then return { text } end
	local out, line = {}, ""
	local function push(piece)
		if line == "" then line = piece
		elseif #line + 1 + #piece <= max then line = line .. " " .. piece
		else
			out[#out + 1] = line
			line = piece
		end
	end
	for _, a in ipairs(T.atoms(text)) do
		if #a.text <= max then
			push(a.text)
		else
			-- too long to stay whole: say it as plain words
			local plain = a.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", "")
			for word in plain:gmatch("%S+") do
				if #word <= max then push(word)
				else
					local cut = {}
					hardCut(word, max, cut)
					for _, c in ipairs(cut) do push(c) end
				end
			end
		end
	end
	if line ~= "" then out[#out + 1] = line end
	return out
end
