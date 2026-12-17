-- Enchanter's BFF: plugs enchants into the BFF core. This file is the game layer of the module: it reads the
-- recipe book, judges request lines, says what to do next for a ticket and draws the Enchanting tab.
-- The enchant itself is never cast for the user: the customer puts the item in the trade window, the user casts.
local ADDON, E = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["How I sell enchants"] = "Comment je vends mes enchantements", ["Selling: ON"] = "Vente : OUI", ["Selling: OFF"] = "Vente : NON",
	["Their materials, tips only"] = "Leurs compos, pourboire seul", ["Their materials + my fee"] = "Leurs compos + mon tarif",
	["My materials + my fee"] = "Mes compos + mon tarif", ["Free"] = "Gratuit", ["Fee:"] = "Tarif :", ["Customers are told:"] = "On dit aux clients :",
	["Enchant orders now"] = "Commandes d'enchantement en cours",
	["Nobody is waiting for an enchant. Requests in chat land here and on the Desk."] = "Personne n'attend d'enchantement. Les demandes du chat arrivent ici et sur le Comptoir.",
	["has not said which"] = "n'a pas dit lequel", ["not in your book"] = "pas dans votre livre", ["their materials"] = "leurs compos",
	["not here yet"] = "pas encore là", ["your materials: ready"] = "vos compos : prêt", ["you lack:"] = "il vous manque :",
	["and %d more on the Desk"] = "et %d de plus sur le Comptoir", ["My enchants (%d)"] = "Mes enchantements (%d)",
	["Search"] = "Recherche", ["Search like a customer would: 4% speed, crus, 15 agi."] = "Cherchez comme un client : 4% vitesse, crois, 15 agi.",
	["Show"] = "Afficher", ["All"] = "Tous", ["Can cast now"] = "Possible maintenant", ["In my advert"] = "Dans mon annonce", ["Not offered"] = "Non proposés",
	["Sell"] = "Vente", ["Enchant"] = "Enchantement", ["Fee"] = "Tarif", ["My mats"] = "Mes compos", ["Done"] = "Faits", ["Asked"] = "Demandés",
	["In bags"] = "En sacs", ["Materials"] = "Composants", ["Asked for, not in your book:"] = "Demandés, pas dans votre livre :",
	["Click: put its link in the chat line."] = "Clic : met son lien dans la ligne de discussion.",
	["Untick an enchant you know but do not want to sell. Requests for it are then treated like one you cannot do."] = "Décochez un enchantement que vous connaissez mais ne voulez pas vendre. Ses demandes sont alors traitées comme impossibles.",
	["Starred enchants are named, as links, where your advert text has {featured}."] = "Les enchantements étoilés sont cités, en liens, là où votre annonce contient {featured}.",
	["Your fee for this enchant when the customer brings the materials. Empty: the general rule above."] = "Votre tarif pour cet enchantement quand le client apporte les compos. Vide : la règle générale ci-dessus.",
	["Your full price for this enchant when you use your own materials. Empty: the general rule above."] = "Votre prix complet pour cet enchantement avec vos propres compos. Vide : la règle générale ci-dessus.",
	["Times you cast it for a customer."] = "Nombre de fois lancé pour un client.", ["Times it was requested."] = "Nombre de fois demandé.",
	["New enchant added to what you sell: %s."] = "Nouvel enchantement ajouté à ce que vous vendez : %s.",
	["Click: put its link in the chat line. Star: name it in your advert."] = "Clic : met son lien dans la ligne de discussion. Étoile : le citer dans votre annonce.",
	["can cast %d"] = "%d possible(s)", ["no mats"] = "pas de compos",
	["Search like a customer would: 4% speed, crus, 15 agi. Click a row to link it in chat; star the ones your advert should name."] = "Cherchez comme un client : 4% vitesse, crois, 15 agi. Cliquez une ligne pour la lier en discussion ; étoilez celles que votre annonce doit citer.",
	["Enchanting"] = "Enchantement",
	["Enchants"] = "Enchantements",
	["Enchant?"] = "Enchantement ?",
	["Open trade with %s"] = "Ouvrir un échange avec %s",
	["Enchant for %s: %s"] = "Enchantement pour %s : %s",
	["%s wants: %s. They put the item in the bottom slot of the trade window, then you cast %s on it."] = "%s veut : %s. Le client place l'objet dans l'emplacement du bas de la fenêtre d'échange, puis vous lancez %s dessus.",
	["Open your Enchanting book once so BFF can read your recipes."] = "Ouvrez une fois votre livre d'Enchantement pour que BFF puisse lire vos recettes.",
	["%d enchants read from your Enchanting book."] = "%d enchantements lus dans votre livre d'Enchantement.",
	["BFF took %d enchants you do not know out of your book."] = "BFF a retiré de votre livre %d enchantements que vous ne connaissez pas.",
	["BFF read %d enchants from your Enchanting book."] = "BFF a lu %d enchantements dans votre livre d'Enchantement.",
	["have %d"] = "en sac : %d",
	["Material cost:"] = "Coût des compos :", ["Orders and book"] = "Commandes et livre", ["Shopping list"] = "Liste de courses",
	["Prices and options"] = "Prix et options", ["Ask for mats"] = "Demander les compos", ["Link my book"] = "Lier mon livre",
	["Sends one line naming only the materials still missing: in party chat when they are in your group, else in a whisper."] = "Envoie une ligne citant seulement les compos qui manquent encore : en discussion de groupe si le client est dans votre groupe, sinon en chuchotement.",
	["Puts the link of your whole Enchanting book in the chat line, so a customer can browse it."] = "Met le lien de tout votre livre d'Enchantement dans la ligne de discussion, pour que le client le parcoure.",
	["all received"] = "tout reçu", ["missing"] = "il manque",
	["Weapon"] = "Arme", ["Two-handed weapon"] = "Arme à deux mains", ["Chest"] = "Plastron", ["Bracers"] = "Brassards",
	["Gloves"] = "Gants", ["Boots"] = "Bottes", ["Cloak"] = "Cape", ["Shield"] = "Bouclier",
	["which piece?"] = "quelle pièce ?", ["Off-hand"] = "Main gauche", ["Necklace"] = "Collier",
})

local ICON = "Interface\\Icons\\Trade_Engraving"
local SLOT_TITLE = { weapon = "Weapon", ["2h"] = "Two-handed weapon", chest = "Chest", bracer = "Bracers", gloves = "Gloves",
	boots = "Boots", cloak = "Cloak", shield = "Shield", offhand = "Off-hand", neck = "Necklace" }
function E.SlotTitle(r) return L[SLOT_TITLE[r.slot] or "Other"] end

-- A game call that may not exist in this client, or may throw: nil then.
local function results(ok, ...)
	if ok then return ... end
	return nil
end
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	return results(pcall(fn, ...))
end

