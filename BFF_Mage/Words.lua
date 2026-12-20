-- What a request for a mage sounds like, English and French, and the matcher that reads it. Pure Lua.
-- The rules follow Portal Forever's parser (MIT, aktalaybilisim).
local ADDON, M = ...
local BFF = BFF
local T, P = BFF.Text, BFF.Parser

local PORT_WORDS = { "port", "ports", "portal", "portals", "porta", "prt", "tp", "teleport", "porting",
	-- typos seen in chat; "prot" is left out, it is a protection tank in group searches
	"protal", "protals", "portl", "portla", "potal", "potals", "poral", "porals", "portall", "pportal", "prtl",
	"portail", "portails", "portaille", "teleportation" }
local MAGE_WORDS = { "mage", "mages", "conjured", "conj", "magefood", "magewater", "mago" }
local WATER_WORDS = { "water", "waters", "watter", "wather", "drink", "drinks", "mana water", "eau", "eaux", "boisson",
	"boissons", "flotte" }
local FOOD_WORDS = { "food", "foods", "bread", "breads", "conjured food", "mage food", "magefood", "nourriture", "bouffe",
	"pain", "pains", "manger" }
local SUPPLY_ASK = { "wtb", "need", "needs", "buy", "buying", "lf", "any", "anyone", "someone", "pls", "plz", "please",
	"cherche", "recherche", "besoin", "achete", "svp", "stp", "qqn", "veux", "voudrais" }
-- Summons are a warlock's job, and "lock" is a warlock: not a request for a mage.
local NOT_MAGE = { "summon", "summons", "warlock", "lock", "invocation", "demoniste", "demo",
	"i can port", "can port you", "can port u", "i can do portals", "je peux tp" } -- another mage offering
-- The city after one of these is where the player stands, not where they want to go.
local ORIGIN_WORDS = { "from", "in", "at", "near", "outside", "depuis", "suis a", "je suis a" } -- "i am at sw": where they are
local EITHER_WORDS = { "or", "ou", "either", "any", "soit" }
local TO_WORDS = { "to", "for", "pour", "vers" }
local STACK_WORDS = { "stacks", "stack", "piles", "pile" }

BFF.Parser.AddFrenchHints({ "portail", "portails", "eau", "bouffe", "nourriture", "hurlevent", "forgefer", "fossoyeuse",
	"pitons", "depuis" })

