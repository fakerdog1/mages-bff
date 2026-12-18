-- Reading a request for crafted goods out of a chat line. Pure Lua.
-- Order of trust: a chat link (exact), then the names and descriptions of the scanned recipes (this game's own
-- words: Forever names can differ from the old ones), then the nicknames of the word packs.
local ADDON, X = ...
local BFF = BFF
local T, P = BFF.Text, BFF.Parser

local function set(s)
	local out = {}
	for w in s:gmatch("%S+") do out[w] = true end
	return out
end
local STOP = set("of the a an and to for with in on de du des la le les l d et en au aux pour un une")
-- strength words: optional in a request ("fire prot" finds the greater one), binding when said
local TIER = { minor = 1, lesser = 2, greater = 4, great = 4, superior = 5, mighty = 5, major = 6,
	mineur = 1, mineure = 1, inferieur = 2, inferieure = 2, superieur = 5, superieure = 5, excellent = 5, excellente = 5,
	puissant = 5, puissante = 5, majeur = 6, majeure = 6 }
-- words of the asking itself, never of the thing asked for (stemmed)
local NOISE = set("wtb lf lfg need buy buying any anyone anybody someone somebody pls plz please can could looking want "
	.. "who where craft crafter crafting make made making i me my you your ur mat tip tipping will pay paying have ha got "
	.. "some few it that thi is are do doe hi hello hey thx thank stack one get sell here now quick fast cheap good "
	.. "cherche recherche besoin qqn qqun svp stp veux voudrai achete qui peut peux faire fabriquer je j ai me te vo "
	.. "compo bonjour salut merci moi toi dispo quelqu quelqun est ce que il faut")
local ENCH = { "ench", "enchant", "enchants", "enchanter", "enchanting", "enchantement", "enchanteur", "enchantements" }
local NOT_REQUEST = { "lfw", "lf work", "looking for work", "wts", "wtt", "selling", "recruiting", "recrute", "guild",
	"guilde", "vends", "cherche du travail", "at your service", "a votre service", "come join", "join us",
	"a qui vendre", "vendre mon", "vendre ma", "vendre mes" }
-- what a crafter says of themself ("can craft Arcanite Reaper"): an advert, unless someone is asked for in it
-- ("any weaponsmiths able to craft an Arcanite Reaper?")
local OFFERS = { "can craft", "can make", "able to craft", "able to make", "i craft", "i make", "crafting", "je craft",
	"je fabrique", "peux craft", "peut craft" }
local ASKER = { "anyone", "any one", "anybody", "someone", "some one", "somebody", "some1", "any", "who", "lf", "looking for",
	"wtb", "need", "qqn", "qqun", "quelqu un", "quelqun", "cherche", "recherche", "besoin" }
-- the core's reject words that also turn up in real craft requests ("whisper me", "mats + tips", "make or sell
-- plans"): only these are overlooked, and only when someone is clearly asking for a crafter
local HARD_REJECT = { "wts", "wtt", "selling", "offering", "lfm", "lf1m", "lf2m", "lf3m", "lf4m", "tank", "healer", "healers",
	"heals", "dps", "guild", "recruit", "recruiting", "vends", "vend", "vente", "propose", "recrute", "recrutement", "guilde",
	"soigneur", "heal" }
local BUFFS = { "buff", "buffs", "kings", "motw" }
local CRAFT_TALK = { "i can cook", "where can i cook", "how do i cook", "herbs to give", "giving away",
	"what s the point", "what is the point", "drop alchemy", "delete alchemy", "market crash", "market crashed", "market is crashing" }
local CRAFT_VERBS = { "craft", "crafter", "make", "makes", "fabriquer", "crafteur", "artisan", "crafte" }
local BUY = { "wtb", "buy", "buying", "achete", "achat" }
local CRAFT_SERVICE = { "crafted", "crafting", "made", "attach", "apply", "transmute", "transmut", "xmute", "transmutation",
	"smelt", "smelting", "cd", "cooldown", "fabrication", "fabrique", "fondre",
	"mat", "mats", "materials", "comp", "comps", "compo", "compos", "composants" }
local MATS_MINE = { "my mats", "my own mats", "have mats", "have the mats", "got mats", "got the mats", "own mats",
	"with mats", "i have the materials", "have all the mats", "have all mats", "got all the mats", "got all mats",
	"provide mats", "provide the mats", "bring mats", "bring the mats", "mats provided", "mats + tip", "mats+tip", "mats plus tip",
	"mes compos", "j ai les compos", "avec compos", "avec mes compos", "j ai les mats", "mes mats", "j ai tout les compos",
	"j ai toutes les compos", "j ai ce qu il faut" }
