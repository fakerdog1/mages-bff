-- What the addon says for you: templates in English and French with {tokens}, and a send queue that spaces
-- whispers out so a busy minute does not trip the game's flood limit.
local ADDON, ns = ...

-- Tokens: {name} the player, {service} what they get, {price} how it is priced, {dest} a city, {dests} the cities
-- you can open, {offer} everything you sell with prices, {gold} money received, {reason} why something cannot be
-- done, {pos} place in the queue, {other} what we have instead (a link and its stat).
ns.MSG_DEFAULTS = {
	en = {
		invite = "hey {name}, inviting you for {service} - {price}",
		inviteReferred = "hey {name}, {seller} told me you need {service} - inviting you, {price}",
		invitePartial = "hey {name}, {partial} - inviting you, {price}",
		invitePartialParty = "{name}: {partial}, {price}",
		whereTo = "hey {name}, where to? ({dests}) - {price}",
		whereToParty = "where to, {name}? ({dests})",
		whatEnchant = "hey {name}, which enchant do you need? {book} - {price}",
		whatEnchantParty = "which enchant, {name}? {book}",
		whatPiece = "hey {name}, {wish} for which piece? I have it for {pieces} - {price}",
		whatPieceParty = "{wish} for which piece, {name}? ({pieces})",
		whatGuess = "hey {name}, is {service} the one you need? - {price}",
		whatGuessParty = "{name}: is {service} the one you need? {price}",
		inviteGuess = "hey {name}, is {service} the one you need? inviting you - {price}",
		whatCraftParty = "what do you need crafted, {name}?",
		inviteParty = "{name}: {service}, {price}",
		matsHint = "whisper \"link mats\" for a list of mats",
		matsWhat = "got {mats} - what do you need with it?",
		matsWhich = "got {mats} - is it for {options}?",
		farAway = "hey {name}, I'm in {here} - whisper me when you're here and I'll invite you",
		wrongCityParty = "{name}, you're in {zone} and I'm in {here} - can you come over?",
		what = "hey {name}, what do you need? I have {offer}",
		payFirstParty = "{name}: {price}, trade me first please",
		portalUp = "{dest} portal is up, safe travels!",
		thanksParty = "thank you!",
		openingParty = "opening portal to {dest}",
		positionParty = "{name}, you're number {pos}, won't be long",
		noShow = "{name}, I've moved on to the next customer - whisper me when you're here",
		collectParty = "{gold} each before the {dest} portal please, I'll trade you one by one",
		full = "group is full right now {name}, will invite you in a moment",
		priceAnswer = "hey {name}, {offer} - whisper me what you need",
		cannot = "sorry {name}, can't do {service}: {reason}",
		cannotClosest = "sorry {name}, I don't have {service} - the closest I have is {other}, want that one?",
		cannotClosestMany = "sorry {name}, I don't have {service} - the closest I have: {other}, want those?",
		position = "you are number {pos} in my queue, {name}, won't be long",
		ad = "WTS {offer}! /w me what you need",
		busy = "hey {name}, finishing an order, two minutes",
		sellAnswer = "hey {name}, I have {offer}",
		whereAnswer = "I'm in {zone}, {name}",
		canYes = "yes {name}, I can do {service} - {price}",
		canNo = "sorry {name}, can't do {service}: {reason}",
		ready = "{name}, your order is ready",
		readyParty = "{name}, your order is ready",
	},
	fr = {
		invite = "salut {name}, je t'invite pour {service} - {price}",
		inviteReferred = "salut {name}, {seller} m'a dit que tu cherches {service} - je t'invite, {price}",
		invitePartial = "salut {name}, {partial} - je t'invite, {price}",
		invitePartialParty = "{name} : {partial}, {price}",
		whereTo = "salut {name}, tu vas où ? ({dests}) - {price}",
		whereToParty = "tu vas où, {name} ? ({dests})",
		whatEnchant = "salut {name}, quel enchantement veux-tu ? {book} - {price}",
		whatEnchantParty = "quel enchantement, {name} ? {book}",
		whatPiece = "salut {name}, {wish} sur quelle pièce ? je l'ai pour {pieces} - {price}",
		whatPieceParty = "{wish} sur quelle pièce, {name} ? ({pieces})",
		whatGuess = "salut {name}, c'est bien {service} qu'il te faut ? - {price}",
		whatGuessParty = "{name} : c'est bien {service} qu'il te faut ? {price}",
		inviteGuess = "salut {name}, c'est bien {service} qu'il te faut ? je t'invite - {price}",
		whatCraftParty = "qu'est-ce que je te fabrique, {name} ?",
		inviteParty = "{name} : {service}, {price}",
		matsHint = "chuchote \"liste compos\" pour la liste des compos",
		matsWhat = "j'ai bien {mats} - c'est pour quoi ?",
		matsWhich = "j'ai bien {mats} - c'est pour {options} ?",
		farAway = "salut {name}, je suis à {here} - chuchote-moi quand tu y es et je t'invite",
		wrongCityParty = "{name}, tu es à {zone} et moi à {here} - tu peux venir ?",
		what = "salut {name}, il te faut quoi ? j'ai {offer}",
		payFirstParty = "{name} : {price}, échange d'abord stp",
		portalUp = "portail {dest} ouvert, bon voyage !",
		thanksParty = "merci !",
		openingParty = "j'ouvre le portail pour {dest}",
		positionParty = "{name}, tu es numéro {pos}, ce ne sera pas long",
		noShow = "{name}, je passe au client suivant - chuchote-moi quand tu es là",
		collectParty = "{gold} chacun avant le portail {dest} svp, je vous échange un par un",
		full = "groupe plein pour l'instant {name}, je t'invite dans un instant",
		priceAnswer = "salut {name}, {offer} - chuchote-moi ce qu'il te faut",
		cannot = "désolé {name}, je ne peux pas faire {service} : {reason}",
		cannotClosest = "désolé {name}, je n'ai pas {service} - le plus proche que j'ai : {other}, ça te va ?",
		cannotClosestMany = "désolé {name}, je n'ai pas {service} - les plus proches que j'ai : {other}, ça te va ?",
		position = "tu es numéro {pos} dans ma file, {name}, ce ne sera pas long",
		ad = "Vends {offer} ! /w moi ce qu'il vous faut",
		busy = "salut {name}, je finis une commande, deux minutes",
		sellAnswer = "salut {name}, j'ai {offer}",
		whereAnswer = "je suis à {zone}, {name}",
		canYes = "oui {name}, je peux faire {service} - {price}",
		canNo = "désolé {name}, je ne peux pas faire {service} : {reason}",
		ready = "{name}, ta commande est prête",
		readyParty = "{name}, ta commande est prête",
	},
}

