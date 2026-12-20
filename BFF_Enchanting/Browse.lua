-- Private searches and cart commands stay out of free-text matching. Only checkout places an order.
local ADDON, E = ...
local BFF, T = BFF, BFF.Text
local B = { PAGE_SIZE = 160 } -- soft byte budget for lists, including prompts
E.Browse = B
local L = BFF.L
BFF.AddStrings("frFR", {
	["Local preview. Live !ench replies are enabled."] = "Aperçu local. Les réponses à !ench sont actives.",
	["Local preview. Live !ench replies are paused."] = "Aperçu local. Les réponses à !ench sont suspendues.",
})

function B.Enabled()
	local d = BFF.db
	return E.opt("browse") and d and d.listen.whisper and BFF.Desk.Auto() >= 2 and BFF.Desk.Sells(E.SERVICE)
end

function B.Allowed(name)
	if BFF.Secret(name) or type(name) ~= "string" or name == "" or BFF.IsMe(name) then return false end
	local key = BFF.KeyOf(name)
	return key and not (BFF.db.ignore[key] or (BFF.Customers and BFF.Customers.Blocked(key)))
end

-- Chat can omit the local realm. Keep same-name customers on other realms separate.
function B.FullName(name)
	local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName())
	if realm and not name:find("-", 1, true) then name = name .. "-" .. realm:gsub("%s", "") end
	return name:lower()
end

-- The same inventory drives the whisper menu, the Shopper snapshot and individual detail lookups.
function B.Offered(r)
	return r and not E.isOff(r.key) and (not E.opt("castNow") or (E.canMake(r) or 0) > 0)
end

