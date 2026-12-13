-- Offline tests for the pure logic. Run from the project folder:  lua5.1 tests/run.lua
local function load(path, name, ns)
	local chunk = assert(loadfile(path))
	chunk(name, ns)
end
local core, mage = {}, {}
for _, f in ipairs({ "NS", "Text", "Parser" }) do load("BFF/Core/" .. f .. ".lua", "BFF", core) end
load("BFF/Locales/Words.lua", "BFF", core)
load("BFF/Core/Pricing.lua", "BFF", core)
load("BFF/Core/Queue.lua", "BFF", core)
for _, f in ipairs({ "Data", "Words", "Availability" }) do load("BFF_Mage/" .. f .. ".lua", "BFF_Mage", mage) end

local passed, failed = 0, 0
local function show(v)
	if type(v) ~= "table" then return tostring(v) end
	local parts = {}
	for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. show(x) end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end
local function eq(name, got, want)
	if show(got) == show(want) then passed = passed + 1
	else failed = failed + 1 print("FAIL " .. name .. "\n   got  " .. show(got) .. "\n   want " .. show(want)) end
end

local P, Pr, Q = core.Parser, core.Pricing, core.Queue
-- "portal:SW water:2" for a parsed line list, "-" for nothing
local function read(msg, opts)
	local r = P.parse(msg, opts)
	if not r then return "-" end
	local out = {}
	for _, l in ipairs(r.lines) do
		out[#out + 1] = l.service .. (l.item and (":" .. l.item) or "") .. (l.qty and ("x" .. l.qty) or "")
	end
	if r.invite then out[#out + 1] = "inv" end
	if r.priceQuestion then out[#out + 1] = "price?" end
	if r.thanks then out[#out + 1] = "thanks" end
	return table.concat(out, " ") .. " [" .. r.lang .. "]"
end
local W = { direct = true }

-- ---- text
eq("fold accents", core.Text.normalize("Forgefér, l'eau ÇA"), " forgefer l eau ca ")
eq("links", core.Text.normalize("|cff71d5ff|Hspell:10059|h[Portal: Stormwind]|h|r pls"), " portal stormwind pls ")

-- ---- public requests, English
eq("lf port", read("LF port to SW"), "portal:SW [en]")
eq("another mage offering", read("I can port you to SW if you need"), "-")
eq("wtb portal typo", read("WTB protal darnasus"), "portal:DN [en]")
eq("mage + city", read("any mage for IF?"), "portal:IF [en]")
eq("if as a word", read("anyone know if mage trainers sell runes?"), "-")
eq("port to if", read("need port to if pls"), "portal:IF [en]")
eq("origin", read("LF port to SW from darn"), "portal:SW [en]")
eq("origin: I'm at", read("LF portal to darn, I'm at SW"), "portal:DN [en]")
eq("origin: near", read("port me to sw, im near ironforge", { direct = true }), "portal:SW [en]")
eq("at a place that is no city", read("port to sw at the bank pls"), "portal:SW [en]")
eq("near a place that is no city", read("need port sw near the bank"), "portal:SW [en]")
eq("water amount", read("WTB 2 stacks water"), "waterx2 [en]")
eq("40 water", read("need 40 water pls"), "waterx2 [en]")
eq("level is not an amount", read("lvl 45 need water"), "water [en]")
eq("mixed", read("LF mage port SW + water and food"), "portal:SW water food [en]")
eq("seller advert", read("WTS portals to SW IF Darn, tips welcome"), "-")
eq("group search", read("LFM UBRS need tank and healer, port to SW after"), "-")
eq("warlock", read("LF summon to SW"), "-")
eq("no ask word", read("portal sw"), "-")
eq("water without ask", read("drinking water is good"), "-")
eq("long line", read(string.rep("LF port to SW ", 12)), "-")
eq("dalaran", read("LF portal to Dalaran"), "portal:DAL [en]")
eq("we stand in SW", read("LF port SW or darn", { here = "SW" }), "portal:DN [en]")
eq("prefer what we can open", read("LF port darn or SW", { canOpen = function(c) return c == "SW" end }), "portal:SW [en]")

-- ---- public requests, French
eq("fr portail", read("cherche mage portail Hurlevent svp"), "portal:SW [fr]")
eq("fr forgefer accent", read("Besoin d'un portail pour Forgefér"), "portal:IF [fr]")
eq("fr eau", read("cherche mage pour de l'eau, 3 piles"), "waterx3 [fr]")
eq("fr bouffe", read("qqn a de la bouffe et de l'eau svp ?"), "water food [fr]")
eq("fr vendeur", read("Vends portails Hurlevent Forgefer, pourboire bienvenu"), "-")
eq("fr origine", read("ch portail hurlevent depuis darnassus"), "portal:SW [fr]")
eq("fr fossoyeuse", read("cherche portail Fossoyeuse"), "portal:UC [fr]")

-- ---- whispers
eq("w city only", read("sw", W), "portal:SW [en]")
eq("w if", read("if pls", W), "portal:IF [en]")
eq("w greeting", read("hi up for SW", W), "portal:SW [en]")
eq("w loose", read("yo sw when u can", W), "portal:SW [en]")
eq("w talk still talk", read("bro is undercutting the portal market", W), "-")
eq("w portal no city", read("portal?", W), "portal [en]")
eq("w inv", read("inv", W), "inv [en]")
eq("w price", read("how much?", W), "price? [en]")
eq("w price fr", read("c'est combien ?", W), "price? [fr]")
eq("w bare amount", read("50s", W), "price? [en]")
eq("w thanks", read("merci !", W), "thanks [fr]")
eq("w chatter", read("hello there friend", W), "-")
eq("w talk about portals", read("bro is undercutting the portal market", W), "-")
eq("w talk about a city", read("i was in stormwind all day yesterday lol", W), "-")
eq("w talk about food", read("that food buff was really great", W), "-")
eq("w long request", read("hey can i get a portal when you have time", W), "portal [en]")
eq("w long with city", read("hey mate could you port me to darnassus", W), "portal:DN [en]")
eq("w portal + city no ask", read("portal stormwind for those two hunters standing over by the mailbox", W), "portal:SW [en]")
eq("w fr long", read("salut tu pourrais me faire un portail pour forgefer", W), "portal:IF [fr]")
eq("w water food", read("2 stacks water and food", W), "waterx2 foodx2 [en]")
eq("level read", P.parse("lvl 25 mage water pls").level, 25)

-- ---- availability
local A = { level = 43, faction = "Alliance", known = { [10059] = true, [3561] = true, [5504] = true, [5505] = true, [5506] = true },
	canCast = {} }
eq("sw ready", mage.portalState("SW", A), "ready")
eq("if trainable", mage.portalState("IF", A), "trainable")
eq("darn level", { mage.portalState("DN", A) }, { "level", 50 })
eq("org faction", mage.portalState("OG", A), "faction")
eq("dalaran impossible", mage.portalState("DAL", A), "impossible")
eq("dalaran teleport level", { mage.teleportState("DAL", A) }, { "level", 50 })
A.canCast[10059] = false
eq("no rune", mage.portalState("SW", A), "reagent")
eq("water rank", mage.conjureRank(mage.CONJURE_WATER, A), 3)
eq("rank for lvl 10", mage.rankFor(mage.CONJURE_WATER, A, 10), 2)
eq("rank for lvl 60", mage.rankFor(mage.CONJURE_WATER, A, 60), 3)
eq("food trainable", mage.lineState({ service = "food" }, A), "trainable")
eq("line darn", { mage.lineState({ service = "portal", item = "DN" }, A) }, { "level", 50 })

-- ---- pricing
local portal = { mode = "fixed_tip", amount = 2000 }
local ench = { mode = "mats_tip" }
eq("money", Pr.money(12050), "1g 20s 50c")
eq("money fr", Pr.money(2000, "fr"), "20pa")
eq("parse money", { Pr.parseMoney("1g 20s"), Pr.parseMoney("20s"), Pr.parseMoney("1.5g"), Pr.parseMoney("2po 50pa"), Pr.parseMoney("abc") },
	{ 12000, 2000, 15000, 25000 })
eq("portal phrase", Pr.phrase(portal, "en"), "20s + tip if you like")
eq("portal phrase fr", Pr.phrase(portal, "fr"), "20pa + pourboire si vous voulez")
eq("ench phrase", Pr.phrase(ench, "en"), "your mats, tips welcome")
eq("own mats phrase", Pr.phrase({ mode = "own_mats", amount = 5000 }, "en", 1, 40000), "my mats: 4g 50s")
eq("portal paid with tip", Pr.check(portal, 5000), { status = "paid", required = 2000, tip = 3000, missing = 0 })
eq("portal exact", Pr.check(portal, 2000).tip, 0)
eq("portal short", Pr.check(portal, 500), { status = "short", required = 2000, tip = 0, missing = 1500 })
eq("ench no tip is fine", Pr.check(ench, 0).status, "none")
eq("ench tipped", Pr.check(ench, 10000), { status = "tipped", required = 0, tip = 10000, missing = 0 })
eq("two stacks", Pr.required({ mode = "fixed", amount = 500 }, 2), 1000)
eq("quote total", (Pr.quote({ { cfg = portal }, { cfg = { mode = "fixed", amount = 500 }, qty = 2 }, { cfg = ench } }, "en")), 3000)

-- ---- queue
local q = Q.new()
local a = q:add({ key = "a", stage = "waiting", effort = 60 }, 0)
local b = q:add({ key = "b", stage = "ready", effort = 300 }, 10)
local c = q:add({ key = "c", stage = "ready", effort = 10, tags = { regular = true } }, 20)
eq("waiting never blocks", q:next(30).key, "b")
q:pin(c)
eq("serve next", q:next(30).key, "c")
q:hold(c, true)
eq("hold", q:next(30).key, "b")
q:hold(c, false)
q:setRules({ quickFirst = true })
eq("quick first", q:next(30).key, "c")
q:setRules({ priorityTags = { regular = true } })
eq("priority tag", q:next(30).key, "c")
q:setRules({ priorityTags = { regular = true }, maxWait = 100 })
eq("longest wait guard", q:next(200).key, "b")
q:setRules({})
q:move(c, 1, 30)
eq("drag to front", q:next(30).key, "c")
eq("position", q:position(b, 30), 3)
q:setStage(a, "ready", 40)
eq("ready after mats", q:ordered(40)[2].key, "a")
q:setStage(c, "done")
eq("done leaves", #q:ordered(40), 2)
eq("find skips done", q:find("c"), nil)

-- ---- own words, confidence, cancel, questions, long lines (more in tests/radar.lua)
local function conf(msg, opts) local r = P.parse(msg, opts) return r and (r.cancel and "cancel" or r.question or r.confidence) or "-" end
P.SetUserWords({ "нужен" }, { "ролл" })
eq("own trigger word, cyrillic", read("Нужен portal sw"), "portal:SW [en]")
eq("own ignore word, cyrillic", read("LF port to SW ролл"), "-")
P.SetUserWords({}, {})
eq("sure", conf("LF port to SW"), "sure")
eq("weak", conf("portal stormwind for those two hunters standing over by the mailbox", W), "weak")
eq("cancel en", conf("thx, got one", { hasLead = true }), "cancel")
eq("cancel fr", conf("c'est bon j'ai trouvé", { hasLead = true }), "cancel")
eq("question", conf("where are you?", W), "where")
local cut = core.Text.split(string.rep("|cff71d5ff|Hspell:10059|h[Portal: Stormwind]|h|r ", 8), 255)
eq("split keeps links whole", { #cut, select(2, cut[1]:gsub("|H", "")), select(2, cut[1]:gsub("%]|h|r", "")) }, { 2, 5, 5 })

-- a short yes to the enchant we offered in place of theirs ("the closest I have is +8 int, want that one?")
do
	local yes, no = {}, {}
	for _, m in ipairs({ "yes", "Yes!", "yes please", "yess", "y", "fine", "Fine.", "that's fine", "fine by me", "+8 is fine",
		"yes +8 is fine", "ok", "sure", "yep", "oui", "ouais vas-y", "d'accord" }) do if not P.agrees(m) then yes[#yes + 1] = m end end
	for _, m in ipairs({ "no", "no thanks", "nah", "only +10", "yes but i need +10", "not fine", "non merci", "plutot +10",
		"hi there", "yes i was wondering if you also have a crusader for my sword" }) do if P.agrees(m) then no[#no + 1] = m end end
	eq("agrees: every yes is a yes", yes, {})
	eq("agrees: no, but, only, chatter are not", no, {})
end
print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