-- ---------------------------------------------------------------------------------------------
-- The recipes this character knows, kept per character so requests are matched with the book closed.
--   BFFEnchantCharDB.recipes[id or "n:Name"] = { name, link, desc, reagents = { { id, count, name } } }
--   bookExtras holds the other headings (rods, oils, etc.) for sharing only, never for order matching.
local checked -- the saved table that was looked over last: asked for many times per chat line
local function db()
	local d = BFFEnchantCharDB
	if d ~= nil and d == checked and d.recipes then return d end
	if type(BFFEnchantCharDB) ~= "table" then BFFEnchantCharDB = {} end
	if type(BFFEnchantCharDB.recipes) ~= "table" then BFFEnchantCharDB.recipes = {} end
	if type(BFFEnchantCharDB.others) ~= "table" then BFFEnchantCharDB.others = {} end
	if type(BFFEnchantCharDB.star) ~= "table" then BFFEnchantCharDB.star = {} end
	-- per enchant: off (not offered), fee (their mats), price (my mats), done (times cast for a customer),
	-- asked (times requested); missed[key] = { n = , label = } for requests not in the book
	-- opt (the module's own switches), want[key] = enchants to gather materials for, matPrice[itemID] = a typed
	-- price per reagent (at most 80, see E.SetPrice)
	for _, k in ipairs({ "off", "fee", "price", "done", "asked", "missed", "opt", "want", "matPrice", "bookExtras" }) do
		if type(BFFEnchantCharDB[k]) ~= "table" then BFFEnchantCharDB[k] = {} end
	end
	checked = BFFEnchantCharDB
	return BFFEnchantCharDB
end

E.db = db
-- The old "no invite when they name a town I am not in" is a setting of the core now, for every service.
BFF.Listen("READY", function()
	if db().opt.townFilter == false and BFF.db.otherCity == nil then BFF.db.otherCity = "any" end
	db().opt.townFilter = nil
end)
-- The module's own switches. Only the link to the book is on from the start.
local OPT_DEFAULT = { linkBook = true }
function E.opt(k)
	local v = db().opt[k]
	if v == nil then return OPT_DEFAULT[k] end
	return v
end

local known, byKey, byID, knownFrom
local SLOT_RANK = {}
for i, s in ipairs(E.SLOT_ORDER) do SLOT_RANK[s] = i end
-- Readings kept for the session: a recipe is read again only when its name or description changed. Reading them
-- all (some 70 learned, 600+ more the game lists) takes about 90 ms, a freeze you can see, and it used to run
-- after every bag change and every time the book opened.
local readCache, othersRead = {}, {}
local function readOnce(id, name, desc)
	local c = readCache[id]
	if c and c.name == name and c.desc == desc then return c.e or nil end
	local e = E.parseName(name, desc)
	readCache[id] = { name = name, desc = desc, e = e or false }
	return e
end
-- The saved recipes read into E.recipes form (plus id and reagents), in page order.
function E.known()
	-- the saved table is put in place by the game after this file has run: a list built before that is dropped
	local saved = db().recipes
	if known and knownFrom == saved then return known end
	known, byKey, byID, knownFrom = {}, {}, {}, saved
	for id, r in pairs(saved) do
		if type(r) == "table" and type(r.name) == "string" then
			local e = readOnce(id, r.name, r.desc)
			if e and not byKey[e.key] then
				e.id = type(id) == "number" and id or nil
				e.link = r.link
				e.reagents = type(r.reagents) == "table" and r.reagents or {}
				known[#known + 1] = e
				byKey[e.key] = e
				if e.id then byID[e.id] = e end
			end
		end
	end
	-- enchants the game lists that we have not learned join the vanilla catalogue (once each)
	local inCatalog = {}
	for _, c in ipairs(E.CATALOG) do inCatalog[c.key] = c end
	for id, r in pairs(db().others) do
		if saved[id] then
			db().others[id] = nil
		elseif type(r) == "table" and type(r.name) == "string" then
			-- each is read once a session (again only if the game words it differently)
			local seen = othersRead[id]
			local e
			if not (seen and seen.name == r.name and seen.desc == r.desc) then
				othersRead[id] = { name = r.name, desc = r.desc }
				e = E.parseName(r.name, r.desc)
			end
			if e and not inCatalog[e.key] and not byKey[e.key] then
				inCatalog[e.key] = e
				E.CATALOG[#E.CATALOG + 1] = e
				if e.amount then E.AMOUNT[e.key] = e.amount end
			elseif e and e.alt and type(inCatalog[e.key]) == "table" and not inCatalog[e.key].alt then
				-- the game's own words for one we list by name only: what it gives ("Spellblasting": +65 spell power)
				inCatalog[e.key].alt = e.alt
			end
		end
	end
	table.sort(known, function(a, b)
		if a.slot ~= b.slot then return (SLOT_RANK[a.slot] or 99) < (SLOT_RANK[b.slot] or 99) end
		if a.effect ~= b.effect then return a.effect < b.effect end
		return (a.amount or 0) > (b.amount or 0) or ((a.amount or 0) == (b.amount or 0) and a.name < b.name)
	end)
	return known
end
local function recipeOf(key)
	E.known()
	return key and byKey[key] or nil
end
E.recipeOf = recipeOf
local function forget()
	known = nil
	if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
end

-- ---------------------------------------------------------------------------------------------
-- Reading the profession window

local function spellName(id)
	local n = call(C_Spell and C_Spell.GetSpellName, id)
	if type(n) == "string" then return n end
	n = call(GetSpellInfo, id)
	return type(n) == "string" and n or nil
end
local function spellIcon(id)
	if not id then return ICON end
	return call(C_Spell and C_Spell.GetSpellTexture, id) or call(GetSpellTexture, id) or ICON
end
local function itemCount(id)
	local n = call((C_Item and C_Item.GetItemCount) or GetItemCount, id)
	return tonumber(n)
end
local function itemName(id)
	local n = call(C_Item and C_Item.GetItemNameByID, id) or call(GetItemInfo, id)
	return type(n) == "string" and n or nil
end
local function idFromLink(link, kind)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match(kind .. ":(%d+)"))
end

E.call, E.spellName, E.spellIcon, E.itemCount, E.itemName = call, spellName, spellIcon, itemCount, itemName

local function isEnchantingName(name)
	if type(name) ~= "string" then return nil end
	local mine = spellName(E.PROFESSION_SPELLS[1])
	return name == mine or name:lower():find("enchant", 1, true) ~= nil
end

-- true: the open window is our own Enchanting; false: it is something else; nil: the game does not say.
local function enchantingOpen()
	local C = C_TradeSkillUI
	if C then
		if call(C.IsTradeSkillLinked) or call(C.IsTradeSkillGuild) or call(C.IsNPCCrafting) then return false end
		local said
		for _, fn in ipairs({ C.GetBaseProfessionInfo, C.GetChildProfessionInfo }) do
			local info = call(fn)
			if type(info) == "table" and info.professionID and info.professionID ~= 0 then
				if info.professionID == E.PROFESSION_ID or info.parentProfessionID == E.PROFESSION_ID then return true end
				said = false
			end
		end
		local id, name, _, _, _, parent = call(C.GetTradeSkillLine)
		if type(id) == "number" and id ~= 0 then
			return id == E.PROFESSION_ID or parent == E.PROFESSION_ID or isEnchantingName(name) or false
		end
		if said == false then return false end
	end
	local name = call(GetTradeSkillLine)
	if type(name) == "string" and name ~= "" and name ~= "UNKNOWN" then return isEnchantingName(name) and true or false end
	return nil
end

-- The reagents of one recipe through the modern API: { { id = , count = , name = } }.
local function modernReagents(C, id)
	local out = {}
	local schematic = call(C.GetRecipeSchematic, id, false)
	if type(schematic) == "table" and type(schematic.reagentSlotSchematics) == "table" then
		for _, slot in ipairs(schematic.reagentSlotSchematics) do
			local first = type(slot.reagents) == "table" and slot.reagents[1]
			if first and first.itemID and (slot.reagentType == nil or slot.reagentType == 1) then
				out[#out + 1] = { id = first.itemID, count = slot.quantityRequired or 1, name = itemName(first.itemID) }
			end
		end
		if #out > 0 then return out end
	end
	local n = tonumber(call(C.GetRecipeNumReagents, id)) or 0
	for i = 1, n do
		local name, _, count = call(C.GetRecipeReagentInfo, id, i)
		local itemID = idFromLink(call(C.GetRecipeReagentItemLink, id, i), "item")
		if name or itemID then out[#out + 1] = { id = itemID, count = tonumber(count) or 1, name = name } end
	end
	return out
end

-- What the recipe does, in the game's words ("Permanently enchant boots to increase movement speed by 4%").
local function modernDescription(C, id)
	local text = call(C.GetRecipeDescription, id) or call(C.GetRecipeDescription, id, {})
	if type(text) ~= "string" or text == "" then
		text = call(C_Spell and C_Spell.GetSpellDescription, id) or call(GetSpellDescription, id)
	end
	return type(text) == "string" and text ~= "" and text or nil
end

-- Every recipe in an old-style list (the trade skill window or the Craft window of the first game versions).
local function listRecipes(api, found)
	local n = tonumber(call(api.count)) or 0
	local section
	for i = 1, n do
		local name, a, b = call(api.info, i)
		local kind = api.kindThird and b or a
		if kind == "header" or kind == "subheader" then
			section = type(name) == "string" and name ~= "" and name or nil
		elseif type(name) == "string" then
			local reagents = {}
			for j = 1, tonumber(call(api.numReagents, i)) or 0 do
				local rname, _, count = call(api.reagent, i, j)
				local itemID = idFromLink(call(api.reagentLink, i, j), "item")
				if rname or itemID then reagents[#reagents + 1] = { id = itemID, count = tonumber(count) or 1, name = rname } end
			end
			local link = call(api.link, i)
			local id = idFromLink(link, "enchant") or idFromLink(link, "spell")
			local desc = call(api.desc, i)
			if (type(desc) ~= "string" or desc == "") and id then desc = call(GetSpellDescription, id) end
			found[#found + 1] = { id = id, name = name, link = link, section = section, reagents = reagents,
				desc = type(desc) == "string" and desc ~= "" and desc or nil }
		end
	end
end

local function sameReagents(a, b)
	if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then return false end
	for i, x in ipairs(a) do
		local y = b[i]
		if type(x) ~= "table" or type(y) ~= "table" or x.id ~= y.id or x.count ~= y.count then return false end
		if y.name and x.name ~= y.name then return false end -- a name the game had not loaded last time
	end
	return true
end
-- Reads the open profession window into the saved recipes. Recipes are added and refreshed, never removed: a
-- filtered list shows only part of the book. Returns how many enchants were read, and whether anything changed.
-- While the game swaps whose book the window shows (ours, then a linked one of another player, or back), what it
-- says is a mix of both: nothing is read until the swap is over.
local swapping = false
function E.BookSwapping(on) swapping = on and true or false end
local function someoneElses()
	local C = C_TradeSkillUI
	return C ~= nil and (call(C.IsTradeSkillLinked) or call(C.IsTradeSkillGuild) or call(C.IsNPCCrafting)) and true or false
end
function E.Scan()
	if swapping or someoneElses() then return 0 end
	local open = enchantingOpen()
	if open == false then return 0 end
	local found, changed, dropped = {}, false, nil
	local extras, headings, removed = db().bookExtras, {}, {}
	local C = C_TradeSkillUI
	local ids = C and call(C.GetAllRecipeIDs)
	if type(ids) == "table" and #ids > 0 then
		for _, id in ipairs(ids) do
			local info = call(C.GetRecipeInfo, id)
			if BFF.NoteDifficulty then BFF.NoteDifficulty(id, info) end
			-- ours only when the game says so in so many words: a recipe it says nothing about is not known
			if type(info) == "table" and type(info.name) == "string" and info.learned == true then
				found[#found + 1] = { id = id, name = info.name, info = info }
			elseif type(info) == "table" and type(info.name) == "string" then
				-- in our saved book all the same (read wrongly once, or unlearned since): taken out again
				if info.learned == false and db().recipes[id] then
					dropped = dropped or {}
					dropped[#dropped + 1] = id
				elseif info.learned == false and extras[id] then
					removed[#removed + 1] = id
				end
				-- not learned yet: kept as "exists in this game", so a request for it is named exactly. Its
				-- description is asked for once: there are 600+ of them, every time the book opens.
				local old = db().others[id]
				if not (type(old) == "table" and old.name == info.name and old.desc) then
					db().others[id] = { name = info.name, desc = modernDescription(C, id) }
					changed = true
				end
			end
		end
	else
		listRecipes({ count = GetNumTradeSkills, info = GetTradeSkillInfo, numReagents = GetTradeSkillNumReagents,
			reagent = GetTradeSkillReagentInfo, reagentLink = GetTradeSkillReagentItemLink, link = GetTradeSkillRecipeLink,
			desc = GetTradeSkillDescription }, found)
		if #found == 0 and (open == nil or isEnchantingName(call(GetCraftDisplaySkillLine))) then
			listRecipes({ count = GetNumCrafts, info = GetCraftInfo, kindThird = true, numReagents = GetCraftNumReagents,
				reagent = GetCraftReagentInfo, reagentLink = GetCraftReagentItemLink, link = GetCraftItemLink,
				desc = GetCraftDescription }, found)
		end
	end
	-- the window changed hands while we were reading: none of it is kept
	if swapping or someoneElses() then return 0 end
	-- (only with learned recipes in the same list: a list with none of ours is not our book)
	if open and #found > 0 then
		for _, id in ipairs(removed) do extras[id] = nil end
		if E.BookLinkNow then db().bookLink = E.BookLinkNow() or db().bookLink end
	end
	if dropped and #found > 0 then
		for _, id in ipairs(dropped) do db().recipes[id] = nil end
		changed = true
	else
		dropped = nil
	end
	local saved, read = db().recipes, 0
	for _, r in ipairs(found) do
		if r.info then r.desc = modernDescription(C, r.id) end
		-- only what is an enchant on an item: rods, wands and oils are not a service
		local key = r.id or ("n:" .. r.name)
		if readOnce(key, r.name, r.desc) then
			extras[key] = nil
			if r.info then r.reagents = modernReagents(C, r.id) end
			local old = saved[key]
			-- a reagent list or a description that came back empty (data not loaded yet) does not wipe a good one
			if type(old) == "table" then
				if #r.reagents == 0 and type(old.reagents) == "table" then r.reagents = old.reagents end
				r.desc = r.desc or old.desc
			end
			r.link = BFF.Mats.ReadRecipeLink(r.id, r.link, type(old) == "table" and old.name == r.name and old.link)
			-- the same as what we have: left as it is, and nothing is read again
			if not (type(old) == "table" and old.name == r.name and old.link == r.link and old.desc == r.desc and sameReagents(old.reagents, r.reagents)) then
				saved[key] = { name = r.name, link = r.link, desc = r.desc, reagents = r.reagents }
				changed = true
			end
			read = read + 1
		elseif open and not saved[key] then
			-- Only a confirmed Enchanting window may contribute recipes outside the equipment slots.
			local old = extras[key] or {}
			extras[key] = { id = r.id, name = r.name, section = r.section or BFF.Mats.BookHeading(r.info, headings) or old.section,
				link = BFF.Mats.ReadRecipeLink(r.id, r.link, old.name == r.name and old.link) }
			db().others[key] = nil
		end
	end
	if dropped then
		forget()
		BFF.Print(L["BFF took %d enchants you do not know out of your book."]:format(#dropped))
	end
	if read > 0 then
		local before = known and #known or -1
		db().read = (time and time()) or 0
		-- the book as it was: the list stands (rebuilding it and redrawing for nothing was a freeze)
		if changed then
			forget()
			if #E.known() ~= before then
				if before <= 0 then
					BFF.Print(L["BFF read %d enchants from your Enchanting book."]:format(#E.known()))
					BFF.Signal("MODULES_CHANGED") -- the first read is what makes the module usable
				end
			end
		end
	end
	return read, changed
end

local scanQueued = false
local function scanSoon()
	if scanQueued then return end
	if not (C_Timer and C_Timer.After) then E.Scan() return end
	scanQueued = true
	C_Timer.After(0.4, function()
		scanQueued = false
		pcall(E.Scan)
	end)
end

-- A recipe learned just now (from the trainer or a formula): added straight away from the game's spell data, book
-- closed or not. Its reagents are filled in the next time the book is opened.
local function learned(id)
	id = tonumber(id)
	local name = id and spellName(id)
	-- the game's word for it, where it gives one: only a recipe it calls learned
	local info = id and C_TradeSkillUI and call(C_TradeSkillUI.GetRecipeInfo, id)
	if not (type(info) == "table" and info.learned == true) then name = nil end -- no word from the game: the next read of the book decides
	if name then
		local desc = call(C_Spell and C_Spell.GetSpellDescription, id) or call(GetSpellDescription, id)
		desc = type(desc) == "string" and desc ~= "" and desc or nil
		local e = E.parseName(name, desc)
		if e and not db().recipes[id] then
			db().recipes[id] = { name = name, desc = desc, reagents = {} }
			db().others[id] = nil
			db().bookExtras[id] = nil
			forget()
			local label = E.describe(e.key, BFF.Lang())
			BFF.Print(L["New enchant added to what you sell: %s."]:format(label))
		end
	end
	scanSoon()
end
E.Learned = learned

local function recipeLink(id)
	local recipe = id and db().recipes[id]
	return BFF.Mats.RecipeLink(id, recipe and recipe.link)
end
E.Link = recipeLink
-- How many times the enchant can be cast with what is in the bags; nil when the reagents are not known.
local function canMake(recipe)
	local n
	for _, r in ipairs(recipe.reagents or {}) do
		local have = r.id and itemCount(r.id)
		if not have then return nil end
		local times = math.floor(have / math.max(1, r.count or 1))
		n = n and math.min(n, times) or times
	end
	return n
end

E.canMake, E.enchantingOpen = canMake, enchantingOpen

local function knowsEnchanting()
	for _, id in ipairs(E.PROFESSION_SPELLS) do
		for _, fn in ipairs({ IsPlayerSpell, IsSpellKnown, C_SpellBook and C_SpellBook.IsSpellKnown }) do
			if call(fn, id) then return true end
		end
	end
	return false
end

-- ---------------------------------------------------------------------------------------------
-- Judging and describing a request line

local function price()
	local p = BFF.Desk and BFF.Desk.Price and BFF.Desk.Price(E.SERVICE)
	-- the core answers "tips" for a service it has no price for yet; enchants start on the customer's materials
	local own = BFF.db and BFF.db.prices and BFF.db.prices[E.SERVICE]
	return own and p or E.DEFAULT_PRICE
end
E.DEFAULT_PRICE = { mode = "mats_tip" }

-- Who brings the materials for this line: what the customer said, else what the price mode says.
local function customerBrings(line)
	if line.mats == "customer" then return true end
	if line.mats == "seller" then return false end
	return BFF.Pricing.customerMats(price())
end
E.price, E.customerBrings = price, customerBrings

-- The reagents of a recipe we are short of: { { id = , count = , have = , name = } }.
function E.missing(recipe)
	local out = {}
	for _, r in ipairs(recipe and recipe.reagents or {}) do
		local have = r.id and itemCount(r.id)
		if have and have < (r.count or 1) then out[#out + 1] = { id = r.id, count = r.count or 1, have = have, name = r.name } end
	end
	return out
end

-- ready: we know the enchant (and hold the materials when they are ours to bring).
-- materials: we know it but are short of reagents.  unknown: not in our book.
local function verdict(line)
	if line.service ~= E.SERVICE then return "unknown" end
	if not line.item then return #E.known() > 0 and "ready" or "unknown" end
	local recipe = recipeOf(line.item)
	if not recipe then return "unknown" end
	if db().off[line.item] then return "unknown" end -- in the book, but you chose not to sell it
	-- manual: an enchant the user does not invite for on their own (only starred ones are). The matcher sets
	-- line.noAuto for a public request of that kind: the core reads it.
	line.manual = (E.opt("starOnly") and not db().star[line.item]) or nil
	if customerBrings(line) then return "ready" end
	return #E.missing(recipe) > 0 and "materials" or "ready"
end

-- "bracer +7 strength", with the recipe's own number when we know the recipe.
local function say(key, lang)
	local recipe = recipeOf(key)
	return E.describe(key, lang, recipe and recipe.amount, recipe and recipe.percent)
end
-- The enchant of our book nearest to one asked for that we do not have: the same stat on the same piece (a weapon
-- enchant serves a two-hander too), the nearest number, the stronger of two as near. For the reply "sorry, I don't
-- have chest +10 intellect - the closest I have is [Enchant Chest - Superior Intellect] (+8 int)".
-- { key = , text = link and stat } or nil.
local SHORT_STAT = {
	en = { strength = "str", agility = "agi", stamina = "stam", intellect = "int", spirit = "spi", stats = "all stats",
		health = "hp", defense = "def", mana = "mana", armor = "armor", damage = "dmg", healing = "healing",
		spellpower = "spell power", speed = "run speed", allres = "all res" },
	fr = { strength = "force", agility = "agi", stamina = "endu", intellect = "intel", spirit = "esprit", stats = "caracs",
		health = "pv", defense = "déf", mana = "mana", armor = "armure", damage = "dégâts", healing = "soins",
		spellpower = "puissance des sorts", speed = "vitesse", allres = "résist" },
}
E.SHORT_STAT = SHORT_STAT
local function closest(line, lang)
	if not (line and line.service == E.SERVICE and line.item) or recipeOf(line.item) then return nil end
	local slot, effect, tier = E.split(line.item)
	if not effect or effect == "" then return nil end
	local want = tonumber(line.amount) or E.AMOUNT[line.item] or tonumber((tier or ""):match("^%+(%d+)$") or "")
	local best, bestD
	for _, r in ipairs(E.known()) do
		local fits = slot == "" or r.slot == slot or (slot == "2h" and r.slot == "weapon")
		if fits and r.effect == effect and not db().off[r.key] then
			local d = (want and r.amount) and math.abs(r.amount - want) or 1000
			if not best or d < bestD or (d == bestD and (r.amount or 0) > (best.amount or 0)) then best, bestD = r, d end
		end
	end
	if not best then return nil end
	-- no piece named ("do you have +65 sp"): only a number near theirs is worth offering, not a necklace +6
	if slot == "" and not (want and best.amount and bestD <= math.max(2, want * 0.25)) then return nil end
	lang = lang == "fr" and "fr" or "en"
	local name = recipeLink(best.id) or best.name
	local stat
	if best.amount then
		stat = "+" .. best.amount .. (best.percent and "% " or " ") .. (SHORT_STAT[lang][best.effect] or E.describe(E.key("", best.effect, ""), lang))
	end
	return { key = best.key, text = stat and (name .. " (" .. stat .. ")") or name }
end
E.Closest = closest
function E.isOff(key) return db().off[key] and true or false end
-- What the customer reads in the invite. When they named no strength and the enchant comes in several, or we
-- took the nearest we have, the recipe itself is linked so they see exactly which one they will get.
local function describe(line, lang)
	if line.called and not recipeOf(line.item) then return line.called end
	local text = say(line.item, lang)
	if line.vague then
		local recipe = recipeOf(line.item)
		local link = recipe and recipeLink(recipe.id)
		if link then text = text .. " " .. link end
	end
	return text
end
-- What the customer reads in a whisper or in party chat: the enchant we matched as its chat link, so they can
-- click it and see the materials. Without a link (recipe unknown to us, or the game gives none) the words.
local function describeChat(line, lang)
	local recipe = line.item and recipeOf(line.item)
	local link = recipe and recipeLink(recipe.id)
	return link or describe(line, lang)
end
E.describeChat = describeChat
E.say, E.verdict = say, verdict
-- For the matcher: is this an enchant we do not invite for on our own?
function E.holdFor(key)
	return E.opt("starOnly") and recipeOf(key) ~= nil and not db().star[key] or false
end
-- The user took the request on: what was only listed is an order like any other now.
BFF.Listen("CUSTOMER_ACCEPTED", function(t)
	for _, l in ipairs(type(t) == "table" and t.lines or {}) do
		if l.module == E.MODULE then l.noAuto = nil end
	end
end)

-- The short form for the desk: an icon and "Bracer +7 strength". A trailing "?" marks a guess.
local function short(line, lang)
	if not line.item and line.half then
		local what = say(E.key("", line.half.effect, line.half.tier or ""), lang)
		return ICON, what:sub(1, 1):upper() .. what:sub(2) .. ": " .. L["which piece?"]
	end
	if not line.item then return ICON, L["Enchant?"] end
	local recipe = recipeOf(line.item)
	local label = say(line.item, lang)
	label = label:sub(1, 1):upper() .. label:sub(2)
	if recipe and BFF.GivesSkill and BFF.GivesSkill(recipe.id) then label = label .. " " .. BFF.SKILL_UP end
	return spellIcon(recipe and recipe.id), line.guess and (label .. " ?") or label
end

local function reagentText(recipe, withHave)
	local parts = {}
	for _, r in ipairs(recipe.reagents or {}) do
		local name = r.name or (r.id and itemName(r.id)) or (r.id and ("#" .. r.id)) or "?"
		local s = (r.count or 1) .. " " .. name
		if withHave then
			local have = r.id and itemCount(r.id)
			if have then
				s = s .. "  " .. (have >= (r.count or 1) and "|cff40e659" or "|cffff9919") .. "(" .. L["have %d"]:format(have) .. ")|r"
			end
		end
		parts[#parts + 1] = s
	end
	return parts
end

-- ---------------------------------------------------------------------------------------------
-- Carrying a ticket out

local function enchantLines(t)
	local out = {}
	for _, l in ipairs(BFF.Desk.Open(t)) do
		if l.service == E.SERVICE and l.module == E.MODULE then out[#out + 1] = l end
	end
	return out
end

-- The next step for this ticket: open a trade, because the customer must put the item in the trade window.
-- With a trade already open there is nothing for the button to do: the user casts the enchant by hand.
local function step(t)
	local l = enchantLines(t)[1]
	if not l then return nil end
	local what = say(l.item, BFF.Lang()) .. (l.guess and " ?" or "")
	local recipe = recipeOf(l.item)
	if TradeFrame and TradeFrame.IsShown and TradeFrame:IsShown() then
		return { kind = "idle", icon = spellIcon(recipe and recipe.id), text = L["Enchant for %s: %s"]:format(t.short, what) }
	end
	return { kind = "trade", icon = spellIcon(recipe and recipe.id), service = E.SERVICE,
		text = L["Open trade with %s"]:format(t.short) .. "  -  " .. what }
end

-- Enchants cast since the trade window opened: { recipe key, ... }. An enchant on a trade slot only lands when
-- the trade completes, so they are counted as served in onTradeGiven and thrown away when a new trade opens.
local casts = {}
local function onCast(unit, _, spellID)
	if unit ~= "player" or not spellID then return end
	E.known()
	local recipe = byID[spellID]
	if not recipe then
		-- recipes saved by name only (old list API): compare the names
		local name = spellName(spellID)
		for _, r in ipairs(known) do
			if not r.id and name and (r.name == name or r.name:find(name, 1, true)) then recipe = r break end
		end
	end
	if recipe then
		casts[#casts + 1] = recipe.key
		BFF.Signal("DESK_CHANGED") -- the button moves on to the next enchant, or to accepting the trade
	end
end
-- How many times each enchant was cast in the open trade: { [key] = n }.
function E.CastsThisTrade()
	local n = {}
	for _, key in ipairs(casts) do n[key] = (n[key] or 0) + 1 end
	return n
end

-- The trade with this customer completed: the enchants cast during it are done. A cast that is not the one on
-- the ticket (we guessed, they wanted another) still closes one open enchant line, under its real name.
local function onTradeGiven(t)
	-- the materials the customer handed over in this trade count for their order
	if E.onReceived then pcall(E.onReceived, t) end
	if #casts == 0 then return end
	local left = {}
	for _, key in ipairs(casts) do
		local hit
		for _, l in ipairs(t.lines) do
			if l.service == E.SERVICE and not l.done and l.item == key then hit = l break end
		end
		db().done[key] = (db().done[key] or 0) + 1
		if hit then
			if E.consume then pcall(E.consume, t, hit) end
			hit.done = true
		else left[#left + 1] = key end
	end
	for _, key in ipairs(left) do
		for _, l in ipairs(t.lines) do
			-- (not a line their materials in this very trade put on the order: that one is for the next trade)
			if l.service == E.SERVICE and not l.done and not l.fresh then
				l.item = key
				if E.consume then pcall(E.consume, t, l) end
				l.done, l.guess, l.state = true, nil, "ready"
				break
			end
		end
	end
	casts = {}
end

-- When a trade opens with a customer who ordered an enchant: one line in chat saying what to cast.
local function onTradeShow()
	casts = {}
	if E.OnTradeOpened then pcall(E.OnTradeOpened) end
	local function hint()
		local tr = BFF.Trade and BFF.Trade.Current and BFF.Trade.Current()
		local t = tr and tr.ticket
		if not t then return end
		for _, l in ipairs(enchantLines(t)) do
			local recipe = recipeOf(l.item)
			if recipe then
				BFF.Print(L["%s wants: %s. They put the item in the bottom slot of the trade window, then you cast %s on it."]
					:format(t.short, say(l.item, BFF.Lang()) .. (l.guess and " ?" or ""), recipe.name))
			end
		end
	end
	if C_Timer and C_Timer.After then C_Timer.After(0.3, function() pcall(hint) end) else pcall(hint) end
end

-- "enchants (your mats, tips welcome)"
local function offer(lang)
	if not (BFF.Desk.Sells(E.SERVICE) and #E.known() > 0) then return "" end
	-- "advertise only what I can cast now": with no materials for anything, enchants are not in the advert
	if E.opt("castNow") then
		local any = false
		for _, r in ipairs(E.known()) do any = any or (not db().off[r.key] and (canMake(r) or 0) > 0) end
		if not any then return "" end
	end
	-- the advert names the book as a clickable link (the one saved the last time the book was open), so a customer
	-- can browse every enchant; without a saved link it is the plain word
	local book = E.opt("linkBook") ~= false and E.BookLink and E.BookLink() or nil
	local text = (book or (lang == "fr" and "enchantements" or "enchants")) .. " (" .. BFF.Pricing.phrase(price(), lang) .. ")"
	return text .. (E.Browse and E.Browse.Hint(lang, book, BFF.Text.MAX_CHAT - #text) or "")
end

-- ---------------------------------------------------------------------------------------------
-- The Enchanting tab: what the book holds, by slot, with the reagents of each enchant.
-- An enchant with its own fee (their materials) or its own price (your materials) is charged that; the others
-- follow the service's price mode.
local function priceOf(line)
	local key = line.item
	if not key then return nil end
	if customerBrings(line) then
		local fee = db().fee[key]
		if fee and fee > 0 then return { mode = "mats_fee", amount = fee } end
		-- The customer chose the first of two offers. The seller's usual materials fee no longer applies.
		if line.mats == "customer" and E.opt("twoOffers") and price().mode == "own_mats" then
			return { mode = "mats_tip" }
		end
	else
		local own = db().price[key]
		if own and own > 0 then return { mode = "fixed", amount = own } end
		-- our materials and their cost is known (Auctionator, or typed prices): the cost plus our fee
		local p = price()
		local cost = p.mode ~= "free" and E.Cost and E.Cost(recipeOf(key))
		if cost then
			local fee = (p.mode == "own_mats" and tonumber(p.amount) or tonumber(E.opt("ownFee")) or 0)
			local Pr = BFF.Pricing
			return { mode = "fixed", amount = cost + (Pr and Pr.scale and Pr.scale(fee) or fee), placed = true } -- the place moves the fee, never the materials
		end
	end
	return nil
end
-- Every new request is counted: what sells, and what people ask for that is not in the book.
local function count(t)
	for _, l in ipairs(t and t.lines or {}) do
		if l.service == E.SERVICE and l.item then
			if recipeOf(l.item) then
				db().asked[l.item] = (db().asked[l.item] or 0) + 1
			else
				local m = db().missed[l.item] or { n = 0 }
				m.n, m.label = m.n + 1, E.describe(l.item, BFF.Lang())
				db().missed[l.item] = m
			end
		end
	end
end
BFF.Listen("NEW_REQUEST", function(t) pcall(count, t) end)

-- Search on top; each row: star (featured in the advert), what it is, how many you can cast with your bags, its
-- reagents. A click puts the enchant's link in the chat line; the tooltip is the game's own, plus what you hold.
local page = { rows = {}, orders = {}, filter = "", show = "all" }
local ROW_H = 22
local UI = BFF.UI
local Pr = BFF.Pricing

-- now = true: only those the bags hold the materials for ("advertise only what I can cast now").
local function featured(now)
	local out = {}
	for _, r in ipairs(E.known()) do
		if db().star[r.key] and not db().off[r.key] and (not now or (canMake(r) or 0) > 0) then out[#out + 1] = r end
	end
	return out
end
E.Featured = featured

local function linkToChat(recipe)
	local link = recipeLink(recipe.id) or ("[" .. recipe.name .. "]")
	if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() and ChatEdit_InsertLink then
		ChatEdit_InsertLink(link)
	elseif ChatFrame_OpenChat then
		ChatFrame_OpenChat(link)
	else
		BFF.Print(link)
	end
end

E.linkToChat, E.reagentText, E.page = linkToChat, reagentText, page
local function tipOn(frame, title, text)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- An amount of money; empty = none. store(copper or nil). Where there is room (width nil) it is three fields,
-- gold, silver and copper; in a list row (a width given) the amount is shown and a click opens the three fields.
local function moneyBox(parent, width, store)
	local UI = BFF.UI
	local function keep(copper)
		store((copper and copper > 0) and copper or nil)
		UI.Refresh()
	end
	if width then return UI.MoneyButton(parent, width, keep) end
	local m = UI.MoneyBox(parent, keep, function() UI.Refresh() end)
	m.Show_ = function(copper) m:SetCopper(copper) end
	return m
end

E.tipOn, E.moneyBox = tipOn, moneyBox
-- Columns of the list, left edges.
local COL = { offer = 2, star = 24, icon = 44, name = 68, fee = 268, price = 338, done = 408, asked = 452, can = 500, mats = 580 }

local function makeRow(child, i)
	local row = UI.Row(child, ROW_H, i)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
	row:SetPoint("RIGHT")
	row.offer = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.offer:SetSize(20, 20)
	row.offer:SetPoint("LEFT", COL.offer, 0)
	row.offer:SetScript("OnClick", function(self)
		db().off[row.recipe.key] = (not self:GetChecked()) or nil
		BFF.Signal("DESK_CHANGED")
		UI.Refresh()
	end)
	row.star = CreateFrame("Button", nil, row)
	row.star:SetSize(16, 16)
	row.star:SetPoint("LEFT", COL.star, 0)
	row.star.tex = row.star:CreateTexture(nil, "ARTWORK")
	row.star.tex:SetAllPoints()
	row.star.tex:SetTexture("Interface\\Common\\ReputationStar")
	row.star.tex:SetTexCoord(0, 0.5, 0, 0.5)
	row.star:SetScript("OnClick", function()
		local key = row.recipe.key
		db().star[key] = (not db().star[key]) or nil
		UI.Refresh()
	end)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", COL.icon, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	row.name:SetPoint("LEFT", COL.name, 0)
	row.name:SetWidth(COL.fee - COL.name - 8)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.fee = moneyBox(row, 62, function(c) db().fee[row.recipe.key] = c end)
	row.fee:SetPoint("LEFT", COL.fee + 4, 0)
	row.price = moneyBox(row, 62, function(c) db().price[row.recipe.key] = c end)
	row.price:SetPoint("LEFT", COL.price + 4, 0)
	local function cell(x, w, font)
		local fs = row:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
		fs:SetPoint("LEFT", x, 0)
		fs:SetWidth(w)
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		return fs
	end
	row.done = cell(COL.done, 40)
	row.asked = cell(COL.asked, 44)
	row.can = cell(COL.can, 76, "GameFontNormalSmall")
	row.mats = cell(COL.mats, 100, "GameFontDisableSmall")
	row.mats:SetPoint("RIGHT", -8, 0)
	row:SetScript("OnMouseUp", function(self) if self.recipe then linkToChat(self.recipe) end end)
	row:SetScript("OnEnter", function(self)
		local r = self.recipe
		if not r then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if not (r.id and GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, r.id)) then
			GameTooltip:SetText(r.name)
			if r.desc then GameTooltip:AddLine(r.desc, 1, 1, 1, true) end
		end
		GameTooltip:AddLine(" ")
		for _, line in ipairs(reagentText(r, true)) do GameTooltip:AddLine(line, 0.8, 0.8, 0.8) end
		local cost = E.Cost and E.Cost(r)
		if cost then GameTooltip:AddLine(L["Material cost:"] .. " " .. BFF.Coins(cost), 1, 0.82, 0) end
		GameTooltip:AddLine(L["Click: put its link in the chat line."], 0.5, 0.5, 0.5, true)
		GameTooltip:Show()
	end)
	return row
end

local SHOWS = { "all", "can", "star", "off" }
local function listed()
	local list = page.filter ~= "" and E.search(page.filter, E.known(), 300) or E.known()
	if page.show == "all" then return list end
	local out = {}
	for _, r in ipairs(list) do
		local keep = (page.show == "can" and (canMake(r) or 0) > 0) or (page.show == "star" and db().star[r.key])
			or (page.show == "off" and db().off[r.key])
		if keep then out[#out + 1] = r end
	end
	return out
end

local function drawList()
	local list = listed()
	if not page.child then
		page.child = CreateFrame("Frame", nil, page.scroll)
		page.scroll:SetScrollChild(page.child)
	end
	local width = (page.scroll.GetWidth and page.scroll:GetWidth()) or 0
	page.child:SetSize(width > 50 and width or 640, math.max(10, #list * ROW_H + 4))
	for i, recipe in ipairs(list) do
		local row = page.rows[i] or makeRow(page.child, i)
		page.rows[i] = row
		row.recipe = recipe
		local off = db().off[recipe.key]
		row.offer:SetChecked(not off)
		row.icon:SetTexture(spellIcon(recipe.id))
		row.icon:SetDesaturated(off and true or false)
		local label = say(recipe.key, BFF.Lang())
		label = label:sub(1, 1):upper() .. label:sub(2)
		row.name:SetText(off and ("|cff808080" .. label .. "|r") or label)
		row.fee.Show_(db().fee[recipe.key])
		row.price.Show_(db().price[recipe.key])
		local d, a = db().done[recipe.key] or 0, db().asked[recipe.key] or 0
		row.done:SetText(d > 0 and ("x" .. d) or "|cff606060-|r")
		row.asked:SetText(a > 0 and tostring(a) or "|cff606060-|r")
		local n = canMake(recipe)
		if n == nil then row.can:SetText("")
		elseif n > 0 then row.can:SetText("|cff40e659" .. L["can cast %d"]:format(n) .. "|r")
		else row.can:SetText("|cff808080" .. L["no mats"] .. "|r") end
		row.mats:SetText(table.concat(reagentText(recipe, false), ", "))
		row.star.tex:SetDesaturated(not db().star[recipe.key])
		row.star.tex:SetAlpha(db().star[recipe.key] and 1 or 0.35)
		row:Show()
	end
	for i = #list + 1, #page.rows do page.rows[i]:Hide() end
end

-- The enchant orders open right now, across all customers: { t = , line = }.
local function openOrders()
	local out = {}
	for _, t in ipairs(BFF.Desk.Queue()) do
		if t.stage ~= "done" then
			for _, l in ipairs(t.lines) do
				if l.service == E.SERVICE and not l.done then out[#out + 1] = { t = t, line = l } end
			end
		end
	end
	return out
end
E.OpenOrders = openOrders

local ORDER_ROWS = 4
local function buildPage(f)
	page.frame = f
	page.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
	page.empty:SetPoint("CENTER", 0, 20)
	page.empty:SetWidth(460)
	page.empty:SetText(L["Open your Enchanting book once so BFF can read your recipes."])
	local body = CreateFrame("Frame", nil, f)
	body:SetPoint("TOPLEFT", 0, -26)
	body:SetPoint("BOTTOMRIGHT")
	page.body = body
	-- the tab has three views, so the first one stays what it was: orders and the book
	page.views, page.view, page.tabs = { book = body }, "book", {}
	if E.BuildViews then E.BuildViews(f, page) end
	local x = 0
	for _, v in ipairs({ { "book", L["Orders and book"] }, { "shop", L["Shopping list"] }, { "prices", L["Prices and options"] } }) do
		if page.views[v[1]] then
			local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
			b:SetSize(150, 20)
			b:SetPoint("TOPLEFT", x, 0)
			b.id, b.label = v[1], v[2]
			b:SetScript("OnClick", function() page.view = v[1] UI.Refresh() end)
			page.tabs[#page.tabs + 1] = b
			x = x + 154
		end
	end

	-- 1. how enchants are sold
	local y = UI.Section(body, L["How I sell enchants"], 0)
	page.sell = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
	page.sell:SetSize(110, 22)
	page.sell:SetPoint("TOPLEFT", 0, y)
	page.sell:SetScript("OnClick", function()
		BFF.db.sell[E.SERVICE] = not BFF.Desk.Sells(E.SERVICE)
		BFF.Signal("DESK_CHANGED")
		UI.Refresh()
	end)
	local function cfg()
		BFF.db.prices[E.SERVICE] = BFF.db.prices[E.SERVICE] or { mode = E.DEFAULT_PRICE.mode }
		return BFF.db.prices[E.SERVICE]
	end
	page.mode = UI.Dropdown(body, 250, nil, {
		{ "mats_tip", L["Their materials, tips only"] }, { "mats_fee", L["Their materials + my fee"] },
		{ "own_mats", L["My materials + my fee"] }, { "free", L["Free"] } },
		function() return cfg().mode end, function(v) cfg().mode = v BFF.Signal("DESK_CHANGED") UI.Refresh() end)
	page.mode:SetPoint("LEFT", page.sell, "RIGHT", 8, 0)
	page.feeLabel = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	page.feeLabel:SetPoint("LEFT", page.mode, "RIGHT", 10, 0)
	page.feeLabel:SetText(L["Fee:"])
	page.amount = moneyBox(body, nil, function(c) cfg().amount = c UI.Refresh() end)
	page.amount:SetPoint("LEFT", page.feeLabel, "RIGHT", 8, 0)
	page.says = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.says:SetPoint("LEFT", page.amount, "RIGHT", 12, 0)
	page.says:SetPoint("RIGHT", -4, 0)
	page.says:SetJustifyH("LEFT")
	page.says:SetWordWrap(false)

	-- 2. orders now
	y = UI.Section(body, L["Enchant orders now"], y - 34)
	page.ordersTop = y
	page.noOrders = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.noOrders:SetPoint("TOPLEFT", 4, y - 2)
	page.noOrders:SetText(L["Nobody is waiting for an enchant. Requests in chat land here and on the Desk."])
	for i = 1, ORDER_ROWS do
		local r = UI.Row(body, 20, i)
		r:SetPoint("TOPLEFT", 0, y - (i - 1) * 20)
		r:SetPoint("RIGHT")
		r.who = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		r.who:SetPoint("LEFT", 4, 0)
		r.who:SetWidth(110)
		r.who:SetJustifyH("LEFT")
		r.what = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.what:SetPoint("LEFT", 118, 0)
		r.what:SetWidth(230)
		r.what:SetJustifyH("LEFT")
		r.what:SetWordWrap(false)
		r.chat = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
		r.chat:SetSize(60, 18)
		r.chat:SetPoint("RIGHT", -4, 0)
		r.chat:SetText(L["Chat"])
		r.chat:SetScript("OnClick", function() if r.order then BFF.ChatWindows.Open(r.order.t.name) end end)
		-- one line to the customer naming the materials still short (party chat when they are in the group)
		r.ask = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
		r.ask:SetSize(110, 18)
		r.ask:SetPoint("RIGHT", r.chat, "LEFT", -4, 0)
		r.ask:SetText(L["Ask for mats"])
		r.ask:SetScript("OnClick", function() if r.order and E.AskMats then E.AskMats(r.order.t) end end)
		tipOn(r.ask, L["Ask for mats"], L["Sends one line naming only the materials still missing: in party chat when they are in your group, else in a whisper."])
		r.state = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		r.state:SetPoint("LEFT", 354, 0)
		r.state:SetPoint("RIGHT", r.ask, "LEFT", -8, 0)
		-- the whole sum under the mouse: needed, received, missing, cost, and what the customer is told
		r:SetScript("OnEnter", function(self)
			if self.order and E.OrderTip then E.OrderTip(self, self.order) end
		end)
		r.state:SetJustifyH("LEFT")
		r.state:SetWordWrap(false)
		page.orders[i] = r
	end
	page.more = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")

	-- 3. the book
	page.bookTitle = body:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	page.bookLink = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
	page.bookLink:SetSize(110, 20)
	page.bookLink:SetText(L["Link my book"])
	page.bookLink:SetScript("OnClick", function() if E.LinkBook then E.LinkBook() end end)
	tipOn(page.bookLink, L["Link my book"], L["Puts the link of your whole Enchanting book in the chat line, so a customer can browse it."])
	page.rule = body:CreateTexture(nil, "ARTWORK")
	page.rule:SetHeight(1)
	page.rule:SetColorTexture(1, 0.82, 0, 0.35)
	page.search = CreateFrame("EditBox", nil, body, "InputBoxTemplate")
	page.search:SetSize(170, 20)
	page.search:SetAutoFocus(false)
	page.search:SetScript("OnTextChanged", function(self)
		page.filter = self:GetText() or ""
		UI.Refresh()
	end)
	page.search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
	tipOn(page.search, L["Search"], L["Search like a customer would: 4% speed, crus, 15 agi."])
	page.showBtn = UI.Dropdown(body, 170, L["Show"], { { "all", L["All"] }, { "can", L["Can cast now"] }, { "star", L["In my advert"] },
		{ "off", L["Not offered"] } }, function() return page.show end, function(v) page.show = v UI.Refresh() end)
	page.heads = {}
	local HEADS = { { "offer", L["Sell"], L["Untick an enchant you know but do not want to sell. Requests for it are then treated like one you cannot do."] },
		{ "star", "*", L["Starred enchants are named, as links, where your advert text has {featured}."] },
		{ "name", L["Enchant"] },
		{ "fee", L["Fee"], L["Your fee for this enchant when the customer brings the materials. Empty: the general rule above."] },
		{ "price", L["My mats"], L["Your full price for this enchant when you use your own materials. Empty: the general rule above."] },
		{ "done", L["Done"], L["Times you cast it for a customer."] },
		{ "asked", L["Asked"], L["Times it was requested."] },
		{ "can", L["In bags"] }, { "mats", L["Materials"] } }
	for _, h in ipairs(HEADS) do
		local b = CreateFrame("Frame", nil, body)
		b:SetSize(60, 14)
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		b.text:SetPoint("LEFT")
		b.text:SetText(h[2])
		b.col = h[1]
		if h[3] then b:EnableMouse(true) tipOn(b, h[2] == "*" and L["In my advert"] or h[2], h[3]) end
		page.heads[#page.heads + 1] = b
	end
	page.scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
	page.scroll:SetScript("OnSizeChanged", function(self, w)
		if page.child and w and w > 50 then page.child:SetWidth(w) end
	end)
	-- 4. what people ask for that is not in the book
	page.missed = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	page.missed:SetPoint("BOTTOMLEFT", 2, 0)
	page.missed:SetPoint("RIGHT", -4, 0)
	page.missed:SetJustifyH("LEFT")
	page.missed:SetWordWrap(false)
end

local function refreshPage()
	if not page.frame then return end
	local any = #E.known() > 0
	page.empty:SetShown(not any)
	for id, v in pairs(page.views) do v:SetShown(any and id == page.view) end
	for _, b in ipairs(page.tabs) do
		b:SetShown(any)
		b:SetText(b.id == page.view and ("|cffffffff" .. b.label .. "|r") or b.label)
	end
	if not any then return end
	if page.view ~= "book" then
		if E.RefreshView then E.RefreshView(page.view) end
		return
	end
	local lang = BFF.Lang()
	-- how I sell
	local on = BFF.Desk.Sells(E.SERVICE)
	page.sell:SetText(on and ("|cff40e659" .. L["Selling: ON"] .. "|r") or ("|cffff4c4c" .. L["Selling: OFF"] .. "|r"))
	page.mode.Update()
	local p = price()
	local needsFee = p.mode == "mats_fee" or p.mode == "own_mats"
	page.feeLabel:SetShown(needsFee)
	page.amount:SetShown(needsFee)
	page.amount.Show_(p.amount)
	page.says:SetText(L["Customers are told:"] .. " \"" .. Pr.phrase(p, lang) .. "\"")
	-- orders
	local orders = openOrders()
	page.noOrders:SetShown(#orders == 0)
	local shownOrders = math.min(#orders, ORDER_ROWS)
	for i, r in ipairs(page.orders) do
		local o = orders[i]
		r:SetShown(o ~= nil)
		r.order = o
		if o then
			local _, label = short(o.line, lang)
			r.who:SetText(o.t.short)
			r.what:SetText(label)
			local recipe = recipeOf(o.line.item)
			local text
			if not o.line.item then text = "|cffffd100" .. L["has not said which"] .. "|r"
			elseif not recipe or o.line.state == "unknown" then text = "|cffff4c4c" .. L["not in your book"] .. "|r"
			elseif customerBrings(o.line) then
				text = "|cff40e659" .. L["their materials"] .. "|r"
				local m = E.OrderMats and E.OrderMats(o.t).lines[o.line]
				if m and #m.need > 0 then
					if #m.short == 0 then text = text .. "|cff40e659: " .. L["all received"] .. "|r"
					else text = text .. "|cffffd100: " .. L["missing"] .. " " .. E.MatsText(m.short) .. "|r" end
				end
				if not o.t.unit then text = text .. "  |cff999999" .. L["not here yet"] .. "|r" end
			else
				local missing = E.missing(recipe)
				if #missing == 0 then text = "|cff40e659" .. L["your materials: ready"] .. "|r"
				else
					local parts = {}
					for _, m in ipairs(missing) do parts[#parts + 1] = ((m.count or 1) - (m.have or 0)) .. " " .. tostring(m.name or m.id) end
					text = "|cffff9919" .. L["you lack:"] .. " " .. table.concat(parts, ", ") .. "|r"
				end
			end
			r.state:SetText(text)
			local m = customerBrings(o.line) and recipe and o.line.state ~= "unknown" and E.OrderMats and E.OrderMats(o.t)
			r.ask:SetShown(m and #m.short > 0 or false)
		end
	end
	local y = page.ordersTop - math.max(1, shownOrders) * 20
	page.more:ClearAllPoints()
	page.more:SetPoint("TOPLEFT", 4, y - 2)
	page.more:SetText(#orders > ORDER_ROWS and L["and %d more on the Desk"]:format(#orders - ORDER_ROWS) or "")
	if #orders > ORDER_ROWS then y = y - 14 end
	-- the book
	y = y - 12
	page.bookTitle:ClearAllPoints()
	page.bookTitle:SetPoint("TOPLEFT", 2, y)
	page.bookTitle:SetText(L["My enchants (%d)"]:format(#E.known()))
	page.bookLink:ClearAllPoints()
	page.bookLink:SetPoint("LEFT", page.bookTitle, "RIGHT", 12, 0)
	page.showBtn:ClearAllPoints()
	page.showBtn:SetPoint("TOPRIGHT", -2, y + 4)
	page.search:ClearAllPoints()
	page.search:SetPoint("RIGHT", page.showBtn, "LEFT", -10, 0)
	page.showBtn.Update()
	page.rule:ClearAllPoints()
	page.rule:SetPoint("TOPLEFT", 0, y - 19)
	page.rule:SetPoint("TOPRIGHT", 0, y - 19)
	y = y - 24
	for _, h in ipairs(page.heads) do
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", COL[h.col] + (h.col == "offer" and 0 or 2), y)
	end
	page.scroll:ClearAllPoints()
	page.scroll:SetPoint("TOPLEFT", 0, y - 16)
	page.scroll:SetPoint("BOTTOMRIGHT", -26, 16)
	drawList()
	-- asked for, not in the book
	local missed = {}
	for key, m in pairs(db().missed) do
		if type(m) == "table" and not recipeOf(key) then missed[#missed + 1] = m else db().missed[key] = nil end
	end
	table.sort(missed, function(a, b) return (a.n or 0) > (b.n or 0) end)
	local parts = {}
	for i = 1, math.min(5, #missed) do parts[i] = tostring(missed[i].label) .. " x" .. (missed[i].n or 0) end
	page.missed:SetText(#parts > 0 and (L["Asked for, not in your book:"] .. "  |cffffd100" .. table.concat(parts, ",  ") .. "|r") or "")
end

local function pageStatus()
	local n = #E.known()
	if n == 0 then return L["Open your Enchanting book once so BFF can read your recipes."] end
	return L["%d enchants read from your Enchanting book."]:format(n)
end

-- ---------------------------------------------------------------------------------------------
-- For the order picker ("what do they want enchanted?"). Reached as BFF.Enchanting or BFF.modules.enchanting.

-- One recipe as the picker gets it. `lang` defaults to the interface language.
local function entry(r, lang)
	local label = say(r.key, lang or BFF.Lang())
	return { key = r.key, name = r.name, slot = r.slot, slotTitle = E.SlotTitle(r),
		label = label:sub(1, 1):upper() .. label:sub(2), icon = spellIcon(r.id), id = r.id, reagents = r.reagents or {},
		description = r.desc, effect = r.effect, tier = r.tier, amount = r.amount, percent = r.percent or false }
end

-- Search("4% speed boots", 8) -> the known recipes that fit the text, best first. An empty text gives them all.
local function Search(text, max, lang)
	local out = {}
	for i, r in ipairs(E.search(text, E.known(), max)) do out[i] = entry(r, lang) end
	return out
end
-- All() -> every known recipe, sorted by slot (E.SLOT_ORDER) then effect then strength, and the slot order.
local function All(lang)
	local out = {}
	for i, r in ipairs(E.known()) do out[i] = entry(r, lang) end
	return out, E.SLOT_ORDER
end
-- Line("bracer:strength:greater", "customer") -> a line ready for t.lines, already judged (line.state).
local function Line(key, who)
	local line = E.line(key, who)
	line.state = verdict(line)
	return line
end

local MODES = { "mats_tip", "mats_fee", "own_mats", "free" }
BFF.RegisterModule({
	Search = Search, All = All, Line = Line, OpenOrders = openOrders,
	id = E.MODULE,
	title = L["Enchanting"],
	-- active for a character that has a read recipe book, or that knows Enchanting and has yet to open it
	usable = function() return #E.known() > 0 or next(db().bookExtras) ~= nil or knowsEnchanting() end,
	services = {
		{ id = E.SERVICE, title = L["Enchants"], icon = ICON, price = { mode = E.DEFAULT_PRICE.mode }, modes = MODES, unclear = true, many = true, guesses = true },
	},
	-- half: what they asked for without the piece ("superior stamina"), waiting for that piece
	parseOpts = function(t)
		local half
		for _, l in ipairs(t and t.lines or {}) do
			if l.module == E.MODULE and not l.done and l.item == nil and l.half then half = l.half end
		end
		return { enchants = E.known(), half = half }
	end,
	-- Is the new wish the old one said better? The same stat asked for, the old one with no piece (or only our
	-- guess at it), the new one naming the piece: "do you have +65 sp", then "+65 sp on 2h".
	refines = function(old, new)
		if old.service ~= E.SERVICE or new.service ~= E.SERVICE or old.done or not (old.item and new.item) then return false end
		-- ("stam on boots", then "the +5 one, 5 stam boots": the same order, with its strength now)
		if not new.slot or not (old.slot == nil or old.guess or (old.vague and old.slot == new.slot)) then return false end
		local function stat(l) return l.wish or select(2, E.split(l.item)) end
		return stat(old) ~= nil and stat(old) == stat(new)
	end,
	answersHalf = function(half, new) return new.wish == half.effect or select(2, E.split(new.item)) == half.effect end,
	verdict = verdict,
	priceOf = priceOf,
	needsAnswer = function(line) return line.item == nil and (line.half and "whatPiece" or "whatEnchant") or false end,
	-- "Share my setup": the switches, fees and prices per enchant, the stars, what is not offered, typed material
	-- prices. Not the recipe book, nor the counts of what was cast and asked.
	exportSettings = function()
		local d, out = db(), {}
		for _, k in ipairs({ "opt", "star", "off", "fee", "price", "want", "matPrice" }) do out[k] = d[k] end
		return out
	end,
	importSettings = function(t)
		local d = db()
		for _, k in ipairs({ "opt", "star", "off", "fee", "price", "want", "matPrice" }) do
			if type(t[k]) == "table" then d[k] = t[k] end
		end
		BFF.Signal("DESK_CHANGED")
	end,
	effort = function() return 45 end,
	describe = describe,
	describeChat = describeChat,
	short = short,
	step = step,
	-- inside the open trade: the enchant to cast on the item they put in, as a click (Bar.lua)
	tradeStep = function(t) return E.TradeCast and E.TradeCast(t) or nil end,
	lineCast = function(t, line) return E.CastAction and E.CastAction(t, line) or nil end,
	closest = closest,
	onTradeGiven = onTradeGiven,
	-- they handed over the materials for this enchant n more times (core Mats.lua, M.Extra): the same enchant is on
	-- the order n more times, right after it, on their materials. Each cast closes one.
	moreOf = function(t, line, n, lang)
		local at
		for i, l in ipairs(t.lines) do if l == line then at = i end end
		if not at then error("not on this order") end
		for k = 1, n do
			local copy = {}
			for key, v in pairs(line) do copy[key] = v end
			copy.done, copy.handed, copy.paid, copy.mats, copy.more = nil, nil, nil, "customer", true
			table.insert(t.lines, at + k, copy)
		end
		local count = 0
		for _, l in ipairs(t.lines) do
			if not l.done and l.service == line.service and l.item == line.item then count = count + 1 end
		end
		return count .. " x " .. say(line.item, lang or BFF.Lang())
	end,
	-- every enchant in the book, for the core to find what handed-over materials are for (Mats.lua, M.Discover)
	makes = function()
		local out = {}
		for _, r in ipairs(E.known()) do
			out[#out + 1] = { key = r.key, reagents = r.reagents, off = db().off[r.key] and true or nil, most = 3, lines = function(n)
				local lines = {}
				for i = 1, n do lines[i] = Line(r.key, "customer") end
				return lines
			end }
		end
		return out
	end,
	workedInTrade = function() return #casts > 0 end, -- an enchant was cast in the trade that just closed
	-- the recipe's chat link, for the send button on the order in the conversation window
	lineLink = function(line)
		local recipe = line and line.item and recipeOf(line.item)
		return recipe and recipeLink(recipe.id) or nil
	end,
	-- what one enchant takes, for the core's materials (BFF/Core/Mats.lua): the line to the
	-- customer, the Materials tab, their shopping list
	matsFor = function(line)
		local recipe = line and line.service == E.SERVICE and line.item and recipeOf(line.item)
		if not recipe or #(recipe.reagents or {}) == 0 then return nil end
		local out = {}
		for i, r in ipairs(recipe.reagents) do out[i] = { id = r.id, count = r.count or 1, name = r.name or (r.id and itemName(r.id)) } end
		return { reagents = out, theirs = customerBrings(line) and true or false, spell = recipe.id,
			cost = E.Cost and E.Cost(recipe) or nil, icon = "Interface\\Icons\\INV_Enchant_ShardBrilliantLarge",
			say = function(lang) return E.say(line.item, lang) end }
	end,
	offer = offer,
	adItems = function()
		local g = { title = L["Enchanting"], items = {} }
		for _, r in ipairs(E.known()) do g.items[#g.items + 1] = { name = r.name, link = function() return recipeLink(r.id) or ("[" .. r.name .. "]") end } end
		table.sort(g.items, function(a, b) return tostring(a.name) < tostring(b.name) end)
		return #g.items > 0 and { g } or {}
	end,
	tokens = function(lang, t)
		local l = t and enchantLines(t)[1]
		-- {featured}: the starred enchants as chat links, as many as fit in a line
		local names, length = {}, 0
		for _, r in ipairs(featured(E.opt("castNow"))) do
			local link = recipeLink(r.id) or ("[" .. r.name .. "]")
			if #names < 4 and length + #r.name < 110 then names[#names + 1] = link length = length + #r.name + 3 end
		end
		local out = { enchant = l and say(l.item, lang) or nil, enchants = tostring(#E.known()), featured = table.concat(names, " "),
			book = (E.BookLink and E.BookLink()) or "" } -- {book}: the link of the whole Enchanting book
		if E.Browse then out.bookHint = E.Browse.Hint(lang, out.book ~= "") end
		-- {wish}, {pieces}: "superior stamina" and "chest or bracer", when they did not say for which piece
		for _, x in ipairs(t and enchantLines(t) or {}) do
			if not x.item and x.half then
				local names = {}
				for i, slot in ipairs(x.half.pieces or {}) do names[i] = E.SLOT_NAME[lang == "fr" and "fr" or "en"][slot] or slot end
				out.wish = E.describe(E.key("", x.half.effect, x.half.tier or ""), lang, x.half.amount)
				out.pieces = table.concat(names, " / ")
				break
			end
		end
		-- {partial}, {bothways}, and the price said both ways when that is switched on (Mats.lua)
		if E.MoreTokens then pcall(E.MoreTokens, out, lang, t) end
		return out
	end,
	buildPage = buildPage,
	pageMinH = 410,
	refreshPage = refreshPage,
	pageStatus = pageStatus,
})

-- Our own event frame: the old Craft events do not exist in every client, and registering an unknown event throws.
if CreateFrame then
	local frame = CreateFrame("Frame")
	local handlers = {
		TRADE_SKILL_SHOW = scanSoon, TRADE_SKILL_LIST_UPDATE = scanSoon,
		TRADE_SKILL_DATA_SOURCE_CHANGING = function() E.BookSwapping(true) end,
		TRADE_SKILL_DATA_SOURCE_CHANGED = function() E.BookSwapping(false) scanSoon() end,
		TRADE_SKILL_CLOSE = function() E.BookSwapping(false) end,
		TRADE_SKILL_UPDATE = scanSoon, NEW_RECIPE_LEARNED = learned, CRAFT_SHOW = scanSoon, CRAFT_UPDATE = scanSoon,
		-- bags changed: only what is drawn (counts are read live); the list of enchants does not depend on bags
		UNIT_SPELLCAST_SUCCEEDED = onCast, TRADE_SHOW = onTradeShow,
		BAG_UPDATE_DELAYED = function() if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end end,
		TRADE_TARGET_ITEM_CHANGED = function() if E.OnTradeItems then E.OnTradeItems() end BFF.Signal("DESK_CHANGED") end,
		TRADE_PLAYER_ITEM_CHANGED = function() if E.OnTradeItems then E.OnTradeItems() end BFF.Signal("DESK_CHANGED") end,
		TRADE_ACCEPT_UPDATE = function() if E.OnTradeItems then E.OnTradeItems(true) end end,
		TRADE_CLOSED = function() if E.OnTradeClosed then E.OnTradeClosed() end end,
		PLAYER_REGEN_ENABLED = function() if E.OnCalm then E.OnCalm() end end,
		PLAYER_LOGIN = forget,
	}
	for event in pairs(handlers) do pcall(frame.RegisterEvent, frame, event) end
	frame:SetScript("OnEvent", function(_, event, ...)
		if BFF.off then return end -- switched off on this character
		local ok, err = pcall(handlers[event], ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end)
end
E.OnCast, E.OnTradeShow = onCast, onTradeShow
BFF.Enchanting = BFF.modules[E.MODULE]