function B.Inventory()
	local out = {}
	for _, r in ipairs(E.known()) do
		if B.Offered(r) then out[#out + 1] = r end
	end
	return out
end

function B.Hint(lang, linked, room)
	if not B.Enabled() or #E.known() == 0 then return "" end
	local fr = lang == "fr"
	local hint = fr and " (chuchotez !ench)" or " (whisper !ench)"
	if linked then
		local full = fr and " (Lien bloqué ? Chuchotez !ench)" or " (Book won't open? Whisper !ench)"
		if not room or #full <= room then return full end
	end
	return (not room or #hint <= room) and hint or ""
end

local slots = {
	en = { ["2h"] = "2h", offhand = "offhand", bracer = "bracers", neck = "neck" },
	fr = { ["2h"] = "2m", offhand = "main gauche" },
}
local function slotCommand(slot, lang)
	return "!" .. (slots[lang][slot] or E.SLOT_NAME[lang][slot])
end
local function slotCommands(list, lang, skip)
	local have, commands = {}, {}
	for _, r in ipairs(list) do have[r.slot] = true end
	for _, slot in ipairs(E.SLOT_ORDER) do
		if have[slot] and slot ~= skip then commands[#commands + 1] = slotCommand(slot, lang) end
	end
	return commands
end

-- Only repeat the full navigation after an add. Use the same filtered book as !ench.
function B.OtherSlots(list, lang, skip)
	local commands = slotCommands(list, lang, skip)
	if #commands == 0 then return "" end
	return (lang == "fr" and " · Autres pièces : " or " · Other slot commands: ") .. table.concat(commands, " ")
end

local function browseTip(lang)
	return lang == "fr" and " · Autres pièces : !ench" or " · Other slots: !ench"
end

-- One short menu. The rest of the instructions appear as the buyer makes choices.
local function menu(list, lang)
	local fr = lang == "fr"
	local choices = table.concat(slotCommands(list, lang), " ")
	local extras = fr and "!populaire !panier !aide" or "!popular !cart !help"
	return (fr and "Que cherchez-vous ? Choisissez une pièce" or "What are you looking for? Reply with a slot") .. "  ·  " .. choices .. "  ·  " .. extras
end

local function help(list, lang)
	local example = list[1]
	for _, r in ipairs(list) do
		if r.slot == "boots" and r.effect == "agility" then example = r break end
	end
	local cmd = B.Command(example, lang)
	if lang == "fr" then
		return "Essayez " .. cmd .. " puis !ajouter au panier  ·  !panier pour voir vos enchantements  ·  !compos pour le total  ·  !commander pour être invité"
	end
	return "Try " .. cmd .. " then !add to put it in your cart  ·  !cart to view your enchants  ·  !mats for totals  ·  !checkout for an invite"
end

local function popular(list, lang)
	local d, top = E.db(), {}
	for _, r in ipairs(list) do
		if (d.asked[r.key] or 0) > 0 then top[#top + 1] = r end
	end
	if #top == 0 then
		return lang == "fr" and "Pas encore de demandes. Tapez !ench pour parcourir le livre."
			or "No requests yet. Whisper !ench to browse my book."
	end
	table.sort(top, function(a, b)
		local x, y = d.asked[a.key], d.asked[b.key]
		if x ~= y then return x > y end
		return a.key < b.key
	end)
	local line = lang == "fr" and "Favoris - " or "Popular - "
	for i = 1, math.min(5, #top) do
		local nextLine = line .. (i > 1 and ", " or "") .. B.Command(top[i], lang)
		if #nextLine > T.MAX_CHAT then break end
		line = nextLine
	end
	return line
end

local alt = {}
for _, r in ipairs(E.CATALOG) do if r.id then alt[r.id] = r.alt end end
local function matches(r, w)
	if w.key then return r.key == w.key end
	if w.id then return r.id == w.id end
	if w.slot and w.slot ~= r.slot then return false end
	if w.tier and w.tier ~= r.tier then return false end
	local a = r.amount
	if w.effect and w.effect ~= r.effect then
		local other = r.alt or alt[r.id]
		if not other or other.effect ~= w.effect then return false end
		a = other.amount
	end
	return not w.amount or w.amount == a
end

local feminine = { speed = true, absorption = true, haste = true, intellect = true, agility = true,
	strength = true, stamina = true, defense = true, armor = true, health = true, spellpower = true }
local function effectName(r, lang, tier)
	local label = E.describe(E.key("", r.effect, tier or ""), lang)
	if lang == "fr" and tier and feminine[r.effect] then
		label = label:gsub("eur$", "eure"):gsub(" excellent$", " excellente"):gsub(" puissant$", " puissante")
	end
	return label
end

local function statCommand(r, lang)
	local stat = E.SHORT_STAT[lang][r.effect] or effectName(r, lang)
	return slotCommand(r.slot, lang) .. " " .. stat
end

-- The command must work even when the buyer has never opened a menu. Two tiers may
-- grant the same stat, so check for ambiguity before suggesting a numeric bonus.
function B.Command(r, lang)
	local function exact(cmd, named)
		local w = E.read(T.normalize(cmd))
		if not ((w.slot or named) and w.effect and matches(r, w)) then return end
		for _, other in ipairs(E.known()) do
			if other.key ~= r.key and matches(other, w) then return end
		end
		return cmd
	end
	local slot, label = slotCommand(r.slot, lang), effectName(r, lang, r.tier)
	-- A named enchant like Fiery Weapon already includes its slot.
	local named = not r.amount and label:lower():find(slot:sub(2):lower(), 1, true) and exact("!" .. label, true)
	return named or (r.amount and exact(statCommand(r, lang) .. " " .. r.amount))
		or exact(slot .. " " .. label) or ("!" .. r.name)
end

-- Put a bonus before the stat so that the quantity at the end always stands apart.
-- The original browse command stays valid for customers copying it verbatim.
function B.CartName(r, lang, cmd)
	cmd = cmd or B.Command(r, lang)
	if r.amount and cmd == statCommand(r, lang) .. " " .. r.amount then
		local slot = slotCommand(r.slot, lang)
		return slot:sub(2) .. " " .. r.amount .. " " .. statCommand(r, lang):sub(#slot + 2)
	end
	if r.effect == "fiery" and lang == "en" then return "fiery" end
	if r.slot == "weapon" and not r.amount and r.tier == "" then return effectName(r, lang) end
	return cmd:sub(2)
end

-- Keep lists short and page only between complete entries. A long individual
-- entry can use the full chat limit. Only the requested page is whispered.
local function pageOf(parts, head, command, wanted, guide, limit)
	limit = limit or T.MAX_CHAT
	head = head:sub(1, 1):upper() .. head:sub(2)
	local page, start = 1, 1
	while start <= #parts do
		local line, tip = head, guide and guide(start) or ""
		local more = " ... " .. command .. " p" .. (page + 1)
		local i = start
		while i <= #parts do
			local nextLine = line .. (i > start and ", " or "") .. parts[i]
			if i > start and #nextLine + #tip + (i < #parts and #more or 0) > limit then break end
			line, i = nextLine, i + 1
		end
		if page == wanted or i > #parts then
			local tail = i <= #parts and more or ""
			if #line + #tip + #tail > T.MAX_CHAT then tip = "" end
			return line .. tip .. tail, i <= #parts
		end
		page, start = page + 1, i
	end
end

-- Parenthesized amounts keep Shopper from treating a preview as a new shopping list.
local function ingredients(r)
	local parts, linked = {}, false
	for i, m in ipairs(r.reagents) do
		local item = BFF.Mats.ItemLink(m.id)
		if item and #item + 10 <= B.PAGE_SIZE then
			parts[i] = item .. " (x" .. m.count .. ")"
			linked = true
		else
			parts[i] = BFF.Mats.Text({ m }, false)
		end
	end
	return parts, linked
end

local function single(r, lang, q)
	local fr, name = lang == "fr", E.say(r.key, lang)
	local suffix = r.amount and (" (+" .. r.amount .. (r.percent and "%" or "") .. ")") or ""
	local title = q.mats and name or ((E.Link(r.id) or r.name) .. suffix)
	local tip = (fr and "Ajouter : !ajouter · Voir !panier" or "To add: !add · Review !cart") .. browseTip(lang)
	local tail = E.Cart and ("  ·  " .. tip) or ""
	if #title + #tail > T.MAX_CHAT then title = name end
	if #r.reagents == 0 then
		if not q.mats then return title .. tail end
		return fr and "Je n'ai pas encore les composants de cet enchantement."
			or "I haven't scanned the materials for that enchant yet."
	end
	local parts, linked = ingredients(r)
	local items = table.concat(parts, ", ")
	local line = title .. " - " .. items
	if #line + #tail <= T.MAX_CHAT then return line .. tail end
	-- Real item links are much longer on the wire than on screen. Keep the recipe and
	-- both instructions intact. Only a selected recipe can need a second whisper.
	if linked and not q.oneLine then
		if #line <= T.MAX_CHAT then return line, tip end
		local head = fr and "Compos - " or "Mats - "
		if #head + #items <= T.MAX_CHAT then return title .. tail, head .. items end
		local command = (fr and "!compos " or "!mats ") .. B.Command(r, lang):sub(2)
		local page = pageOf(parts, head, command, q.page)
		if q.page > 1 then return page end
		return title .. tail, page
	end
	if linked then items = BFF.Mats.Text(r.reagents, false) end
	if #title + 3 + #items + #tail <= T.MAX_CHAT then return title .. " - " .. items .. tail end
	if #name + 3 + #items + #tail <= T.MAX_CHAT then return name .. " - " .. items .. tail end
	if not q.mats then
		local ask = (fr and " !compos " or " !mats ") .. B.Command(r, lang):sub(2)
		if #title + #ask + #tail <= T.MAX_CHAT then return title .. ask .. tail end
	end
	if #items <= T.MAX_CHAT then return items end
	return fr and "Demandez-moi la liste complète des composants." or "Ask me for the full materials list."
end

-- Combine ranks of a stat and keep different slots apart, including weapon vs. 2H-only enchants.
local function choices(found, w, lang, page, command, mats)
	-- Two tiers can have the same bonus and different materials. Keep them separate.
	local counts, by, groups = {}, {}, {}
	local function bonus(r)
		return E.key(r.slot, r.effect, tostring(r.amount) .. (r.percent and "%" or ""))
	end
	for _, r in ipairs(found) do
		if r.amount then
			local key = bonus(r)
			counts[key] = (counts[key] or 0) + 1
		end
	end
	for _, r in ipairs(found) do
		local amount = r.amount
		local ranked = amount and counts[bonus(r)] == 1
		local label = effectName(r, lang, not ranked and r.tier)
		if not w.slot then
			local slot = E.SLOT_NAME[lang][r.slot]
			label = (ranked and r.effect == w.effect) and slot or (slot .. " " .. label)
		end
		local k = ranked and E.key(r.slot, r.effect, r.percent and "%" or "+") or r.key
		if not by[k] then
			by[k] = { label = label, amounts = {}, index = #groups + 1 }
			groups[#groups + 1] = by[k]
		end
		local g = by[k]
		g[#g + 1] = r
		if amount then g.amounts[#g.amounts + 1] = amount end
	end
	-- Lead with a multi-rank stat so the example shows how to ask for a particular bonus.
	table.sort(groups, function(a, b)
		if (#a > 1) ~= (#b > 1) then return #a > 1 end
		return a.index < b.index
	end)
	local head = (w.slot and E.SLOT_NAME[lang][w.slot] or E.describe(E.key("", w.effect, ""), lang)) .. " - "
	if mats then head = lang == "fr" and "Précisez pour !compos - " or "Narrow down !mats - " end
	local parts, exact = {}, #groups[1] == 1
	for i, g in ipairs(groups) do
		table.sort(g.amounts)
		local text = g.label
		if exact then
			text = B.Command(g[1], lang)
			if g[1].amount and not text:find(" " .. g[1].amount .. "$") then
				text = text .. " (+" .. g[1].amount .. (g[1].percent and "%" or "") .. ")"
			end
		elseif #g.amounts > 0 then
			text = text .. " +" .. table.concat(g.amounts, "/") .. (g[1].percent and "%" or "")
		end
		parts[i] = text
	end
	local addTip = E.Cart and not mats and browseTip(lang)
	local function guide(i)
		local recipe = groups[i][1]
		if addTip then
			return (lang == "fr" and " · Exemple : !ajouter " or " · To add: !add ")
				.. B.CartName(recipe, lang) .. addTip
		end
		if exact then return "" end
		local cmd = B.Command(recipe, lang)
		if mats then cmd = (lang == "fr" and "!compos " or "!mats ") .. cmd:sub(2) end
		return (lang == "fr" and "  ·  Essayez " or "  ·  Try ") .. cmd
	end
	-- Leave the recipe list its usual space when adding the navigation hint.
	local limit = B.PAGE_SIZE + (addTip and #addTip + 10 or 0)
	return pageOf(parts, head, command, page, guide, limit)
end

local root = { ench = true, enchant = true, enchants = true, enchantements = true }
local materials = { mats = true, compos = true, composants = true }
local hot = { popular = true, populaire = true, populaires = true }
local french = { "bottes", "botte", "brassards", "gants", "plastron", "cape", "arme", "main gauche", "2m", "croise",
	"bouclier", "collier", "compos", "composants", "populaire", "populaires", "enchantements", "force", "endu", "vitesse" }

local function query(raw)
	local input = T.normalize(raw):match("^%s*(.-)%s*$")
	local first, rest = input:match("^(%S+)%s*(.*)$")
	if not first then return end
	local prefix, explicit = root[first], first == "enchant" and input
	if prefix then
		input = rest
		first, rest = input:match("^(%S+)%s*(.*)$")
	end
	if not first then return { menu = true } end
	if first == "help" or first == "aide" then return { help = true, fr = first == "aide" } end
	if E.Cart then
		local q = E.Cart.Parse(first, rest, raw)
		if q then return q end
	end
	if hot[first] then return { popular = true } end
	local mats = materials[first]
	if mats then input = rest end
	local page = input:match(" p(%d+)$")
	if page then input = input:gsub(" p%d+$", "") end
	local w = E.read(T.normalize(input))
	local links = E.links(raw)
	if #links == 1 then w.id = links[1].id end
	-- A recipe name pasted in full also specifies the untiered rank, e.g. "Enchant Boots - Agility".
	local full = explicit or input
	if not w.id and (full:match("^enchant ") or full:match("^enchantement ")) then
		local name = T.normalize(full)
		for _, r in ipairs(E.known()) do if T.normalize(r.name) == name then w.key = r.key break end end
		if not w.key then
			for _, r in ipairs(E.CATALOG) do if T.normalize(r.name) == name then w.key = r.key break end end
		end
	end
	-- An unrelated !command followed by a slot or stat still belongs to the normal chat handlers.
	if not (prefix or mats or w.id) then
		local start = E.read(T.normalize(first))
		if not (start.slot or start.effect or start.tier or start.amount or first == "main" or first == "grand") then return end
	end
	local command = (mats and ("!" .. first .. " ") or "!") .. input
	return { wish = w, mats = mats, command = command, page = tonumber(page) or 1 }
end

function B.Find(list, w)
	local found = {}
	if not w or not (w.slot or w.effect or w.id or w.key) then return found end
	for _, r in ipairs(list) do if matches(r, w) then found[#found + 1] = r end end
	if #found == 0 and w.slot == "2h" and w.effect and not (w.id or w.key) then
		-- A named weapon enchant such as Crusader can also be requested for a two-hander.
		w.slot = "weapon"
		for _, r in ipairs(list) do if matches(r, w) then found[#found + 1] = r end end
	end
	return found
end

local function answer(q, list, lang, sender)
	local fr = lang == "fr"
	if q.cart then return E.Cart.Answer(q, list, lang, sender) end
	if #list == 0 then return fr and "Aucun enchantement disponible pour le moment." or "No enchants available right now." end
	if q.menu then return menu(list, lang) end
	if q.help then return help(list, lang) end
	if q.popular then return popular(list, lang) end
	local w = q.wish
	if not (w.slot or w.effect or w.id or w.key) or (#q.command > 65 and not (w.id or w.key)) then
		return fr and "Tapez !ench ou !aide." or "Try !ench or !help."
	end
	local found = B.Find(list, w)
	if #found == 0 then return fr and "Je ne propose pas cet enchantement. Tapez !ench." or "I don't offer that enchant. Whisper !ench for options." end
	if #found == 1 then
		local line, extra = single(found[1], lang, q)
		return line, nil, found[1], extra
	end
	return choices(found, w, lang, q.page, q.command, q.mats)
end

-- Keep only enough history to throttle bursts and duplicate whispers.
local recent, start, n = {}, 0, 0
local REPLY_LIMIT = 12
local function allow(key, text, checkout)
	local now = GetTime()
	local prev = recent[key]
	if prev and (((not checkout or prev.checkout) and now - prev.at < 1) or (prev.text == text and now - prev.at < 5)) then return false end
	if now - start >= 10 then
		for k, v in pairs(recent) do if now - v.at >= 5 then recent[k] = nil end end
		start, n = now, 0
	end
	if n >= REPLY_LIMIT then return false end
	n = n + 1
	recent[key] = { text = text, at = now, checkout = checkout }
	return true
end

-- The test uses exactly the reply a new customer would see, without a sender or a ticket.
local function reply(q, t, list, ticket, sender)
	local lang = BFF.db.replyLang
	if lang ~= "en" and lang ~= "fr" then
		local fr = q.fr or T.hasAny(t, french) or T.hasAny(t, BFF.Parser.french) or (ticket and ticket.lang == "fr")
		lang = fr and "fr" or "en"
	end
	local line, more, recipe, extra = answer(q, list, lang, sender)
	if E.Cart and not q.cart and not q.help then E.Cart.Focus(sender, recipe) end
	if line and #line <= T.MAX_CHAT and (not extra or #extra <= T.MAX_CHAT) then return line, more, extra end
end

local samples = { "!ench", "!boots", "!agi", "!boots agi 7", "!mats boots agi 7", "!popular" }
function B.Preview(text)
	local all = text and (text:lower() == "all" or text:lower() == "tout")
	local commands = samples
	if text and text ~= "" and not all then
		commands = { text:sub(1, 1) == "!" and text or "!" .. text }
	end
	local first = query(commands[1])
	if not first then return false end
	if #E.known() == 0 then
		BFF.Print(L["Open your Enchanting book once so BFF can read your recipes."])
		return true
	end
	local list = B.Inventory()
	if all then
		commands = slotCommands(list, BFF.db.replyLang == "fr" and "fr" or "en")
		table.insert(commands, 1, "!ench")
		commands[#commands + 1] = "!popular"
	end
	BFF.Print(B.Enabled() and L["Local preview. Live !ench replies are enabled."] or L["Local preview. Live !ench replies are paused."])
	for i, command in ipairs(commands) do
		local q = i == 1 and first or query(command)
		local more
		repeat
			local line, nextPage, extra = reply(q, T.normalize(command), list)
			local label = command .. (more and (" p" .. q.page) or "")
			if line then BFF.Print("|cffffd100" .. label .. "|r  " .. line) end
			if extra then BFF.Print(extra) end
			more = all and nextPage
			if more then q.page = q.page + 1 end
		until not more
		if #list == 0 then break end
	end
	return true
end

local function browse(text, sender, whisper)
	local q = query(text)
	if not q then return false end
	if not whisper or not B.Enabled() or not B.Allowed(sender) or #E.known() == 0 then return true end
	local t, key = T.normalize(text), BFF.KeyOf(sender)
	if not allow(B.FullName(sender), t, q.cart == "checkout") then return true end
	local ticket = BFF.queue and BFF.queue:find(key)
	local list = B.Inventory()
	q.oneLine = n >= REPLY_LIMIT -- the last whisper left in the current rate window
	local line, _, extra = reply(q, t, list, ticket, sender)
	if line then BFF.Whisper(sender, line) end
	if extra then
		n = n + 1
		BFF.Whisper(sender, extra)
	end
	if q.menu and E.ShareBook then E.ShareBook(sender, list, true) end
	return true
end
BFF.modules[E.MODULE].browse = browse
BFF.modules[E.MODULE].PreviewBrowse = B.Preview
