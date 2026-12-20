-- The word index (BFF/Core/Text.lua) must answer exactly as a plain search per entry does. Every word list the
-- reader uses while it reads a few thousand lines is checked against every one of those lines, both ways.
-- Run from the project folder:  lua5.1 tests/same.lua
local function load(path, name, ns) assert(loadfile(path))(name, ns) end
local core, mage, E, X = {}, {}, {}, {}
for _, f in ipairs({ "NS", "Text" }) do load("BFF/Core/" .. f .. ".lua", "BFF", core) end
local T = core.Text
-- the plain way
local function plainAny(t, list)
	for i = 1, #list do
		if t:find(" " .. list[i] .. " ", 1, true) then return list[i] end
	end
	return nil
end
local function plainEarliest(t, list)
	local best, bestI
	for i = 1, #list do
		local p = t:find(" " .. list[i] .. " ", 1, true)
		if p and (not best or p < best) then best, bestI = p, i end
	end
	if best then return best, list[bestI], bestI end
	return nil
end
-- every list and every text the reader hands over is noted
local lists, texts, seenList, seenText = {}, {}, {}, {}
local hasAny, earliest = T.hasAny, T.earliest
local function note(t, list)
	if not seenList[list] then seenList[list] = true lists[#lists + 1] = list end
	if not seenText[t] then seenText[t] = true texts[#texts + 1] = t end
end
T.hasAny = function(t, list) note(t, list) return hasAny(t, list) end
T.earliest = function(t, list) note(t, list) return earliest(t, list) end
load("BFF/Core/Parser.lua", "BFF", core)
load("BFF/Locales/Words.lua", "BFF", core)
load("BFF/Core/Pricing.lua", "BFF", core)
for _, f in ipairs({ "Data", "Words", "Availability" }) do load("BFF_Mage/" .. f .. ".lua", "BFF_Mage", mage) end
for _, f in ipairs({ "Data", "Words" }) do load("BFF_Enchanting/" .. f .. ".lua", "BFF_Enchanting", E) end
for _, f in ipairs({ "Data", "Words" }) do load("BFF_Professions/" .. f .. ".lua", "BFF_Professions", X) end
local P = core.Parser

-- the lines: every text written in the other tests, and every enchant of the game asked a few ways
local lines, seen = {}, {}
local function add(l) if #l >= 1 and #l <= 400 and not seen[l] then seen[l] = true lines[#lines + 1] = l end end
for _, f in ipairs({ "enchanting", "radar", "customers", "run", "smoke", "professions", "magesupply" }) do
	local fh = assert(io.open("tests/" .. f .. ".lua"))
	local src = fh:read("*a")
	fh:close()
	for str in src:gmatch('"([^"\n]*)"') do add((str:gsub("\\(.)", "%1"))) end
end
local names = {}
for i, c in ipairs(E.CATALOG) do
	names[#names + 1] = c.name
	local part = (c.name:match(" %- (.+)$") or c.name):lower()
	add(c.name) add("LF enchanter " .. part .. " " .. c.slot .. " my mats") add("can you do " .. part .. " on my " .. c.slot .. "?")
	add("WTB port " .. ({ "sw", "if", "darn", "stomwind" })[i % 4 + 1] .. " and 2 stacks water, " .. part:sub(1, -2))
end
local book = E.recipes(names)
for _, l in ipairs(lines) do
	P.parse(l, { enchants = book, profBook = {}, profServices = { tailoring = true }, here = "SW" })
	P.parse(l, { direct = true, enchants = book, profBook = {}, profServices = { tailoring = true } })
	P.parse(l, { direct = true, known = true, hasLead = true, enchants = book })
end
-- a few texts no chat line gives: an entry at the very start or end, doubled, with nothing around it
for _, t in ipairs({ "", " ", "sw", " sw", "sw ", " sw sw ", "  sw  ", " all res all res ", " a\tsw ", " grand crusader crusader ", " 2 handed 2 handed " }) do
	if not seenText[t] then seenText[t] = true texts[#texts + 1] = t end
end
lists[#lists + 1] = { "sw", "", " sw", "all res", "res all", "grand crusader", "crusader", "2 handed", "sw sw" } -- with entries that are no plain words

local checks, wrong = 0, 0
local function same(what, t, a1, a2, a3, b1, b2, b3)
	checks = checks + 1
	if a1 ~= b1 or a2 ~= b2 or a3 ~= b3 then
		wrong = wrong + 1
		if wrong <= 10 then print(("DIFFERENT %s in %q: plain %s %s, indexed %s %s"):format(what, t, tostring(a1), tostring(a2), tostring(b1), tostring(b2))) end
	end
end
for _, list in ipairs(lists) do
	for _, t in ipairs(texts) do
		same("hasAny", t, plainAny(t, list), nil, nil, hasAny(t, list), nil, nil)
		local a1, a2, a3 = plainEarliest(t, list)
		local b1, b2, b3 = earliest(t, list)
		same("earliest", t, a1, a2, a3, b1, b2, b3)
	end
end
-- a list that grows is indexed again
local grows = { "alpha" }
same("before it grows", " beta ", nil, nil, nil, hasAny(" beta ", grows), nil, nil)
grows[#grows + 1] = "beta"
same("after it grew", " beta ", "beta", nil, nil, hasAny(" beta ", grows), nil, nil)

-- Recycled storage must not leak a previous position or mutate scans
-- another module has retained. Include non-adjacent and repeated matches.
local exposed = T.scan(" a retained scan ")
local rules = { "late hit", "early" }
for i = 1, 200 do
	local t = " early " .. i .. (i % 2 == 0 and " late hit " or " ")
	same("priority after reuse", t, plainAny(t, rules), nil, nil, hasAny(t, rules), nil, nil)
	local short = " late " .. i .. " "
	same("incomplete phrase", short, nil, nil, nil, hasAny(short, rules), nil, nil)
end
same("retained scan", "", "a retained scan", 4, 3, table.concat(exposed.tok, " "), exposed.pos[2], exposed.n)
-- Vary the budget and lengths across calls sharing the three edit rows.
for _, c in ipairs({
	{ "stomrwind", "stormwind", 2, 1 }, { "ab", "ba", 0, 1 },
	{ "strength", "strenth", 1, 1 }, { "", "abc", 2, 3 },
	{ "ab", "", 2, 2 }, { "ab", "ba", 1, 1 }, { "abcde", "badce", 2, 2 },
	{ "fiery", "ferry", 1, 2 }, { "aaa", "aaa", 0, 0 },
}) do
	same("bounded edit distance", c[1], c[4], nil, nil, T.distance(c[1], c[2], c[3]), nil, nil)
end

print(("same ok: %d lists, %d texts, %d checks, DIFFERENT %d"):format(#lists, #texts, checks, wrong))
if wrong > 0 then os.exit(1) end