-- "if" may be a conjunction. Index the allowed neighbours once, including
-- both orders for "IF portal" and "portal IF". "to IF" covers "port to IF".
local guarded, contexts = {}, {}
for _, code in ipairs(M.DEST_ORDER) do
	for _, word in ipairs(M.DEST[code].guarded or {}) do
		guarded[#guarded + 1] = word
		local phrases = {}
		for _, to in ipairs(TO_WORDS) do phrases[#phrases + 1] = to .. " " .. word end
		for _, p in ipairs(PORT_WORDS) do
			phrases[#phrases + 1] = p .. " " .. word
			phrases[#phrases + 1] = word .. " " .. p
		end
		contexts[word] = phrases
	end
end
local function guardedHit(t, word, shortWhisper)
	return T.hasWord(t, word) and (shortWhisper or T.hasAny(t, contexts[word]) ~= nil)
end

local NO_WORDS = {}
-- " from sw ", " in sw ", ...: put together once per city name
local ORIGIN_PADS = {}
local function namedAsOrigin(t, words)
	if not T.hasAny(t, ORIGIN_WORDS) then return false end
	for _, w in ipairs(words) do
		local pads = ORIGIN_PADS[w]
		if not pads then
			pads = {}
			for i, o in ipairs(ORIGIN_WORDS) do pads[i] = " " .. o .. " " .. w .. " " end
			ORIGIN_PADS[w] = pads
		end
		for i = 1, #pads do
			if t:find(pads[i], 1, true) then return true end
		end
	end
	return false
end

-- Every destination named in the text, in M.DEST_ORDER: { { code = , origin = bool } }.
-- Every name of every city in one list (indexed by its words, Text.lua): ALIAS_OF[i] = whose name the i-th is.
local ALIASES, ALIAS_OF, cityWords = {}, {}, {}
for _, code in ipairs(M.DEST_ORDER) do
	for _, word in ipairs(M.DEST[code].aliases) do
		ALIASES[#ALIASES + 1] = word
		ALIAS_OF[#ALIASES] = code
		if #word >= 7 and not word:find(" ", 1, true) then
			local b = word:byte(1)
			local bucket = cityWords[b] or {}
			cityWords[b] = bucket
			bucket[#bucket + 1] = { word = word, code = code, limit = #word >= 9 and 2 or 1 }
		end
	end
end
local aliases = T.index(ALIASES)
-- The cities a misspelt word may stand for, worked out once per word and remembered: NEAR[word] = their codes, in
-- the order of the search; false for none.
local NEAR, nearCount = {}, 0
local function nearCities(tok)
	local hits = NEAR[tok]
	if hits ~= nil then return hits end
	hits = false
	local choices = cityWords[tok:byte(1)]
	if not choices then return false end
	for _, entry in ipairs(choices) do
		if T.distance(tok, entry.word, entry.limit) <= entry.limit then
			hits = hits or {}
			hits[#hits + 1] = entry.code
		end
	end
	if nearCount >= 3000 then NEAR, nearCount = {}, 0 end
	NEAR[tok], nearCount = hits, nearCount + 1
	return hits
end
-- A portal request is read twice, by the matcher and by "where are they" (M.whereFrom): the last answer is kept.
-- Internal readers borrow the cached list. M.findDests returns a copy for sorting.
local findDests
local lastT, lastDirect, lastHits
local function destinations(t, direct)
	-- A short whisper can treat "if" as Ironforge on its own. Otherwise
	-- the public matcher and the location check can reuse the same result.
	direct = direct and T.wordCount(t) <= 3 and T.hasAny(t, guarded) ~= nil or false
	if t ~= lastT or direct ~= lastDirect then
		lastHits = findDests(t, direct)
		lastT, lastDirect = t, direct
	end
	return lastHits
end
function M.findDests(t, direct)
	local hits, out = destinations(t, direct), {}
	for i = 1, #hits do out[i] = hits[i] end
	return out
end
function findDests(t, direct)
	-- the names in the line, city by city: the words found and where the last one stands
	local named, last, cities, only = {}, {}, 0, nil
	local s = T.scan(t)
	for k = 1, s.n do
		local c = aliases.by[s.tok[k]]
		if c then
			local a = s.pos[k]
			for j = 1, #c do
				local e = c[j]
				if T.at(t, a, e) then
					local code = ALIAS_OF[e.i]
					if not named[code] then
						cities, only, named[code] = cities + 1, code, {}
					end
					local words = named[code]
					words[#words + 1], last[code] = e.word, a - 1
				end
			end
		end
	end
	-- A single city with no ambiguous abbreviation needs no ordering.
	if cities == 1 and not T.hasAny(t, guarded) then
		return { { code = only, origin = namedAsOrigin(t, named[only]), at = last[only] } }
	end
	local hits = {}
	for _, code in ipairs(M.DEST_ORDER) do
		local d = M.DEST[code]
		local words = named[code]
		-- where it stands in the message: "SW - Darn" is a route, and the city named last is where they want to go
		local at = last[code] or 0
		for _, w in ipairs(d.guarded or NO_WORDS) do
			if guardedHit(t, w, direct) then
				words = words or {}
				words[#words + 1] = w
				local from = 1
				while true do
					local p = t:find(" " .. w .. " ", from, true)
					if not p then break end
					at, from = math.max(at, p), p + 1
				end
			end
		end
		if words and #words > 0 then
			hits[#hits + 1] = { code = code, origin = namedAsOrigin(t, words), at = at }
		end
	end
	if #hits > 0 then return hits end
	-- No city in any spelling we list: one written wrongly ("stomwind", "ogrimmar", "darnasuss"). Only the long
	-- names, one slip (two in a name of nine letters and more), the first letter right, and one city only.
	local found, word, clash
	for tok in t:gmatch("%a+") do
		if #tok >= 6 and tok ~= "ironfoe" then -- a mace, not a city
			local near = nearCities(tok)
			if near then
				for i = 1, #near do
					if found and found ~= near[i] then clash = true end
					found, word = near[i], tok
				end
			end
		end
	end
	if found and not clash then
		hits[1] = { code = found, origin = namedAsOrigin(t, { word }), at = t:find(" " .. word .. " ", 1, true) or 0 }
	end
	return hits
end

-- The destination the player wants. When several are named, the one they are in ("from Org") and the one we stand
-- in (here) do not count, and one we can open (canOpen(code) true) is preferred. Nil when no city is named, and nil
-- when the only city is where they are ("I'd like [enchant] please, I'm in SW"): the second value is then true.
function M.pickDest(t, direct, here, canOpen)
	local hits = destinations(t, direct)
	if #hits == 0 then return nil end
	if #hits == 1 and not hits[1].origin then return hits[1].code end
	local onlyOrigin = true
	for _, h in ipairs(hits) do onlyOrigin = onlyOrigin and h.origin end
	if onlyOrigin then return nil, true end
	local function drop(test)
		if #hits < 2 then return end
		local keep = {}
		for _, h in ipairs(hits) do
			if not test(h) then keep[#keep + 1] = h end
		end
		if #keep > 0 then hits = keep end
	end
	drop(function(h) return h.origin end)
	-- Several cities left. "SW or IF" is a choice: any we can open will do. Anything else ("SW - Darn", "SW to Darn",
	-- "SW > Darn") is a route: they want the last one, and the first is where they are.
	if #hits > 1 and not T.hasAny(t, EITHER_WORDS) then
		local last = hits[1]
		for _, h in ipairs(hits) do
			if (h.at or 0) > (last.at or 0) then last = h end
		end
		return last.code
	end
	-- a choice ("SW or IF"): not the city we are standing in
	if here then drop(function(h) return h.code == here end) end
	if canOpen then
		for _, h in ipairs(hits) do
			if canOpen(h.code) then return h.code end
		end
	end
	return hits[1] and hits[1].code or nil
end

-- What a portal request says about where they are (the core, Where.lua): the city's map number for "from IF",
-- "in IF", "IF to SW"; "dest" for a portal to the city we stand in (they ask because they are not in it); else nil.
-- The second value is true: a city in a request for a portal is read here, not as "the town they are in".
function M.whereFrom(text, line)
	if line and line.service ~= "portal" then return nil, false end
	local t = T.normalize(text)
	local hits = destinations(t, true)
	if #hits > 1 then
		hits = M.findDests(t, true) -- only a sort needs a writable copy
		table.sort(hits, function(a, b) return (a.at or 0) < (b.at or 0) end)
	end
	for _, h in ipairs(hits) do
		if h.origin then return M.DEST[h.code].map, true end
	end
	local a, b = hits[1], hits[2]
	if a and b and (a.at or 0) > 0 and not T.hasAny(t, EITHER_WORDS) then
		local between = t:sub(a.at, b.at)
		-- "SW to Darn", "SW > Darn"; not "port to SW to ..." and not "SW - Darn", which can be a choice
		if (between:match(" to $") or between:match(" vers $") or tostring(text):find(">", 1, true))
			and not t:sub(1, a.at):match(" to $") then return M.DEST[a.code].map, true end
	end
	local here = M.here()
	if here and line.item == here and T.hasAny(t, PORT_WORDS) then return "dest", true end
	return nil, true
end

-- "2 stacks", "2x stack", "3 piles" -> 2 / 2 / 3; "40 water" -> 2; "20 stacks" -> 20. Nil when no amount is given.
-- The whole order is kept (up to 60 stacks): the trade window has six slots, so a larger order is handed over in
-- several trades (Supply.lua counts them).
function M.stacks(t)
	if not t:find("%d") then return nil end -- an amount is a number
	t = P.withoutLevel(t)
	local n
	for _, w in ipairs(STACK_WORDS) do
		n = n or tonumber(t:match(" (%d+) ?x? " .. w .. " ") or t:match(" x ?(%d+) " .. w .. " "))
	end
	if not n then
		local items
		for _, list in ipairs({ WATER_WORDS, FOOD_WORDS }) do
			for _, w in ipairs(list) do
				items = items or tonumber(t:match(" (%d+) ?x? " .. w .. " "))
			end
		end
		if items and items >= 5 then n = math.ceil(items / M.STACK_SIZE) end
	end
	if not n or n < 1 then return nil end
	return math.min(n, M.MAX_ORDER or 60)
end

-- The matcher the core parser calls. ctx.opts.here = the city we stand in; ctx.opts.canOpen(code) = can we open it.
-- Cities, water and bread in names of items (Parser, P.plain): "Ironforge Breastplate", "Globe of Water", "Bread Knife".
-- "port to ironforge" names the city whatever follows.
local CITY = { names = { "ironforge", "stormwind", "darnassus", "darnassian", "orgrimmar", "thunder bluff", "undercity", "theramore", "dalaran", "stonard" },
	after = "sharp bleu", led = "to port portal tp ports portals teleport for pour vers portail" }
local STUFF = { names = { "water", "bread", "portal" }, before = "holy elemental blessed unholy deep", after = "breathing walking treads knife stone" }
local OWN = {}
for _, list in ipairs({ PORT_WORDS, MAGE_WORDS, WATER_WORDS, FOOD_WORDS, SUPPLY_ASK, ORIGIN_WORDS, EITHER_WORDS, TO_WORDS, STACK_WORDS }) do
	for _, w in ipairs(list) do for part in w:gmatch("%S+") do OWN[part] = true end end
end
-- "Anyone selling a portal?" is a buyer. Only remove that one rejection
-- and check again so WTS, group searches and other advert words still win.
local function askingSeller(t)
	local rest = t:match("^ anyone selling( .*)") or t:match("^ anybody selling( .*)")
	return rest and not T.hasAny(rest, P.words.reject)
end
-- A short "inv for port" with no destination goes through the normal
-- destination question. Do not treat "whisper inv for portals" as a buyer.
local function wantsInvite(t)
	if not t:find("^ inv") then return false end
	local who, what = t:match("^ (.-) for (.+) $")
	if who ~= "inv" and who ~= "invite" and who ~= "inv me" and who ~= "invite me" then return false end
	what = what:gsub("^a ", ""):gsub(" pls$", ""):gsub(" please$", "")
	return what == "port" or what == "portal" or what == "tp"
end
function M.match(ctx, lines)
	local direct = ctx.direct
	-- what ends the reading further down, asked first: most of public chat asks for nothing
	if ctx.talk then return end
	local invite = not direct and wantsInvite(ctx.t)
	if not direct and not (ctx.asks or invite) then return end
	if not direct and ctx.rejected and not askingSeller(ctx.t) then return end
	local t, raw = P.plain(ctx, CITY)
	t = P.plain(raw == ctx.raw and ctx or { t = t, raw = raw }, STUFF)
	if not direct then
		if T.hasAny(t, NOT_MAGE) then return end
		-- An open portal announcement can contain both "inv" and "want".
		if t:find(" my portals? ") and (t:find(" is up ") or t:find(" is open ") or t:find(" if you want in ")) then return end
	end
	local portalWord = T.hasAny(t, PORT_WORDS) ~= nil
	local water = T.hasAny(t, WATER_WORDS) ~= nil
	local food = T.hasAny(t, FOOD_WORDS) ~= nil
	-- A public destination alone cannot request a portal. Supplies still need
	-- the full destination check since they can share a line with a portal.
	local mage = not direct and T.hasAny(t, MAGE_WORDS) ~= nil
	if not (direct or portalWord or mage or water or food) then return end
	local dest, origin = M.pickDest(t, direct, ctx.opts.here, ctx.opts.canOpen)
	-- no city, no portal, no water, no food: nothing below can make a request of it
	if dest == nil and not origin and not portalWord and not water and not food then return end
	local qty = (water or food) and M.stacks(t) or nil

	local portal
	if direct then
		-- A whisper is read loosely, but it still has to look like a request: a short line ("sw", "portal pls"),
		-- an asking word or a question, or a portal word next to a city. "bro is undercutting the portal market"
		-- is talk, not an order.
		local wanted = ctx.known or T.wordCount(t) <= 3 or (ctx.asks and not ctx.rejected)
		-- "yo dude food and water im at the bank": the greeting and the place do not count
		if not wanted and not ctx.rejected and not ctx.talk and ctx.n <= 3 and (portalWord or water or food) then wanted = true end
		-- a city named in a short whisper is a request however it is worded: "hi up for SW", "yo can u do if"
		if dest ~= nil and T.wordCount(t) <= 6 and not ctx.rejected then wanted = true end
		portal = (dest ~= nil and (portalWord or wanted)) or (portalWord and wanted and not water and not food)
		if not (wanted or qty or T.hasAny(t, MAGE_WORDS)) then water, food = false, false end
	else
		-- "any mage in IF?": they stand there and want out, where to is asked
		portal = (portalWord and (dest ~= nil or mage or invite)) or (mage and (dest ~= nil or origin))
		if not (mage or T.hasAny(t, SUPPLY_ASK)) or t:find(" buffs? vs ") then water, food = false, false end
	end
	if portal then
		lines[#lines + 1] = { service = "portal", item = dest, module = "mage",
			unread = dest == nil and not origin and P.unread(t, function(w) return OWN[w] end) or nil }
	end
	if water then lines[#lines + 1] = { service = "water", qty = qty, module = "mage" } end
	if food then lines[#lines + 1] = { service = "food", qty = qty, module = "mage" } end
end

P.AddMatcher("mage", M.match)
