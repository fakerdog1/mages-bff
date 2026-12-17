-- The engine: reads whichever profession window the player opens, keeps the recipes per character and per
-- profession, tracks cooldowns and publishes a small catalogue for the player's other characters.
-- The reading follows BFF_Enchanting/Module.lua (C_TradeSkillUI first, the old list API as a fallback).
local ADDON, X = ...
local BFF = BFF
local L = BFF.L
local call = X.call

BFF.AddStrings("frFR", {
	["BFF read %d recipes from your %s book."] = "BFF a lu %d recettes dans votre livre de %s.",
	["New recipe added to what you sell: %s."] = "Nouvelle recette ajoutée à ce que vous vendez : %s.",
	["Cooldown ready: %s."] = "Temps de recharge terminé : %s.",
	["Cooldown ready on %s: %s."] = "Temps de recharge terminé sur %s : %s.",
})

X.MAX_UNLEARNED, X.MAX_ALT_RECIPES, X.MAX_CHARS, X.MAX_CDS = 400, 500, 12, 40

local function now() return (time and time()) or 0 end
X.now = now

-- Per character: BFFProfCharDB.
--   profs[profID] = { name = , read = , recipes = { [recipeID or "n:Name"] = { name, section, link, desc, reagents = { { id, count,
--     name } }, item = itemID made, makes = how many, learned = false when only listed, cdLen = seconds } } }
--   per recipe key ("171:17573"): off, fee, price, way ("theirs" | "mine" | "stock"), done, asked
--   missed[key] = { n, label }, shelf[itemID] = { price, sold }, cost[itemID] = copper typed by the user,
--   orders = batch orders, opt = switches
local TABLES = { "profs", "off", "fee", "price", "way", "done", "asked", "missed", "shelf", "cost", "orders", "opt" }
local checked -- the saved table looked over last: it is asked for several times per chat line
function X.db()
	local d = BFFProfCharDB
	if d ~= nil and d == checked and d.profs then return d end
	if type(BFFProfCharDB) ~= "table" then BFFProfCharDB = {} end
	for _, k in ipairs(TABLES) do
		if type(BFFProfCharDB[k]) ~= "table" then BFFProfCharDB[k] = {} end
	end
	checked = BFFProfCharDB
	return BFFProfCharDB
end
-- Account-wide: BFFProfDB.chars["Name-Realm"] = { name, seen, profs = { [profID] = { name, list = { { id, n, i } } } },
--   cds = { [key] = { name, prof, ready = epoch seconds, told } } }
function X.me()
	local name = call(UnitName, "player") or "?"
	local realm = call(GetRealmName) or ""
	return tostring(name) .. "-" .. tostring(realm), tostring(name)
end
function X.acct()
	if type(BFFProfDB) ~= "table" then BFFProfDB = {} end
	if type(BFFProfDB.chars) ~= "table" then BFFProfDB.chars = {} end
	local id, name = X.me()
	local c = BFFProfDB.chars[id]
	if type(c) ~= "table" then c = { name = name } BFFProfDB.chars[id] = c end
	if type(c.profs) ~= "table" then c.profs = {} end
	if type(c.cds) ~= "table" then c.cds = {} end
	return BFFProfDB, c
end

-- ---------------------------------------------------------------------------------------------
-- Small game helpers
function X.spellName(id)
	local n = call(C_Spell and C_Spell.GetSpellName, id)
	if type(n) == "string" then return n end
	n = call(GetSpellInfo, id)
	return type(n) == "string" and n or nil
end
function X.icon(e)
	local tex
	if e and e.item then tex = call(C_Item and C_Item.GetItemIconByID, e.item) or call(GetItemIcon, e.item) end
	if not tex and e and e.id then tex = call(C_Spell and C_Spell.GetSpellTexture, e.id) or call(GetSpellTexture, e.id) end
	return tex or X.profInfo(e and e.prof).icon
end
function X.count(id)
	if not id then return nil end
	return tonumber((call((C_Item and C_Item.GetItemCount) or GetItemCount, id)))
end
function X.itemName(id)
	local n = call(C_Item and C_Item.GetItemNameByID, id) or call(GetItemInfo, id)
	return type(n) == "string" and n or nil
