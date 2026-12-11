-- Reads one chat line and says what the player wants. Pure Lua: no game calls.
-- The core knows the words every service shares (asking, selling, "inv", prices, thanks, level) in each language;
-- the service modules add matchers that turn a line into request lines.
-- The request-detection rules follow Portal Forever (MIT, aktalaybilisim), reworked for several services and languages.
local ADDON, ns = ...
local T = ns.Text
local P = {}
ns.Parser = P

P.PUBLIC_MAX = 140 -- longer public lines are adverts or group posts, not requests (a matcher may still read them)

-- kind -> list of words; P.french: words that mark a line as French.
P.words = { ask = {}, reject = {}, invite = {}, price = {}, priceHint = {}, thanks = {}, level = {},
	cancel = {}, askSell = {}, askWhere = {}, askCan = {}, yes = {}, no = {}, askDirect = {}, advert = {} }
P.french = {}
function P.AddWords(kind, list)
	local to = assert(P.words[kind], "unknown word kind " .. tostring(kind))
	for i = 1, #list do to[#to + 1] = list[i] end
end
function P.AddFrenchHints(list)
	for i = 1, #list do P.french[#P.french + 1] = list[i] end
end

-- The user's own words, in any alphabet. A line with an ignore word is never a request; a trigger word makes a
-- line count as asking. Each is kept as typed (lower case) and folded to a-z, and matched both ways.
P.USER_WORDS_MAX = 50
P.user = { trigger = {}, ignore = {} }
local function ownWords(list)
	local out, seen = {}, {}
	for _, w in ipairs(type(list) == "table" and list or {}) do
		if type(w) == "string" and #out < P.USER_WORDS_MAX then
			local raw = T.lower(w):gsub("^%s+", ""):gsub("%s+$", "")
			local norm = T.normalize(w):gsub("^ ", ""):gsub(" $", "")
			-- folded form only when the word is written in letters the fold knows, or "портал" would match nothing
			-- useful and "été" would be lost
			if raw ~= "" and not seen[raw] then
				seen[raw] = true
				out[#out + 1] = { raw = raw, norm = (norm ~= "" and not raw:find("[\198-\244]")) and norm or nil }
			end
		end
	end
	return out
end
function P.SetUserWords(trigger, ignore)
	P.user.trigger, P.user.ignore = ownWords(trigger), ownWords(ignore)
end
-- "a, b ,c" -> { "a", "b", "c" }, at most 50, for the editor.
function P.SplitWords(text)
	local out = {}
	for w in tostring(text or ""):gmatch("[^,;\n]+") do
		w = w:gsub("^%s+", ""):gsub("%s+$", "")
		if w ~= "" and #out < P.USER_WORDS_MAX then out[#out + 1] = w:sub(1, 40) end
	end
	return out
end
local function hasOwn(list, t, raw)
	for i = 1, #list do
		local w = list[i]
		if (w.norm and T.hasWord(t, w.norm)) or T.hasRaw(raw, w.raw) then return w.raw end
	end
	return nil
end

P.matchers = {}
-- fn(ctx, lines): look at ctx (below) and append request lines to `lines`.
-- opts.long: the matcher also reads public lines longer than P.PUBLIC_MAX (ctx.long is then true): a craft request
-- names a recipe, a profession and who brings the materials, and often runs long.
function P.AddMatcher(id, fn, opts)
	local m = { id = id, fn = fn, long = opts and opts.long or nil }
	for i, old in ipairs(P.matchers) do
		if old.id == id then P.matchers[i] = m return end
	end
	P.matchers[#P.matchers + 1] = m
end

-- "lvl 45", "level 45", "45 lvl", "niveau 45": the level the player says they are (1-60), or nil.
function P.level(t)
	for _, w in ipairs(P.words.level) do
		local n = tonumber(t:match(" " .. w .. " ?(%d+) ") or t:match(" (%d+) ?" .. w .. " "))
		if n and n >= 1 and n <= 60 then return n end
	end
	return nil
end

-- The text without its level phrases, so "lvl 45 water" is not read as 45 waters.
function P.withoutLevel(t)
	for _, w in ipairs(P.words.level) do
		t = t:gsub(" " .. w .. " ?%d+ ", " "):gsub(" %d+ ?" .. w .. " ", " ")
	end
	return t
end

-- Does the line name an amount of money ("can i do 30s", "15s ok?", "2g")? With a price already told, that is a
-- counter-offer, and only the seller can answer it.
function P.namesAmount(raw, t)
	t = t or T.normalize(raw)
	return (t:match(" %d+ ?[gsc] ") or t:match(" %d+ ?gold ") or t:match(" %d+ ?silver ") or t:match(" %d+ ?copper ")
		or t:match(" %d+ ?po ") or t:match(" %d+ ?pa ") or t:match(" %d+ ?pc ")) ~= nil
end
-- A question about the price and nothing else: "50s?", "how much?", "c'est combien", "gratuit ?".
function P.askingPrice(raw, t)
	t = t or T.normalize(raw)
	if T.hasAny(t, P.words.price) then return true end
	local amount = t:match(" %d+ ?[gsc] ") or t:match(" %d+ ?gold ") or t:match(" %d+ ?silver ")
		or t:match(" %d+ ?po ") or t:match(" %d+ ?pa ")
	if tostring(raw):find("?", 1, true) and (amount or T.hasAny(t, P.words.priceHint)) then return true end
	return amount ~= nil and T.wordCount(t) <= 2
end

-- How sure the reading is. "sure": they asked, in so many words, for something we could name. "weak": a guess
-- (a guessed item, a loose reading of a line with no asking word, a long chatty message, a line that also talks
-- like a seller). The desk lists weak requests and does nothing automatic with them.
P.CHATTY = 16 -- words
function P.confidence(ctx, req)
	for _, l in ipairs(req.lines) do
		if l.guess then return "weak" end
	end
	-- something linked in a whisper (an enchant clicked into the message) is exact, however long the links make it
	if ctx.direct then
		for _, l in ipairs(req.lines) do
			if l.linked then return "sure" end
		end
	end
	local words = T.wordCount(ctx.t)
	if words > P.CHATTY then return "weak" end
	if ctx.direct and ctx.rejected then return "weak" end
	if ctx.known then return "sure" end
	if ctx.asks then return "sure" end
	if ctx.direct and words <= 6 then return "sure" end -- "sw", "2 stacks water and food"
	return "weak"
end

-- A question to the seller, in a whisper: "what do you sell" -> "sell", "where are you" -> "where",
-- "can you do X" -> "can" (only when X was read: the answer comes from that line's verdict).
function P.questionOf(t, lines)
	if T.hasAny(t, P.words.askSell) then return "sell" end
	if T.hasAny(t, P.words.askWhere) then return "where" end
	if lines and #lines > 0 and T.hasAny(t, P.words.askCan) then return "can" end
	return nil
end

-- "ok", "sure, that one", "oui vas-y": a short yes to what we offered. Not when it also says no or but.
P.AGREE_MAX = 8 -- words
function P.agrees(text)
	local t = T.normalize(tostring(text or ""))
	if T.wordCount(t) > P.AGREE_MAX then return false end
	return T.hasAny(t, P.words.yes) ~= nil and T.hasAny(t, P.words.no) == nil and T.hasAny(t, P.words.cancel) == nil
end

-- "thx, got one", "nvm", "c'est bon j'ai trouvé": they no longer need it.
function P.cancels(t)
	return T.hasAny(t, P.words.cancel) ~= nil
end

-- Reads one line. opts.direct = a whisper to us or our group's chat (looser rules: no asking word needed).
-- Other fields of opts are handed to the matchers (see each module).
-- opts.hasLead = this player already has a request with us (only then can a line cancel it).
-- Returns nil when the line asks for nothing, or
--   { lines = { { service = "portal", item = "SW" }, ... }, invite = bool, priceQuestion = bool, thanks = bool,
--     level = n or nil, lang = "en" | "fr", confidence = "sure" | "weak" (when there are lines),
--     cancel = true (they are served already; no lines), question = "sell" | "where" | "can" (whispers only) }
function P.parse(message, opts)
	opts = opts or {}
	if type(message) ~= "string" or message == "" then return nil end
	local direct = opts.direct and true or false
	-- length as the player typed it: an item or enchant link counts as its name, not as its hidden code
	local typed = message:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
	local long = not direct and #typed > P.PUBLIC_MAX
	local t = T.normalize(message)
	local raw = T.raw(message)
	if hasOwn(P.user.ignore, t, raw) then return nil end
	-- "LFW [Tailoring] [Enchanting] - can do crusader": another crafter looking for work, in public or whispered to
	-- us. Whatever it lists is what they sell, never an order, for every module.
	if T.hasAny(t, P.words.advert) then return nil end
	local triggered = hasOwn(P.user.trigger, t, raw) ~= nil
	local ctx = {
		raw = message, t = t, direct = direct, opts = opts,
		question = message:find("?", 1, true) ~= nil,
		rejected = T.hasAny(t, P.words.reject) ~= nil,
		level = P.level(t),
		long = long,
	}
	ctx.known = opts.known and true or false -- already our customer: take their word for it
	ctx.triggered = triggered
	-- askDirect: "do you have", "u got": asking us in a whisper; in public it is mostly said to someone else
	ctx.asks = T.hasAny(t, P.words.ask) ~= nil or (direct and T.hasAny(t, P.words.askDirect) ~= nil) or triggered
		or ctx.question

	local req = {
		lines = {},
		level = ctx.level,
		lang = T.hasAny(t, P.french) and "fr" or "en",
		invite = T.hasAny(t, P.words.invite) ~= nil,
	}
	-- "nvm, found a portal" names a service and still cancels: checked before the matchers read it as a request
	if opts.hasLead and not long and P.cancels(t) then
		req.cancel = true
		req.invite = false
		req.thanks = T.hasAny(t, P.words.thanks) ~= nil
		return req
	end
	for _, m in ipairs(P.matchers) do
		if not long or m.long then m.fn(ctx, req.lines) end
	end
	if direct then req.question = P.questionOf(t, req.lines) end

	if #req.lines == 0 then
		if not direct then return nil end
		req.priceQuestion = P.askingPrice(message, t)
		req.thanks = T.hasAny(t, P.words.thanks) ~= nil
		if req.invite or req.priceQuestion or req.thanks or req.question then return req end
		return nil
	end
	req.confidence = P.confidence(ctx, req)
	if not direct then req.invite = false end
	return req
end