local MATS_YOURS = { "your mats", "ur mats", "you have mats", "with your mats", "no mats", "tes compos", "vos compos",
	"tes mats", "vos mats", "sans compos" }
local NUMBER = { two = 2, three = 3, four = 4, five = 5, six = 6, ten = 10, deux = 2, trois = 3, quatre = 4, cinq = 5, dix = 10 }
local MONEY = { "g", "gold", "s", "silver", "po", "pa", "pc", "c" }
X.MAX_QTY = 200

-- "my mats" -> "customer", "your mats" -> "seller", nothing said -> nil
function X.mats(t)
	if T.hasAny(t, MATS_YOURS) then return "seller" end
	if T.hasAny(t, MATS_MINE) then return "customer" end
	-- "je fournis les compos", "je peux fournir les compos", "je fourni bien sur les compos"
	if t:find(" fourni", 1, true) and (t:find(" compo", 1, true) or t:find(" mats ", 1, true)) then return "customer" end
	return nil
end

-- What players call a kind of piece, for the word in a recipe's name: "legs" for Leggings, "gloves" for
-- Gauntlets, "chest" for a Breastplate. Recipe word (stemmed) -> the words that count for it.
local SAYS = {
	legging = "leg pant jambiere", pant = "leg legging", legguard = "leg pant", jambiere = "leg pant legging",
	gauntlet = "glove gant", glove = "gauntlet gant", handguard = "glove gauntlet", gantelet = "gant glove", gant = "gantelet glove",
	breastplate = "chest plastron cuirasse", vest = "chest", tunic = "chest", chestpiece = "chest", jerkin = "chest",
	robe = "chest", harnais = "plastron", cuirasse = "plastron chest", plastron = "cuirasse chest",
	helm = "helmet hat head", helmet = "helm hat head", heaume = "casque helm", hood = "hat helm", cap = "hat helm",
	spaulder = "shoulder", pauldron = "shoulder", mantle = "shoulder", shoulder = "spaulder pauldron",
	bracer = "wrist", wristguard = "bracer wrist", binding = "bracer wrist",
	girdle = "belt", waistband = "belt", waistcord = "belt", ceinture = "belt", belt = "ceinture girdle",
	boot = "botte", botte = "boot", gun = "rifle", rifle = "gun",
}
for k, v in pairs(SAYS) do SAYS[k] = set(v) end
-- every word that names a kind of piece (the packs' kind words come with X.CATS)
local KINDS = {}
for k, v in pairs(SAYS) do
	KINDS[k] = true
	for w in pairs(v) do KINDS[w] = true end
end
local function isKind(w) return KINDS[w] or X.CATS[w] or false end

local function words(t)
	local list, has = {}, {}
	for w in t:gmatch("%S+") do
		w = X.stem(w)
		list[#list + 1] = w
		has[w] = true
	end
	return list, has
end

-- What we know of one recipe for matching, worked out once: its name words sorted into core / kind / strength.
local function prep(e)
	if e._p then return e._p end
	local p = { core = {}, cats = {}, tiers = {}, rank = 3, norm = T.normalize(e.name) }
	for _, w in ipairs((words(p.norm))) do
		if TIER[w] then p.tiers[TIER[w]] = true p.rank = TIER[w]
		elseif X.CATS[w] then p.cats[#p.cats + 1] = w
		elseif not STOP[w] then p.core[#p.core + 1] = w end
	end
	if #p.core == 0 then p.core, p.cats = p.cats, {} end -- a name made of kind words only ("Mana Potion" keeps "mana")
	local _, d = words(T.normalize(e.desc or ""))
	p.desc = d
	e._p = p
	return p
end
X.prep = prep

-- Is the recipe word said in the segment? Whole, or cut short ("prot" for "protection", four letters at least).
local function said(seg, rw)
	if seg.has[rw] then return true end
	for w in pairs(SAYS[rw] or {}) do
		if seg.has[w] then return true end
	end
	for _, sw in ipairs(seg.list) do
		if #sw >= 4 and #sw < #rw and rw:sub(1, #sw) == sw then return true end
	end
	return false
end

-- How well the recipe's NAME fits the segment: nil, or score and strong (enough on its own in public chat).
local function nameScore(e, seg)
	local p = prep(e)
	if #p.core == 0 then return nil end
	for _, w in ipairs(p.core) do
		if not said(seg, w) then return nil end
	end
	local tiers = 0
	for rank in pairs(seg.tiers) do
		if not p.tiers[rank] then return nil end
		tiers = tiers + 1
	end
	local hit, miss = 0, 0
	for _, w in ipairs(p.cats) do
		local ok = said(seg, w)
		if not ok then -- a short kind word of the packs: "pot" for "potion"
			for _, sw in ipairs(seg.list) do
				if X.CATS[sw] and #sw >= 3 and w:sub(1, #sw) == sw then ok = true break end
			end
		end
		if ok then hit = hit + 1 else miss = miss + 1 end
	end
	local full = seg.t:find(p.norm, 1, true) ~= nil
	return 10 * #p.core + 5 * hit - 3 * miss + 4 * tiers + (full and 3 or 0), (#p.core >= 2 or hit > 0 or full)
end

-- How well the recipe's DESCRIPTION fits ("25 agility elixir"): every telling word of the segment is in the name
-- or the description, two at least.
local function effectScore(e, seg)
	local p = prep(e)
	local n = 0
	for _, w in ipairs(seg.list) do
		if not (NOISE[w] or STOP[w] or X.CATS[w]) then
			local ok = p.desc[w]
			if not ok then
				for _, c in ipairs(p.core) do if c == w or (#w >= 4 and c:sub(1, #w) == w) then ok = true end end
			end
			if not ok and #w >= 3 then
				for dw in pairs(p.desc) do if #dw > #w and dw:sub(1, #w) == w then ok = true break end end
			end
			if not ok then return nil end
			n = n + 1
		end
	end
	if n < 2 then return nil end
	return n
end

local function better(a, b) -- own and learned first, then the stronger version, then the shorter name
	local ao, bo = (a.alt or a.learned == false) and 1 or 0, (b.alt or b.learned == false) and 1 or 0
	if ao ~= bo then return ao < bo end
	local ar, br = prep(a).rank, prep(b).rank
	if ar ~= br then return ar > br end
	return #a.name < #b.name
end

-- The best recipe for the segment by a score function: entry, guess (several fitted equally), strong.
local function best(seg, book, score)
	local top, topScore, strong, ties
	for _, e in ipairs(book) do
		local s, st = score(e, seg)
		if s then
			if not top or s > topScore then top, topScore, strong, ties = e, s, st, false
			elseif s == topScore then
				if prep(e).norm ~= prep(top).norm then ties = true end
				if better(e, top) then top, strong = e, st end
			end
		end
	end
	return top, ties or nil, strong
end

-- A nickname of the packs said in the segment: the pack's row.
-- (X.nicks is in the order that decides, the longest first. Its names are indexed by their words, Text.lua: the
-- first of them in the line as typed and the first in the line without its plurals, whichever is listed first.)
local NICK_NAMES, nickFirst, nickLast
local function nickIn(seg)
	local all = X.nicks
	if not NICK_NAMES or #NICK_NAMES ~= #all or nickFirst ~= all[1] or nickLast ~= all[#all] then
		NICK_NAMES, nickFirst, nickLast = {}, all[1], all[#all]
		for i, n in ipairs(all) do NICK_NAMES[i] = n.alias:sub(2, -2) end
	end
	local a, b = T.first(seg.t, NICK_NAMES), T.first(seg.stemmed, NICK_NAMES)
	local i = (a and b) and math.min(a, b) or a or b
	if not i then return nil end
	return all[i].nick, all[i].alias
end
local function byNick(nick, book)
	local byName, byItem
	for _, e in ipairs(book) do
		if prep(e).norm == " " .. nick.n .. " " then
			if not byName or better(e, byName) then byName = e end
		elseif nick.i and e.item == nick.i then
			if not byItem or better(e, byItem) then byItem = e end
		end
	end
	-- the same name on this character beats the same product (two transmutes can make one essence)
	if byName and byItem and (byName.alt or byName.learned == false) and not (byItem.alt or byItem.learned == false) then return byItem end
	return byName or byItem
end

-- "2 flasks", "x5", "5x", "three": the amount asked for and the segment without it.
local function quantity(t)
	for _, u in ipairs(MONEY) do t = t:gsub(" %d+ ?" .. u .. " ", " ") end
	local n = t:match(" x ?(%d+) ") or t:match(" (%d+) ?x ") or t:match(" (%d+) ")
	if n then
		t = t:gsub(" x ?" .. n .. " ", " ", 1)
		t = t:gsub(" " .. n .. " ?x ", " ", 1)
		t = t:gsub(" " .. n .. " ", " ", 1)
	else
		for w, v in pairs(NUMBER) do
			if t:find(" " .. w .. " ", 1, true) then n, t = v, t:gsub(" " .. w .. " ", " ", 1) break end
		end
	end
	n = tonumber(n)
	if n and (n < 1 or n > X.MAX_QTY) then n = nil end
	return n or 1, t
end

-- "dex" is what some players call agility
local function dex(t)
	if not t:find(" dex", 1, true) then return t end
	return (t:gsub(" dex ", " agi "):gsub(" dexterity ", " agility "):gsub(" dexterite ", " agilite "))
end
local function segment(t)
	t = dex(t)
	local seg = { t = t, tiers = {} }
	seg.list, seg.has = words(t)
	seg.stemmed = " " .. table.concat(seg.list, " ") .. " "
	for _, w in ipairs(seg.list) do
		if TIER[w] then seg.tiers[TIER[w]] = true end
	end
	return seg
end

-- Item and recipe links in the message, replaced by " zzlinkN " so the amount next to one stays with it.
local function links(raw)
	local found = {}
	local rest = tostring(raw or ""):gsub("|H(%a+):(%d+)[^|]*|h%[(.-)%]|h", function(kind, id, name)
		if kind == "item" or kind == "enchant" or kind == "spell" then
			found[#found + 1] = { kind = kind, id = tonumber(id), name = name }
			return " zzlink" .. #found .. " "
		end
	end)
	return found, rest
end

-- The crafter words of the packs said in the line: { [service] = true }, and whether any was.
local function crafters(t)
	local out, any = {}, false
	for _, pack in pairs(X.packs) do
		if T.hasAny(t, pack.crafterWords) then out[pack.service] = true any = true end
	end
	return out, any
end

-- One piece of the message -> wish { e = entry } | { nick = row } | nil, with qty.
-- level: 1 link/strong name only, 2 also nicknames, 3 also weak names and effects.
local function readPiece(t, found, book, level, crafter)
	local whole, qty = t, nil
	-- a nickname with a number in it ("16 slot bag") is read before the amount, or the 16 would be the amount
	local nick, alias = nickIn(segment(t))
	if nick and alias:find("%d") and level >= 2 then
		local cut = t:find(alias, 1, true)
		qty = quantity(cut and (t:sub(1, cut) .. t:sub(cut + #alias)) or " ")
		local hit = byNick(nick, book)
		if hit then return { e = hit, qty = qty } end
		return { nick = nick, qty = qty }
	end
	qty, t = quantity(t)
	local n = tonumber(t:match(" zzlink(%d+) "))
	if n and found[n] then
		local l = found[n]
		for _, e in ipairs(book) do
			if (l.kind == "item" and e.item == l.id) or (l.kind ~= "item" and e.id == l.id) then return { e = e, qty = qty, exact = true } end
		end
		t = T.normalize(l.name) -- not in the book by number: read its name like typed words
		whole = t
		level = math.max(level, 2)
	end
	local seg = segment(t)
	local e, guess, strong = best(seg, book, nameScore)
	if e and strong then return { e = e, qty = qty, guess = guess } end
	nick, alias = nil, nil
	if level >= 2 then nick, alias = nickIn(seg) end
	-- "Mongoose Boots", "Hammer of the Titans": a piece of gear, not the elixir or the flask of that nickname
	if nick then
		for _, w in ipairs(seg.list) do
			if P.IsGear(w) and not X.CATS[w] and not (" " .. nick.n .. " "):find(" " .. w, 1, true) and not (" " .. alias .. " "):find(" " .. w, 1, true) then nick = nil break end
		end
	end
	local hit = nick and byNick(nick, book)
	if hit then return { e = hit, qty = qty } end
	local loose = level >= 3
	if e and (loose or crafter[e.service]) then return { e = e, qty = qty, guess = guess } end
	if loose or next(crafter) then
		-- by effect: first with the number kept ("25 agility"), it may be part of the effect and not an amount
		local fx = best(segment(whole), book, effectScore)
		if fx and (loose or crafter[fx.service]) then return { e = fx, qty = 1, guess = true } end
		fx = best(seg, book, effectScore)
		if fx and (loose or crafter[fx.service]) then return { e = fx, qty = qty, guess = true } end
	end
	if nick then return { nick = nick, qty = qty } end
	return nil
end

-- Every wish in a message. opts: direct, known, asks (as the parser's ctx).
function X.read(raw, book, opts)
	opts = opts or {}
	local found, rest = links(raw)
	rest = rest:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[,;&/|]", " zzcut "):gsub("%+", " zzcut ")
	local t = P.withoutLevel(T.normalize(rest))
	local crafter, anyCrafter = crafters(t)
	local level = (opts.direct and 3) or 2
	local wishes = {}
	local cutT = t:gsub(" and ", " zzcut "):gsub(" et ", " zzcut "):gsub(" plus ", " zzcut ")
	local pieces, got = {}, {}
	for piece in (cutT .. "zzcut "):gmatch("(.-)zzcut ") do
		if piece:find("%S") then
			piece = " " .. piece:gsub("^ +", "")
			if piece:sub(-1) ~= " " then piece = piece .. " " end
			pieces[#pieces + 1] = piece
			got[#pieces] = readPiece(piece, found, book, level, crafter) or false
		end
	end
	-- "devilsaur legs and gloves": a piece that only names a kind takes the name of the piece before it
	for i = 2, #pieces do
		local before = got[i - 1]
		if not got[i] and before and before.e then
			local kinds, other = 0, 0
			for _, w in ipairs(segment(pieces[i]).list) do
				if isKind(w) then kinds = kinds + 1 elseif not (NOISE[w] or STOP[w] or w:find("^%d+$")) then other = other + 1 end
			end
			if kinds > 0 and other == 0 then
				local w = readPiece(" " .. table.concat(prep(before.e).core, " ") .. pieces[i], found, book, level, crafter)
				if w and w.e and w.e ~= before.e and not w.guess then got[i] = w end
			end
		end
	end
	-- "mageweave and runecloth bags": a name said without its kind takes the kind of the piece after it
	for i = #pieces - 1, 1, -1 do
		local after = got[i + 1]
		if (not got[i] or got[i].guess) and after and after.e and not after.guess then
			local kinds, has = {}, false
			for _, w in ipairs(segment(pieces[i]).list) do has = has or isKind(w) end
			for _, w in ipairs(segment(pieces[i + 1]).list) do if isKind(w) then kinds[#kinds + 1] = w end end
			if #kinds > 0 and not has then
				local w = readPiece(pieces[i] .. table.concat(kinds, " ") .. " ", found, book, level, crafter)
				if w and w.e and w.e ~= after.e and not w.guess then got[i] = w end
			end
		end
	end
	for i = 1, #pieces do
		if got[i] then wishes[#wishes + 1] = got[i] end
	end
	if #wishes == 0 and cutT ~= t then -- a name with "and" or "/" in it
		local w = readPiece(t:gsub(" zzcut ", " "), found, book, level, crafter)
		if w then wishes[1] = w end
	end
	return wishes, crafter, anyCrafter, #found
end

-- The parser matcher. ctx.opts.profBook = the recipes (ours and our other characters'), ctx.opts.profServices =
-- { [service] = true } for the professions this character has. Optional profHow(line) selects the shop's
-- materials policy for each recipe. With no shop policy, return all potential product matches.
local function ownWord(w)
	local one = " " .. w .. " "
	if T.hasAny(one, CRAFT_VERBS) or T.hasAny(one, ASKER) then return true end
	local _, crafter = crafters(one)
	return crafter
end
function X.match(ctx, lines)
	local t = ctx.t
	local book, have = ctx.opts and ctx.opts.profBook, ctx.opts and ctx.opts.profServices
	if not book or not have or not next(have) then return end
	if T.hasAny(t, NOT_REQUEST) then return end
	local asker = T.hasAny(t, ASKER) ~= nil
	if T.hasAny(t, OFFERS) and not asker then return end -- "can craft Arcanite Reaper, Annihilator": an advert
	if not ctx.direct then
		-- the core's reject words that real craft requests use too ("whisper me", "sell") count only without someone
		-- clearly asked for; a hard one ("wts", "lfm", "guild") always does
		local rejected = ctx.rejected and (T.hasAny(t, HARD_REJECT) or not (asker or X.mats(t) == "customer"))
		if rejected or not ctx.asks then return end
		-- Buff names such as Fortitude are also potion nicknames.
		if T.hasWord(t, "fortitude") and T.hasAny(t, BUFFS) and not T.hasWord(t, "elixir") then return end
	end
	local wishes, crafter, anyCrafter, nLinks = X.read(ctx.raw, book, ctx)
	-- a public line past the usual length (a long request): only when it names one of our crafters or asks with
	-- their own materials, not a long advert or group post that happens to name a recipe
	if ctx.long and not (anyCrafter or X.mats(t) == "customer") then return end
	if T.hasAny(t, ENCH) then
		-- an enchant request: only an exact link of ours is taken from it; a crafter of ours named in it still counts
		-- ("LF lw and enchanter")
		local kept = {}
		for _, w in ipairs(wishes) do if w.exact then kept[#kept + 1] = w end end
		wishes = kept
	end
	if ctx.direct and #wishes > 0 then
		-- a whisper is read loosely, but it still has to look like an order
		local sure = nLinks > 0
		for _, w in ipairs(wishes) do sure = sure or w.exact or not w.guess end
		if not (ctx.known or ctx.asks or anyCrafter or T.hasAny(t, CRAFT_VERBS) or (sure and not ctx.talk and ctx.n <= 6)) then return end
	end
	local mats, at = X.mats(t), {}
	-- A public bid for the product alone is useful only to shops supplying it.
	-- Keep explicit craft requests, cooldowns and private orders in every mode.
	local how = ctx.opts.profHow
	local purchase = how and not ctx.direct and not mats and not anyCrafter and T.hasAny(t, BUY)
		and not T.hasAny(t, CRAFT_VERBS) and not T.hasAny(t, CRAFT_SERVICE)
	for _, w in ipairs(wishes) do
		local line
		if w.e then
			line = { service = w.e.service, item = w.e.key, qty = w.qty, module = X.MODULE, guess = w.guess, mats = mats,
				alt = w.e.alt, label = w.e.name }
		elseif have[w.nick.service] then
			-- a thing we have a word for and no recipe: asked for, not in the book
			line = { service = w.nick.service, item = w.nick.prof .. ":?" .. w.nick.n, qty = w.qty, module = X.MODULE,
				mats = mats, label = w.nick.n }
		end
		if line and not (purchase and how(line) == "theirs") then
			if at[line.item] then at[line.item].qty = math.min(X.MAX_QTY, at[line.item].qty + line.qty)
			else at[line.item] = line lines[#lines + 1] = line end
		end
	end
	if next(at) then return end
	-- "LF alchemist", "any tailor?": a crafter of ours is wanted, the thing is not said
	if anyCrafter and (ctx.asks or ctx.direct) then
		-- Mentioning a profession in a question does not always ask for a crafter.
		if not ctx.direct and T.hasAny(t, CRAFT_TALK) then return end
		for service in pairs(crafter) do
			if have[service] then
				lines[#lines + 1] = { service = service, module = X.MODULE, mats = mats,
					unread = P.unread(t, ownWord) }
			end
		end
	end
end
P.AddMatcher(X.MODULE, X.match, { long = true })

-- The recipes of `list` that fit a typed search (name, description, nickname), best first.
function X.search(text, list, max)
	local t = dex(T.normalize(text or ""))
	local out = {}
	if not t:find("%w") then
		for i = 1, math.min(#list, max or #list) do out[i] = list[i] end
		return out
	end
	local seg = segment(t)
	local nick = nickIn(seg)
	local scored = {}
	for i, e in ipairs(list) do
		local p, score = prep(e), 0
		if nick and ((nick.i and e.item == nick.i) or p.norm == " " .. nick.n .. " ") then score = 100 end
		local all = true
		for _, w in ipairs(seg.list) do
			local hit = false
			for nw in p.norm:gmatch("%S+") do if nw:sub(1, #w) == w or X.stem(nw):sub(1, #w) == w then hit = true score = score + 3 break end end
			if not hit then
				for dw in pairs(p.desc) do if dw:sub(1, #w) == w then hit = true score = score + 1 break end end
			end
			all = all and hit
		end
		if score >= 100 or all then scored[#scored + 1] = { e = e, s = score, i = i } end
	end
	table.sort(scored, function(a, b) if a.s ~= b.s then return a.s > b.s end return a.i < b.i end)
	for i = 1, math.min(#scored, max or #scored) do out[i] = scored[i].e end
	return out
end