-- Quick replies: the short lines you type all day, one click each in the conversation window. The user's own
-- list is db.quick[lang] (up to 6).
ns.QUICK_MAX = 6
ns.QUICK_DEFAULTS = {
	en = { "omw", "one sec", "which city?", "thanks!", "trade me", "come to me pls" },
	fr = { "j'arrive", "une seconde", "quelle ville ?", "merci !", "échange-moi", "viens vers moi stp" },
}
if ns.enchantOnly then
	ns.QUICK_DEFAULTS.en[3], ns.QUICK_DEFAULTS.fr[3] = "which enchant?", "quel enchantement ?"
end
function ns.Quick(lang)
	lang = ns.QUICK_DEFAULTS[lang] and lang or "en"
	local own = ns.db and type(ns.db.quick) == "table" and ns.db.quick[lang]
	local out = {}
	for i = 1, ns.QUICK_MAX do
		local text = type(own) == "table" and own[i] or nil
		if type(own) == "table" and own[i] == "" then text = "" end
		if text == nil then text = ns.QUICK_DEFAULTS[lang][i] end
		if type(text) == "string" and text ~= "" then out[#out + 1] = text end
	end
	return out
end

-- Why something cannot be done, in the customer's language.
local REASON = {
	en = { reagent = "out of reagents", materials = "materials are missing", trainable = "not learned yet",
		level = "I get it at level %d", faction = "that is the other faction's city", impossible = "no mage can do that",
		unknown = "I don't have it", cooldown = "it's on cooldown" },
	fr = { reagent = "je n'ai plus de composants", materials = "il manque des composants", trainable = "je ne l'ai pas encore appris",
		level = "je l'apprends au niveau %d", faction = "c'est une ville de l'autre faction", impossible = "aucun mage ne peut le faire",
		unknown = "je ne l'ai pas", cooldown = "c'est en recharge" },
}
function ns.Reason(state, unlock, lang)
	local t = REASON[lang] or REASON.en
	local s = t[state] or t.unknown
	if state == "level" then s = s:format(tonumber(unlock) or 0) end
	return s
end

-- The template for `key` in `lang`: the player's own text when they wrote one, the default otherwise.
function ns.Msg(key, lang)
	lang = ns.MSG_DEFAULTS[lang] and lang or "en"
	local own = ns.db and ns.db.msg and ns.db.msg[lang] and ns.db.msg[lang][key]
	if type(own) == "string" then return own end
	return ns.MSG_DEFAULTS[lang][key] or ""
end

function ns.Fill(template, vars)
	local s = tostring(template or ""):gsub("{(%w+)}", function(k)
		local v = vars and vars[k]
		if v == nil then return "" end
		return tostring(v)
	end)
	-- a token that came out empty can leave " ." or "()" behind
	s = s:gsub("%(%s*%)", ""):gsub("%s+([%.,])", "%1"):gsub("^%s*[%.,]%s*", ""):gsub("%s%s+", " ")
	s = s:gsub("^%s+", ""):gsub("%s+$", "")
	-- Keep {book} itself a single, intact link. Add the fallback once, after filling
	-- the whole message, even when both {offer} and {book} appear in a template.
	if vars and vars.bookHint and vars.bookHint ~= "" and tostring(template):find("{book}", 1, true)
		and not s:lower():find("!ench", 1, true) and #s + #vars.bookHint <= ns.Text.MAX_CHAT then
		s = (s .. vars.bookHint):gsub("^%s+", "")
	end
	return s
end

-- ---------------------------------------------------------------------------------------------
-- Send queue: one line every 0.6 seconds.
local outbox, pumping = {}, false
ns.sent = {} -- the last lines we sent, newest first (for the log and the tests)

local function sendNow(item)
	table.insert(ns.sent, 1, item)
	while #ns.sent > 40 do table.remove(ns.sent) end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
	if send then pcall(send, item.text, item.kind, nil, item.target) end
end
local function pump()
	local item = table.remove(outbox, 1)
	if not item then pumping = false return end
	sendNow(item)
	C_Timer.After(0.6, pump)
end
-- A line over 255 bytes goes out as several, cut between words and never inside a link or a character.
local function queue(text, kind, target, about)
	if type(text) ~= "string" or text == "" then return end
	for _, piece in ipairs(ns.Text.split(text, 255)) do
		outbox[#outbox + 1] = { text = piece, kind = kind, target = target }
		-- a group line said for someone: the conversation windows file it under them (Chats.lua)
		if about and ns.Chats and ns.Chats.Expect then ns.Chats.Expect(piece, about) end
	end
	if not pumping then
		pumping = true
		pump()
	end
end

function ns.Whisper(name, text) queue(text, "WHISPER", name) end
-- about = who the line is for (a name), "*" for the whole group, or nil when nobody can say.
function ns.GroupSay(text, about)
	if IsInRaid and IsInRaid() then queue(text, "RAID", nil, about)
	elseif IsInGroup and IsInGroup() then queue(text, "PARTY", nil, about) end
end

-- The addon's name behind a few lines, so people who liked the service can find it: "thank you! (via Mage's BFF
-- addon)". Added to the finished text, whatever the player wrote in their own (so never part of the template).
--   * Only behind lines to one customer who asked for something: SIGNS below. The first whisper (the invitation, or
--     the question that stands in for it) carries it; it is sent after the invitation, so it costs no time. Never
--     the advert or any public channel (the game's rules want no advertising by addons).
--   * A customer reads it once a day; in party chat everybody in the group has read it.
--   * Not when it would make a second message of one, nor when the text names the addon already.
-- Off with one tick (Settings > Automation; db.sign = false).
ns.SIGNS = { invite = true, inviteReferred = true, inviteUsual = true, invitePartial = true, whereTo = true, whatEnchant = true, whatPiece = true,
	whatGuess = true, inviteGuess = true, whatCraft = true, thanksParty = true, mats = true, busy = true, ready = true, readyParty = true }
local function signature(name)
	return { en = " (via " .. name .. " addon)", fr = " (via l'addon " .. name .. ")" }
end
local mage, enchant = signature("Mage's BFF"), signature("Enchanter's BFF")
ns.SIGNATURE = ns.enchantOnly and enchant or mage

-- Specific questions and manually shared books identify their own service.
-- For a mixed order, follow the first confirmed item in the invitation.
-- A completed ticket still identifies the service for the thank-you.
local function orderService(t, what)
	if not (t and t.lines) then return end
	local first, open
	for _, line in ipairs(t.lines) do
		first = first or line.service
		if not line.done and line.state == "ready" then
			if what == "mats" and line.service == "enchant" then return "enchant" end
			open = open or line.service
			if what ~= "mats" and line.item and not line.guess then return line.service end
		end
	end
	return open or first
end

-- Shared with the template preview. Never count the preview as a message.
function ns.WithSignature(what, text, lang, t, service)
	local lower = text:lower()
	if lower:find("mage's bff", 1, true) or lower:find("enchanter's bff", 1, true) then return text end
	if what == "whatEnchant" or what == "whatPiece" then service = "enchant"
	elseif what == "whereTo" then service = "portal"
	elseif what == "whatCraft" then service = "craft" end
	service = service or orderService(t, what)
	local suffix = ns.SIGNATURE
	if service == "enchant" then suffix = enchant
	elseif service == "portal" then suffix = mage end
	local out = text .. (suffix[lang] or suffix.en)
	if #out > 255 and #ns.Text.split(out, 255) > #ns.Text.split(text, 255) then return nil end
	return out
end

function ns.Sign(what, text, who, lang, service)
	local db = ns.db
	if not db or db.sign == false or not ns.SIGNS[what] or type(text) ~= "string" or text == "" then return text end
	local t = type(who) == "table" and who or nil
	local name = who
	if t then name = t.name or t.short or t.key end
	local key = ns.KeyOf(name)
	if not key then return text end
	local day = date and date("%Y%m%d") or ""
	if type(db.signed) ~= "table" or db.signed.day ~= day then db.signed = { day = day, who = {} } end
	local seen = db.signed.who
	if seen[key] then return text end
	local out = ns.WithSignature(what, text, lang, t, service)
	if not out then return text end
	seen[key] = true
	if ns.Group and ns.Group.UnitFor(key) then
		for _, t in ipairs(ns.queue and ns.queue.tickets or {}) do
			if ns.Group.UnitFor(t.key) then seen[t.key] = true end
		end
	end
	return out
end

-- A one-line notice for a customer, from a module: BFF.Notify(ticket or name, "ready", { ... }).
-- Opt-in (db.msgOn[key], off by default), once per order and key. In the group it is said in party chat (template
-- key .. "Party" when there is one); otherwise it is whispered, and only when that customer has had no whisper from
-- us this visit (a bare name: at most one every two minutes). Returns true when a line was queued.
local notified = {}
function ns.Notify(who, key, vars)
	key = key or "ready"
	if not (ns.db and ns.db.msgOn and ns.db.msgOn[key]) then return false end
	if ns.db.open == false then return false end
	local t = type(who) == "table" and who or nil
	local name = t and t.name or who
	local id = ns.KeyOf(name)
	if not id or ns.IsMe(name) then return false end
	if not t and ns.queue then t = ns.queue:find(id) end
	local lang = (t and t.lang) or ns.Lang()
	local v = { name = (t and t.short) or ns.FirstName(name) }
	for k, x in pairs(vars or {}) do v[k] = x end
	if t then
		t.told = t.told or {}
		if t.told[key] then return false end
	end
	local clock = GetTime and GetTime() or 0
	if ns.Group and ns.Group.UnitFor(id) then
		local tpl = ns.Msg(key .. "Party", lang)
		if tpl == "" then tpl = ns.Msg(key, lang) end
		if tpl == "" then return false end
		if t then t.told[key] = true end
		ns.GroupSay(ns.Sign("readyParty", (ns.Fill(tpl, v):gsub("[\r\n]+", " ")), t or name, lang), name)
		return true
	end
	local tpl = ns.Msg(key, lang)
	if tpl == "" then return false end
	if t then
		if t.whispered then return false end
		t.whispered, t.told[key] = true, true
	else
		if clock - (notified[id] or -1000) < 120 then return false end
		notified[id] = clock
		local n = 0
		for _ in pairs(notified) do n = n + 1 end
		if n > 60 then notified = { [id] = clock } end
	end
	ns.Whisper(name, ns.Sign("ready", (ns.Fill(tpl, v):gsub("[\r\n]+", " ")), t or name, lang))
	return true
end
