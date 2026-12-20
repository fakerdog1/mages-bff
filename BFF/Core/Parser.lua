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
	cancel = {}, askSell = {}, askWhere = {}, askCan = {}, yes = {}, no = {}, askDirect = {}, advert = {}, askMats = {}, askMatsAlone = {} }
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
	if not t:find("%d") then return nil end -- no number in the line: no level
	for _, w in ipairs(P.words.level) do
		if t:find(w, 1, true) then
			local n = tonumber(t:match(" " .. w .. " ?(%d+) ") or t:match(" (%d+) ?" .. w .. " "))
			if n and n >= 1 and n <= 60 then return n end
		end
	end
	return nil
end

-- The text without its level phrases, so "lvl 45 water" is not read as 45 waters.
function P.withoutLevel(t)
	if not t:find("%d") then return t end
	for _, w in ipairs(P.words.level) do
		if t:find(w, 1, true) then t = t:gsub(" " .. w .. " ?%d+ ", " "):gsub(" %d+ ?" .. w .. " ", " ") end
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
	-- one thing they surely asked for is enough, whatever else in the line is only our guess (that stays marked)
	local clear, named = #req.lines == 0, false
	for _, l in ipairs(req.lines) do
		clear = clear or not l.guess
		named = named or (l.guess and l.item ~= nil and not (l.doubt and not ctx.direct))
	end
	if not clear then
		-- second value: they surely want something of the kind, and only which one is our guess ("LF enchanter +6 stats
		-- chest", we have +4). That may be asked (Desk, guessHow). Not "WTB fiery sword": perhaps a sword.
		return "weak", (named and P.confidence(ctx, { lines = {}, n = #req.lines }) == "sure") or nil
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
	if ctx.direct and (words <= 6 or ctx.n <= 6 * (req.n or #req.lines)) then return "sure" end -- "sw", "2 stacks water and food"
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

-- "link mats", "what mats for crusader?", "mats?": they want the list of materials. Short lines only: our own
-- invitation, read by a customer who runs the addon too, names the words but is no question.
P.MATS_MAX = 12 -- words
function P.asksMats(text)
	local t = T.normalize(tostring(text or ""))
	local n = T.wordCount(t)
	if n == 0 or n > P.MATS_MAX then return false end
	if T.hasAny(t, P.words.askMats) then return true end
	return n == 1 and T.hasAny(t, P.words.askMatsAlone) ~= nil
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
-- ---- names of items
-- "Fiery War Axe", "Crusader's Chain Helm", "Elixir of Demonslaying", "Ironforge Breastplate", "Globe of Water": things
-- people trade or have another profession make, named with the word of a service of ours. P.plain takes that word out
-- of such a name, and leaves the pieces of gear in it ("LF enchanter for my Fiery War Axe": an axe to enchant).
-- It works on the line only when a clashing word or a linked item is in it, so ordinary chat costs nothing.
local function bag(...)
	local out = {}
	for i = 1, select("#", ...) do for w in (select(i, ...)):gmatch("%S+") do out[w] = true end end
	return out
end
-- words that come after the name in items only (nobody enchants a helm, a bag or a potion)
local ITEM_ONLY = bag("helm helmet hat hood cap crown circlet cowl mask visor goggles legs leggings legplates legguards pants trousers kilt",
	"skirt belt girdle cord waistcord waistband waistguard sash shoulder shoulders shoulderpads shoulderguards spaulders pauldrons mantle epaulets",
	"amice plate chain chainmail mail leather cloth silk silvered scale scalemail shirt vest vestments jerkin garb raiment regalia",
	"gown ring rings band loop signet seal trinket talisman idol libram totem knapsack bag pack backpack square tabard",
	"core essence crystal brand blaze blaster retributer wrath arcana devastation infernal tomb knuckles wand bow gun rifle",
	"crossbow longbow arrow arrows bullet bullets shot quiver war waraxe potion potions elixir elixirs flask scroll plans pattern recipe schematic",
	"card ore bar bars essences guard")
-- pieces an enchanter does enchant: an item's name ("fiery gloves"), or the piece the enchant goes on
local PIECES = bag("gloves glove gauntlets handwraps handguards mitts grips boots boot slippers sandals treads sabatons greaves footpads",
	"cloak cape drape shroud bracer bracers wristguards armguards vambraces chest robe robes tunic breastplate chestplate chestguard armor armour",
	"shield buckler necklace amulet choker pendant orb tome")
local WEAPONS = bag("axe axes sword swords mace maces dagger daggers staff staves hammer maul blade blades spear polearm halberd scythe knife",
	"claw claws fist hand saber sabre scimitar longsword broadsword claymore greatsword warhammer battleaxe greataxe cleaver scepter edge slicer")
-- before "of": "wall of water", "fist of revelation"
local OF_THINGS = bag("wall globe breath essence orb vial bottle rune hand eye heart gift mark blessing book manual token sack drums oil")
-- "LF tailor fiery gloves, my mats": the maker says what it is
local MAKERS = { "tailor", "tailors", "blacksmith", "blacksmiths", "bs", "smith", "armorsmith", "weaponsmith", "leatherworker", "leatherworkers",
	"lw", "alchemist", "alch", "engineer", "engi", "crafter", "crafters", "tailleur", "forgeron", "alchimiste", "ingenieur" }
local function thing(w) return ITEM_ONLY[w] or PIECES[w] or WEAPONS[w] end
-- a piece of gear: none of the words for a potion, a recipe or a material
local NOT_GEAR = bag("potion potions elixir elixirs flask scroll plans pattern recipe schematic card ore bar bars essences essence core crystal",
	"leather cloth silk scale plate chain mail war wrath square guard blaze brand tomb")
function P.IsGear(w) return thing(w) and not NOT_GEAR[w] or false end

-- rule.names   the words of the service that are in names of items too, one or two words each ("fiery", "lotus claw")
-- rule.about   (t) -> true when the line is about the service besides: then "fiery sword" is fiery on a sword
-- rule.stat    (t) -> true when the rest of the line asks for something on that piece ("crusader, gloves agi")
-- rule.own     names that go with a piece by themselves ({ ["lotus claw"] = true }: gloves), so a piece says nothing
-- rule.led     words right before the name that settle it ("to ironforge")
-- rule.after / rule.before   more words that make a name of it ("water breathing"; "holy water")
-- Returns the line (normalized, and as typed) without them, and true when "fiery sword" was left standing in doubt.
-- One word as typed, normalized, without its spaces: the same words come back in every line.
local WORD, wordCount = {}, 0
local function plainWord(w)
	local n = WORD[w]
	if n then return n end
	n = T.normalize(w):gsub(" ", "")
	if wordCount >= 4000 then WORD, wordCount = {}, 0 end
	WORD[w], wordCount = n, wordCount + 1
	return n
end
function P.plain(ctx, rule)
	local linked = ctx.raw:find("|Hitem:", 1, true)
	local hit = T.hasAny(ctx.t, rule.names)
	if not linked and not hit then return ctx.t, ctx.raw, false end
	local raw = ctx.raw
	if linked then
		-- a linked item is that item: only the piece it is stays ("[Fiery War Axe]": an axe). What a mage conjures and a
		-- scroll of an enchant are named by their link.
		raw = raw:gsub("|Hitem:[^|]*|h%[(.-)%]|h", function(name)
			if name:find("^Conjured") or name:lower():find("invoqu") or name:find("^Enchant ") or name:find("^Formul[ae]") then return nil end
			local keep = {}
			for w in T.normalize(name):gmatch("%S+") do if PIECES[w] or WEAPONS[w] then keep[#keep + 1] = w end end
			return " " .. table.concat(keep, " ") .. " "
		end)
	end
	local t = linked and T.normalize(raw) or ctx.t
	if not rule.set then -- the first words of the names, once
		rule.set, rule.pair = {}, {}
		for _, n in ipairs(rule.names) do
			local a, b = n:match("^(%S+) (%S+)$")
			if a then rule.pair[a] = rule.pair[a] or {} rule.pair[a][b] = true else rule.set[n] = true end
		end
		rule.later, rule.earlier, rule.leading = bag(rule.after or ""), bag(rule.before or ""), bag(rule.led or "")
	end
	if linked and not T.hasAny(t, rule.names) then return t, raw, false end
	-- On ordinary ASCII lines the normalized tokens have the same boundaries as
	-- the typed words. Only build byte offsets if an item rule could apply.
	if not raw:find("[|\128-\255]") then
		local words, possible = T.scan(t).tok, false
		for i = 1, #words do
			local word = words[i]
			if word == "of" or rule.earlier[word] or rule.later[word] or thing(word) then
				possible = true
				break
			end
		end
		if not possible then return t, raw, false end
	end
	-- the words with their places in the line as typed
	local words = {}
	for a, w, b in raw:gmatch("()([%w\128-\255]+)()") do words[#words + 1] = { at = a, stop = b - 1, w = plainWord(w) } end
	local maker = T.hasAny(t, MAKERS) ~= nil
	local about, doubt, cuts = rule.about and rule.about(t) and true or false, false, {}
	local i = 1
	while i <= #words do
		local w, last = words[i].w, nil
		if words[i + 1] and rule.pair[w] and rule.pair[w][words[i + 1].w] then last = i + 1 elseif rule.set[w] then last = i end
		if last then
			local n, owner = last + 1, w == "crusaders"
			if words[n] and words[n].w == "s" and raw:sub(words[last].stop + 1, words[n].at - 1):find("^[^%s,;/|]+$") then n, owner = n + 1, true end
			local nx = words[n]
			local close = nx and not raw:sub(words[n - 1].stop + 1, nx.at - 1):find("[^%s'%-]")
			local item = false
			local own = rule.own and rule.own[last > i and (w .. " " .. words[last].w) or w]
			if close then
				if ITEM_ONLY[nx.w] or rule.later[nx.w] then item = true
				elseif own then item = false
				elseif PIECES[nx.w] then item = owner or maker or not (about or (rule.stat and rule.stat(T.normalize(raw:sub(nx.at)))))
				elseif WEAPONS[nx.w] then
					item = owner or (maker and not about)
					doubt = doubt or not (item or about)
				end
			end
			-- "girdle of insight", "gauntlets of the scarlet crusader"
			local p = i - 1
			if words[p] and rule.earlier[words[p].w] then item = true end
			for _ = 1, 2 do if words[p] and (words[p].w == "the" or rule.earlier[words[p].w]) then p = p - 1 end end
			if words[p] and words[p].w == "of" and words[p - 1] and (thing(words[p - 1].w) or OF_THINGS[words[p - 1].w]) then item = true end
			if words[i - 1] and rule.leading[words[i - 1].w] then item = false end
			if item then cuts[#cuts + 1] = { words[i].at, (owner and n - 1 or last) } end
			i = last
		end
		i = i + 1
	end
	if #cuts == 0 then return t, raw, doubt end
	for k = #cuts, 1, -1 do raw = raw:sub(1, cuts[k][1] - 1) .. raw:sub(words[cuts[k][2]].stop + 1) end
	return T.normalize(raw), raw, doubt
end

-- ---- "LF enchanter mongoose", "LF port to moonglade"
-- They said which one, in a word we could not read. That is not "LF enchanter": we may not have it, so they are asked
-- and not invited (Desk, approach). Every other word such a line is made of is listed here; what is left over is the
-- one we did not understand. Only looked at when a request came out with nothing named.
local SMALL_TALK, LONG_TALK = bag([[
 a an the to for of on in at by with and or me my mine your ur you u i im we our us it its is are am be been do does did can could would will wont
 that this these those there here where who what whats which when how if not no non yes ya yo hey hi hello heya sup ty thx thanks thank please pls plz pliz plox
 lf lfe lfw lfm wtb wts need needs needed needing want wants wanna wanting looking look search searching seeking buy buying get got give have has having had
 any anyone anybody some someone somebody one ones two few couple several more most other else new old good great best cheap fast quick quickly now asap today soon still
 high low max maxed skilled skill level lvl lv lvls full all every lots lot bunch stuff thing things item items gear piece pieces set weapon weapons wep
 mats mat materials own provide provided bring brought ready self supply supplied tip tips tipping tipped pay paying paid payed well nice nicely generous generously
 gold silver copper money price prices cost costs fee fees free charge offer offering offers around near nearby next close online available avail up able
 pst msg whisper wsp pm dm inv invite invites link linked links list book window trade trading chat general service services services
 sw stormwind if ironforge darn darnassus darna org orgrimmar og tb thunder bluff uc undercity theramore city town bank ah auction house mailbox
 cathedral district quarter mage square keep gate gates harbor front inside outside deeprun tram goldshire crossroads booty bay gadgetzan
 enchant enchants enchanting enchanter enchanters enchantment enchantments ench port portal portals food water
 make making made put add apply help work job jobs sir mate friend man dude guys folks ppl people player players low lowbie alt main twink
 sell selling sells guild really just also too only maybe even very much many pretty kind sort like know knows so but then than because bc btw lol haha xd
 x s t m d ll ve re gz min mins minute minutes sec hour day night morning evening
 cherche recherche besoin qqn quelqu quelqun quelque un une le la les de des du d l a au aux en pour avec sur mon ma mes ton ta tes vos votre je j ai tu t il
 suis est sont qui que quoi ou et dispo svp stp merci salut bonjour bonsoir slt coucou enchanteur enchanteurs enchanteuse enchantement enchantements
 compos composants fournis fournies pourboire po pa contre prix pas cher chere veux voudrais peut peux faire fait hurlevent forgefer banque hv
 alch alchemist tailor tailors blacksmith smith leatherworker lw bs engineer engi jeweler cook crafter crafters tailleur forgeron alchimiste ingenieur
 lmk they them he she his her
]]), {}
for w in pairs(SMALL_TALK) do if #w >= 5 then LONG_TALK[#LONG_TALK + 1] = w end end
-- known(word): the module's own words. Returns the word nobody knows, or nil.
function P.unread(t, known)
	for w in t:gmatch("%S+") do
		if #w > 2 and not w:find("%d") and not SMALL_TALK[w] and not known(w) then
			local slip -- one slip in a word we know ("stormwnd")
			if #w >= 5 then
				for _, k in ipairs(LONG_TALK) do if k:byte(1) == w:byte(1) and T.distance(w, k, 1) <= 1 then slip = true break end end
			end
			if not slip then return w end
		end
	end
	return nil
end

-- ---- "yo fiery, im at if"
-- A whisper counts as an order when it is short. What is counted is the order: not the greeting, where they stand,
-- that they have the materials or that they tip. Returns how many words are left.
local AROUND = bag([[
 yo hey hi hello heya hiya sup oi man bro bruh dude mate friend sir buddy boss salut bonjour bonsoir slt coucou hallo
 im i m am we re at in near by next front of outside inside around on the a my here now right there waiting
 bank ah auction house bridge trade district mailbox fountain gate gates inn city town square quarter
 if ironforge sw stormwind darn darnassus og org orgrimmar uc undercity tb
 have has got ive ve mats mat materials ready own with me and all bring brought
 tip tips tipping ill ll will pay paying can give u you ty thx thanks thank pls plz please svp stp
 je j ai suis a au aux la le les de du des et mes mon ma devant banque hv cote compos pourboire merci
]])
for w in pairs(AROUND) do SMALL_TALK[w] = true end
function P.core(t)
	local n = 0
	for w in t:gmatch("%S+") do
		-- "yooo", "heyyy", "plsss": the same greeting, drawn out
		if not AROUND[w] and not w:find("^%d+[gsc]$") and not AROUND[(w:gsub("(%a)%1+", "%1"))] then n = n + 1 end
	end
	return n
end
-- "nice fiery on that axe", "i already have crusader": talk about a thing, in a whisper that asks for nothing.
local TALK = { "already", "nice", "nicely", "better", "worse", "proc", "procs", "procced", "ty for", "thx for", "thanks for", "thank you for", "sick",
	"awesome", "amazing", "beautiful", "gorgeous", "love", "loving", "grats", "gratz", "gz", "congrats", "had", "did", "was", "were", "looks", "looking good",
	"another guy", "someone else", "somebody else", "other guy", "so much", "sold", "bought", "deja", "merci pour", "mieux", "quelqu un d autre" }

-- What another seller's copy of this addon says to a customer ("hey Anna, inviting you for a portal to Stormwind"):
-- you were shopping, and they answer. Never a request of theirs. Only whole openings: "inviting you, need a port to
-- sw" is a customer who asks you into their group.
local SELLER_SAYS = { "via %a+ ?s? bff addon ", "via l ?addon %a+ ?s? bff ", "^ hey .- inviting you for ", "^ hey .- which enchant do you need ",
	"^ salut .- je t ?invite pour ", "^ salut .- quel enchantement veux ?tu ", "^ sorry %S+ .-can ?t do ", "^ sorry %S+ .-i don ?t have .- the closest i have " }
local function sellerSays(t)
	if not (t:find(" bff ", 1, true) or t:find("^ hey ") or t:find("^ salut ") or t:find("^ sorry ")) then return false end
	for _, p in ipairs(SELLER_SAYS) do if t:find(p) then return true end end
	return false
end

-- In public chat the person asking who needs a free service is the seller.
-- Keep "anyone able to do this for free?" and private replies intact.
local function giveaway(t)
	if not T.hasWord(t, "free") then return false end
	local ask = t:match("^ anyone (.+)") or t:match("^ anybody (.+)")
	if ask then return ask:find("^wants? free ") or ask:find("^needs? free ") end
	if t:find("^ free ") then
		local offer = t:match(" if anyone (.+)") or t:match(" if anybody (.+)")
		return offer and (offer:find("^needs? ") or offer:find("^wants? "))
	end
end

function P.parse(message, opts)
	opts = opts or {}
	if type(message) ~= "string" or message == "" then return nil end
	local direct = opts.direct and true or false
	-- length as the player typed it: an item or enchant link counts as its name, not as its hidden code
	-- (only a line that is too long with its codes needs them taken out to know)
	local long = false
	if not direct and #message > P.PUBLIC_MAX then
		local typed = message:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
		long = #typed > P.PUBLIC_MAX
	end
	local t = T.normalize(message)
	-- the text as typed is only compared with the user's own words
	local raw = (#P.user.ignore > 0 or #P.user.trigger > 0) and T.raw(message) or nil
	if hasOwn(P.user.ignore, t, raw) then return nil end
	-- "LFW [Tailoring] [Enchanting] - can do crusader": another crafter looking for work, in public or whispered to
	-- us. Whatever it lists is what they sell, never an order, for every module.
	if T.hasAny(t, P.words.advert) or sellerSays(t) or (not direct and giveaway(t)) then return nil end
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
	-- askDirect: "do you have", "u got": asking us in a whisper; in public it is mostly said to someone else. The same
	-- for the price of something ("how much for +3 stats chest", with or without a question mark).
	ctx.asks = T.hasAny(t, P.words.ask) ~= nil or triggered
		or (direct and (T.hasAny(t, P.words.askDirect) ~= nil or T.hasAny(t, P.words.price) ~= nil))
		or ctx.question
	ctx.n = direct and P.core(t) or T.wordCount(t) -- how long it is, for the limits of the matchers
	ctx.talk = direct and not ctx.known and not ctx.asks and T.hasAny(t, TALK) ~= nil

	-- (the language and "inv pls" are looked for once the line turns out to be something: most lines are not)
	local lines = {}
	-- "nvm, found a portal" names a service and still cancels: checked before the matchers read it as a request
	if opts.hasLead and not long and P.cancels(t) then
		local req = { lines = lines, level = ctx.level }
		req.lang = T.hasAny(t, P.french) and "fr" or "en"
		req.cancel = true
		req.invite = false
		req.thanks = T.hasAny(t, P.words.thanks) ~= nil
		return req
	end
	for _, m in ipairs(P.matchers) do
		if not long or m.long then m.fn(ctx, lines) end
	end
	if #lines == 0 and not direct then return nil end
	local req = { lines = lines, level = ctx.level }
	req.lang = T.hasAny(t, P.french) and "fr" or "en"
	req.invite = direct and T.hasAny(t, P.words.invite) ~= nil
	if direct then req.question = P.questionOf(t, req.lines) end

	if #req.lines == 0 then
		req.priceQuestion = P.askingPrice(message, t)
		req.thanks = T.hasAny(t, P.words.thanks) ~= nil
		if req.invite or req.priceQuestion or req.thanks or req.question then return req end
		return nil
	end
	req.confidence, req.guessOnly = P.confidence(ctx, req)
	return req
end