end
local function idFromLink(link, kind)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match(kind .. ":(%d+)"))
end
X.idFromLink = idFromLink

-- ---------------------------------------------------------------------------------------------
-- The book: every recipe as the matcher and the tab see it.
--   { key = "171:17573", prof = 171, service = "alchemy", name, desc, id, item, makes, reagents, learned, cdLen, alt }
local book, byKey, mine, bookFrom
function X.forget()
	book = nil
	X.refreshServices()
	if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
end
local function build()
	local saved = X.db().profs
	book, byKey, mine, bookFrom = {}, {}, {}, saved
	local later = {}
	for pid, p in pairs(saved) do
		if not X.SKIP[pid] and type(p) == "table" and type(p.recipes) == "table" then
			local info = X.profInfo(pid, p.name)
			for rid, r in pairs(p.recipes) do
				if type(r) == "table" and type(r.name) == "string" then
					local e = { key = pid .. ":" .. tostring(rid), prof = pid, service = info.service, name = r.name, desc = r.desc, section = r.section,
						id = type(rid) == "number" and rid or nil, item = r.item, link = r.link, makes = math.max(1, tonumber(r.makes) or 1),
						reagents = type(r.reagents) == "table" and r.reagents or {}, learned = r.learned ~= false, cdLen = r.cdLen }
					if e.learned then
						book[#book + 1] = e
						byKey[e.key] = e
						mine[pid] = mine[pid] or {}
						table.insert(mine[pid], e)
					else
						later[#later + 1] = e
					end
				end
			end
		end
	end
	for _, list in pairs(mine) do table.sort(list, function(a, b) return a.name < b.name end) end
	-- what the other characters of this account make
	if X.db().opt.alts ~= false then
		local acct = X.acct()
		local me = X.me()
		for id, c in pairs(acct.chars) do
			if id ~= me and type(c) == "table" and type(c.profs) == "table" then
				for pid, p in pairs(c.profs) do
					local info = X.profInfo(pid, p.name)
					for _, r in ipairs(type(p.list) == "table" and p.list or {}) do
						local key = pid .. ":" .. tostring(r.id or ("n:" .. tostring(r.n)))
						if not byKey[key] and type(r.n) == "string" then
							local e = { key = key, prof = pid, service = info.service, name = r.n, id = r.id, item = r.i, makes = 1,
								reagents = {}, learned = false, alt = c.name or id }
							book[#book + 1] = e
							byKey[key] = e
						end
					end
				end
			end
		end
	end
	for _, e in ipairs(later) do
		if not byKey[e.key] then book[#book + 1] = e byKey[e.key] = e end
	end
end
function X.book()
	if not book or bookFrom ~= X.db().profs then build() end
	return book
end
-- Any entry by key; X.recipe: only a recipe this character has learned.
function X.entry(key) X.book() return key and byKey[key] or nil end
function X.recipe(key)
	local e = X.entry(key)
	return e and e.learned and not e.alt and e or nil
end
function X.own(pid) X.book() return mine[pid] or {} end
-- The professions this character has recipes for, by title.
function X.myProfs()
	X.book()
	local out = {}
	for pid in pairs(mine) do out[#out + 1] = pid end
	table.sort(out, function(a, b) return tostring(X.profTitle(a)) < tostring(X.profTitle(b)) end)
	return out
end
-- Has this character any recipe at all? (X.total() > 0, without counting and sorting: asked for every chat line.)
function X.any()
	X.book()
	for _, list in pairs(mine) do
		if #list > 0 then return true end
	end
	return false
end
function X.total()
	local n = 0
	for _, pid in ipairs(X.myProfs()) do n = n + #X.own(pid) end
	return n
end

-- The services the core prices: one per profession of this character. The table is the module's own, refilled.
X.services = {}
X.MODES = { "mats_tip", "mats_fee", "own_mats", "fixed", "free" }
function X.refreshServices()
	local before = #X.services
	for i = #X.services, 1, -1 do X.services[i] = nil end
	X.has = {}
	for _, pid in ipairs(X.myProfs()) do
		local info = X.profInfo(pid, X.db().profs[pid].name)
		X.services[#X.services + 1] = { id = info.service, prof = pid, title = X.profTitle(pid, X.db().profs[pid].name), icon = info.icon,
			price = { mode = "mats_tip" }, modes = X.MODES, unclear = true, many = true, guesses = true }
		X.has[info.service] = pid
	end
	return #X.services ~= before
end

-- ---------------------------------------------------------------------------------------------
-- Cooldowns, remembered for every character of the account.
function X.setCooldown(e, ready)
	local _, c = X.acct()
	local old = c.cds[e.key]
	if old and math.abs((old.ready or 0) - ready) < 90 then return end
	c.cds[e.key] = { name = e.name, prof = e.prof, ready = ready }
	local n = 0
	for _ in pairs(c.cds) do n = n + 1 end
	while n > X.MAX_CDS do -- the one that has been ready the longest goes
		local oldest
		for k, cd in pairs(c.cds) do if not oldest or cd.ready < c.cds[oldest].ready then oldest = k end end
		c.cds[oldest] = nil
		n = n - 1
	end
end
-- Seconds left on this character's cooldown for a recipe; nil when it has none running.
function X.cooldownLeft(key)
	local _, c = X.acct()
	local cd = c.cds[key]
	local left = cd and (cd.ready - now()) or 0
	return left > 0 and left or nil
end
-- Every tracked cooldown: { who, mine, name, key, left (0 = ready) }, this character first, soonest first.
function X.cooldowns()
	local acct = X.acct()
	local me, out = X.me(), {}
	for id, c in pairs(acct.chars) do
		for key, cd in pairs(type(c.cds) == "table" and c.cds or {}) do
			if type(cd) == "table" and cd.ready then
				out[#out + 1] = { who = c.name or id, mine = id == me, name = cd.name, key = key, left = math.max(0, cd.ready - now()), cd = cd }
			end
		end
	end
	table.sort(out, function(a, b)
		if a.mine ~= b.mine then return a.mine end
		if a.left ~= b.left then return a.left < b.left end
		return tostring(a.name) < tostring(b.name)
	end)
	return out
end
function X.duration(seconds)
	seconds = math.max(0, math.floor(seconds))
	local d, h, m = math.floor(seconds / 86400), math.floor(seconds / 3600) % 24, math.floor(seconds / 60) % 60
	if d > 0 then return d .. "d " .. h .. "h" end
	if h > 0 then return h .. "h " .. m .. "m" end
	return math.max(1, m) .. "m"
end
-- A local notice, once, when a tracked cooldown comes off (switch: opt.cdNotice, on unless turned off).
function X.checkCooldowns()
	local said = 0
	for _, c in ipairs(X.cooldowns()) do
		if c.left <= 0 and not c.cd.told then
			c.cd.told = true
			if X.db().opt.cdNotice ~= false then
				BFF.Print(c.mine and L["Cooldown ready: %s."]:format(c.name) or L["Cooldown ready on %s: %s."]:format(c.who, c.name))
				said = said + 1
			end
		end
	end
	if said > 0 then
		call(BFF.Chime)
		if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
	end
	return said
end

-- ---------------------------------------------------------------------------------------------
-- The catalogue for the other characters: names and numbers only, capped.
function X.publish(pid)
	local acct, c = X.acct()
	c.seen = now()
	local list = {}
	for _, e in ipairs(X.own(pid)) do
		if #list < X.MAX_ALT_RECIPES then list[#list + 1] = { id = e.id, n = e.name, i = e.item } end
	end
	c.profs[pid] = { name = X.db().profs[pid] and X.db().profs[pid].name, list = list }
	local me, n = X.me(), 0
	for _ in pairs(acct.chars) do n = n + 1 end
	while n > X.MAX_CHARS do -- the character not seen for the longest goes
		local oldest
		for id, ch in pairs(acct.chars) do
			if id ~= me and (not oldest or (ch.seen or 0) < (acct.chars[oldest].seen or 0)) then oldest = id end
		end
		if not oldest then break end
		acct.chars[oldest] = nil
		n = n - 1
	end
end
-- The other character that makes this (by key, else by name): its name, or nil.
function X.altFor(key, label)
	local e = X.entry(key)
	if e and e.alt then return e.alt end
	if label then
		local norm = BFF.Text.normalize(label)
		for _, b in ipairs(X.book()) do
			if b.alt and X.prep(b).norm == norm then return b.alt end
		end
	end
	return nil
end

-- ---------------------------------------------------------------------------------------------
-- Reading the profession window

-- The open window: profession id (a number, or "n:Name" when the game gives only a name) and its name.
-- false: it is not our own book (a link, the guild's, an NPC's) or it is Enchanting; nil: the game does not say.
function X.openProf()
	local C = C_TradeSkillUI
	local id, name
	if C then
		if call(C.IsTradeSkillLinked) or call(C.IsTradeSkillGuild) or call(C.IsNPCCrafting) then return false end
		for _, fn in ipairs({ C.GetBaseProfessionInfo, C.GetChildProfessionInfo }) do
			local info = call(fn)
			if not id and type(info) == "table" and info.professionID and info.professionID ~= 0 then
				id = (info.parentProfessionID and info.parentProfessionID ~= 0 and info.parentProfessionID) or info.professionID
				name = info.parentProfessionName or info.professionName
			end
		end
		if not id then
			local line, lname, _, _, _, parent, pname = call(C.GetTradeSkillLine)
			if type(line) == "number" and line ~= 0 then
				id = (type(parent) == "number" and parent ~= 0 and parent) or line
				name = (id == parent and pname) or lname
			end
		end
	end
	if not id then
		local lname = call(GetTradeSkillLine)
		if type(lname) == "string" and lname ~= "" and lname ~= "UNKNOWN" then
			id, name = X.profByName(lname) or ("n:" .. lname), lname
		end
	end
	if not id then return nil end
	if X.SKIP[id] or (type(name) == "string" and name:lower():find("enchant", 1, true)) then return false end
	if type(name) ~= "string" then name = X.profTitle(id) end
	return id, name
end

local function modernReagents(C, id)
	local out = {}
	local schematic = call(C.GetRecipeSchematic, id, false)
	if type(schematic) == "table" and type(schematic.reagentSlotSchematics) == "table" then
		for _, slot in ipairs(schematic.reagentSlotSchematics) do
			local first = type(slot.reagents) == "table" and slot.reagents[1]
			if first and first.itemID and (slot.reagentType == nil or slot.reagentType == 1) then
				out[#out + 1] = { id = first.itemID, count = slot.quantityRequired or 1, name = X.itemName(first.itemID) }
			end
		end
		if #out > 0 then return out, schematic end
	end
	for i = 1, tonumber((call(C.GetRecipeNumReagents, id))) or 0 do
		local name, _, count = call(C.GetRecipeReagentInfo, id, i)
		local itemID = idFromLink(call(C.GetRecipeReagentItemLink, id, i), "item")
		if name or itemID then out[#out + 1] = { id = itemID, count = tonumber(count) or 1, name = name } end
	end
	return out, type(schematic) == "table" and schematic or nil
end
local function modernDescription(C, id)
	local text = call(C.GetRecipeDescription, id) or call(C.GetRecipeDescription, id, {})
	if type(text) ~= "string" or text == "" then
		text = call(C_Spell and C_Spell.GetSpellDescription, id) or call(GetSpellDescription, id)
	end
	return type(text) == "string" and text ~= "" and text or nil
end
-- One recipe in full through the modern API.
local function modernRecipe(C, id, name, section)
	local r = { id = id, name = name, desc = modernDescription(C, id), section = section }
	local schematic
	r.reagents, schematic = modernReagents(C, id)
	r.item = idFromLink(call(C.GetRecipeItemLink, id), "item") or (schematic and schematic.outputItemID)
	if not r.item then
		local out = call(C.GetRecipeOutputItemData, id)
		r.item = type(out) == "table" and out.itemID or nil
	end
	r.makes = tonumber((call(C.GetRecipeNumItemsProduced, id))) or (schematic and tonumber(schematic.quantityMin)) or 1
	local cd = call(C.GetRecipeCooldown, id)
	r.cd = tonumber(cd)
	return r
end
-- Every recipe of the old list API.
local function listRecipes(found)
	local section
	for i = 1, tonumber((call(GetNumTradeSkills))) or 0 do
		local name, kind = call(GetTradeSkillInfo, i)
		if kind == "header" or kind == "subheader" then
			section = type(name) == "string" and name ~= "" and name or nil
		elseif type(name) == "string" then
			local reagents = {}
			for j = 1, tonumber((call(GetTradeSkillNumReagents, i))) or 0 do
				local rname, _, count = call(GetTradeSkillReagentInfo, i, j)
				local itemID = idFromLink(call(GetTradeSkillReagentItemLink, i, j), "item")
				if rname or itemID then reagents[#reagents + 1] = { id = itemID, count = tonumber(count) or 1, name = rname } end
			end
			local link = call(GetTradeSkillRecipeLink, i)
			local desc = call(GetTradeSkillDescription, i)
			found[#found + 1] = { id = idFromLink(link, "enchant") or idFromLink(link, "spell"), name = name, link = link, reagents = reagents, section = section,
				desc = type(desc) == "string" and desc ~= "" and desc or nil, item = idFromLink(call(GetTradeSkillItemLink, i), "item"),
				makes = tonumber((call(GetTradeSkillNumMade, i))) or 1, cd = tonumber((call(GetTradeSkillCooldown, i))) }
		end
	end
end

local function profTable(pid, name)
	local profs = X.db().profs
	if type(profs[pid]) ~= "table" then profs[pid] = { recipes = {} } end
	if type(profs[pid].recipes) ~= "table" then profs[pid].recipes = {} end
	profs[pid].name = name or profs[pid].name
	return profs[pid]
end
local function store(pid, p, r, learned)
	local key = r.id or ("n:" .. r.name)
	local old = p.recipes[key]
	if type(old) == "table" then -- data that came back empty (not loaded yet) does not wipe good data
		if (not r.reagents or #r.reagents == 0) and type(old.reagents) == "table" then r.reagents = old.reagents end
		r.desc, r.item = r.desc or old.desc, r.item or old.item
		r.section = r.section or old.section
		if old.learned ~= false and not r.notOurs then learned = true end
	end
	local link = learned and BFF.Mats.ReadRecipeLink(r.id, r.link, old and old.name == r.name and old.link) or nil
	local cdLen = math.max(tonumber(old and old.cdLen) or 0, tonumber(r.cd) or 0)
	p.recipes[key] = { name = r.name, desc = r.desc, reagents = r.reagents or {}, item = r.item, makes = (r.makes or 1) > 1 and r.makes or nil,
		cdLen = cdLen > 0 and cdLen or nil, section = r.section, link = link }
	if not learned then p.recipes[key].learned = false end
	if learned and r.cd and r.cd > 0 then
		X.setCooldown({ key = pid .. ":" .. tostring(key), name = r.name, prof = pid }, now() + r.cd)
	end
end

-- Reads the open profession window into the saved recipes. Recipes are added and refreshed, never removed (a
-- filtered list shows only part of the book). Returns how many learned recipes were read, and the profession.
function X.Scan()
	local pid, pname = X.openProf()
	if not pid then return 0 end
	local C = C_TradeSkillUI
	local found, unlearned, sections = {}, {}, {}
	local ids = C and call(C.GetAllRecipeIDs)
	if type(ids) == "table" and #ids > 0 then
		for _, id in ipairs(ids) do
			local info = call(C.GetRecipeInfo, id)
			if BFF.NoteDifficulty then BFF.NoteDifficulty(id, info) end
			if type(info) == "table" and type(info.name) == "string" then
				-- ours only when the game says so in so many words; its plain "not learned" also takes back
				-- a recipe that was saved as ours by mistake
				if info.learned == true then found[#found + 1] = modernRecipe(C, id, info.name, BFF.Mats.BookHeading(info, sections))
				else unlearned[#unlearned + 1] = { id = id, name = info.name, notOurs = info.learned == false } end
			end
		end
	else
		listRecipes(found)
	end
	if #found == 0 then return 0, pid end
	local before = #X.own(pid)
	local hadProf = X.db().profs[pid] ~= nil
	local p = profTable(pid, pname)
	for _, r in ipairs(found) do store(pid, p, r, true) end
	-- the link of the whole book, kept for the conversation windows (the game gives it only while it is open)
	local link = call(C and C.GetTradeSkillListLink) or call(GetTradeSkillListLink)
	if type(link) == "string" and link:find("|H", 1, true) then p.bookLink = link end
	-- recipes the game lists that are not learned: kept by name so a request for one is named exactly (capped)
	local n = 0
	for _, r in pairs(p.recipes) do if r.learned == false then n = n + 1 end end
	for _, r in ipairs(unlearned) do
		local old = p.recipes[r.id]
		if old and r.notOurs and old.learned ~= false then
			old.learned = false
			n = n + 1
		elseif not old and n < X.MAX_UNLEARNED then
			r.desc = modernDescription(C, r.id)
			r.item = idFromLink(call(C.GetRecipeItemLink, r.id), "item")
			store(pid, p, r, false)
			n = n + 1
		end
	end
	p.read = now()
	book = nil
	local changed = X.refreshServices()
	X.publish(pid)
	if #X.own(pid) ~= before or not hadProf then
		if before == 0 then BFF.Print(L["BFF read %d recipes from your %s book."]:format(#X.own(pid), X.profTitle(pid, pname))) end
		if changed then BFF.Signal("MODULES_CHANGED") end
	end
	if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
	return #found, pid
end

local scanQueued = false
function X.scanSoon()
	if scanQueued then return end
	if not (C_Timer and C_Timer.After) then X.Scan() return end
	scanQueued = true
	C_Timer.After(0.4, function()
		scanQueued = false
		pcall(X.Scan)
	end)
end

-- A recipe learned just now: added at once from the game's data, window open or not. Its reagents are filled in
-- the next time the window is read.
function X.Learned(id)
	id = tonumber(id)
	local C = C_TradeSkillUI
	local name = id and X.spellName(id)
	if name then
		-- which profession: the game's answer, else a recipe we had listed as not learned, else the open window
		local line, lname, parent = call(C and C.GetTradeSkillLineForRecipe, id)
		local pid = (type(parent) == "number" and parent ~= 0 and parent) or (type(line) == "number" and line ~= 0 and line) or nil
		if not pid then
			for p, t in pairs(X.db().profs) do
				if type(t.recipes) == "table" and t.recipes[id] then pid = p end
			end
		end
		if not pid then
			local open, oname = X.openProf()
			pid, lname = open or nil, oname
		end
		if pid and not X.SKIP[pid] and not name:lower():find("^enchant") then
			local p = profTable(pid, (X.db().profs[pid] and X.db().profs[pid].name) or lname or X.profTitle(pid))
			local old = p.recipes[id]
			if not (old and old.learned ~= false) then
				local section = C and BFF.Mats.BookHeading(call(C.GetRecipeInfo, id), {})
				local r = C and modernRecipe(C, id, name, section) or { id = id, name = name }
				store(pid, p, r, true)
				p.recipes[id].learned = nil
				book = nil
				local changed = X.refreshServices()
				X.publish(pid)
				BFF.Print(L["New recipe added to what you sell: %s."]:format(name))
				if changed then BFF.Signal("MODULES_CHANGED") end
				if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
			end
		end
	end
	X.scanSoon()
end

-- ---------------------------------------------------------------------------------------------
-- Materials
-- How many times the recipe can be made with what is in the bags; nil when its reagents are not known.
function X.canMake(e)
	local n
	for _, r in ipairs(e.reagents or {}) do
		local have = X.count(r.id)
		if not have then return nil end
		local times = math.floor(have / math.max(1, r.count or 1))
		n = n and math.min(n, times) or times
	end
	return n
end
-- What is short for `crafts` makes: { { id, name, need, have } }. `extra[itemID]` = pieces counted on top of the bags.
function X.missing(e, crafts, extra)
	local out = {}
	for _, r in ipairs(e and e.reagents or {}) do
		local need = (r.count or 1) * (crafts or 1)
		local have = (X.count(r.id) or 0) + ((extra and r.id and extra[r.id]) or 0)
		if have < need then out[#out + 1] = { id = r.id, name = r.name or (r.id and X.itemName(r.id)) or "?", need = need, have = have } end
	end
	return out
end
-- The chat link of a recipe or of what it makes.
function X.link(e)
	return BFF.Mats.RecipeLink(e.id, e.link) or BFF.Mats.ItemLink(e.item) or ("[" .. e.name .. "]")
end
