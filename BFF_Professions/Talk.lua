-- What the core asks every crafting module, the way Enchanting answers it: the materials of an order (the core's
-- Mats.lua turns them into "mats to bring: 2x[link]", the Materials tab and the customer's Shopper's BFF list), the
-- recipe's chat link (the bubble on an order row, the link in a whisper), the profession book to send from a
-- conversation window, and the nearest recipe we do have when they ask for one we do not.
local ADDON, X = ...
local BFF = BFF
local L = BFF.L
local MODULE = X.module

BFF.AddStrings("frFR", {
	["Send my %s book"] = "Envoyer mon livre de %s",
	["Left-click to send your whole %s book."] = "Faites un clic gauche pour envoyer tout votre livre de %s.",
	["Open your %s window once so BFF can keep the link of the book."] = "Ouvrez une fois votre fenêtre de %s pour que BFF garde le lien du livre.",
	["Right-click to send a whole book or all the recipes in one section."] = "Faites un clic droit pour envoyer un livre entier ou toutes les recettes d'une rubrique.",
	["%s (whole book)"] = "%s (livre entier)",
	["%s book sent to %s."] = "Livre de %s envoyé à %s.",
})

local function crafts(line, e)
	local how = X.how(line)
	if how == "stock" then return 0, how end
	local have
	if how == "theirs" then have = line.made or 0
	else have = (e.item and X.count(e.item)) or 0 end
	return math.ceil(math.max(0, X.left(line) - have) / e.makes), how
end

-- The core's materials (BFF/Core/Mats.lua): what is left of this line still takes, and from whom.
function MODULE.matsFor(line)
	if line.module ~= X.MODULE or not line.item or line.done then return nil end
	local e = X.recipe(line.item)
	if not e or #e.reagents == 0 then return nil end
	local n, how = crafts(line, e)
	if n <= 0 then return nil end
	local out = {}
	for _, r in ipairs(e.reagents) do
		if r.id or r.name then out[#out + 1] = { id = r.id, count = (r.count or 1) * n, name = r.name or (r.id and X.itemName(r.id)) } end
	end
	local cost = how ~= "theirs" and X.matCost(e)
	return { reagents = out, theirs = how == "theirs", spell = e.id, cost = cost and cost * n or nil,
		say = function(lang) return X.describe(line, lang) end }
end

-- They handed over the materials for more makes than they ordered (core Mats.lua, M.Extra): one more is one more
-- make, so the amount grows by what one make gives (a potion; a stack of five, for a recipe that makes five).
function MODULE.moreUnit(line)
	local e = line.module == X.MODULE and line.item and X.recipe(line.item)
	if not e then return nil end
	local out = {}
	for _, r in ipairs(e.reagents) do
		if r.id or r.name then out[#out + 1] = { id = r.id, count = r.count or 1, name = r.name } end
	end
	return out
end
MODULE.moreMax = 20 -- makes: an order of five potions and the materials for twenty-five
function MODULE.moreOf(t, line, n, lang)
	local e = X.recipe(line.item)
	if not e then error("no recipe") end
	line.qty = (line.qty or 1) + n * (e.makes or 1)
	line.more = true
	return X.describe(line, lang or BFF.Lang())
end

-- Every recipe of ours, for the core to find what handed-over materials are for (BFF/Core/Mats.lua, M.Discover).
function MODULE.makes()
	local out = {}
	for _, pid in ipairs(X.myProfs()) do
		for _, e in ipairs(X.own(pid)) do
			out[#out + 1] = { key = e.key, reagents = e.reagents, off = X.db().off[e.key] and true or nil, most = MODULE.moreMax,
				lines = function(n)
					return { { service = e.service, item = e.key, qty = n * (e.makes or 1), module = X.MODULE, mats = "customer" } }
				end }
		end
	end
	return out
end

-- The real chat link of the recipe (the game's tooltip shows what it makes and what it takes), or nil.
local function realLink(e)
	local link = e and X.link(e)
	return (type(link) == "string" and link:find("|H", 1, true)) and link or nil
end
function MODULE.lineLink(line)
	return line and line.module == X.MODULE and line.item and realLink(X.entry(line.item)) or nil
end
-- In a whisper or party chat: "2 x [Flask of the Titans]" as a link they can click; plain words without one.
function MODULE.describeChat(line, lang)
	local link = MODULE.lineLink(line)
	if not link then return X.describe(line, lang) end
	return ((line.qty or 1) > 1 and (line.qty .. " x ") or "") .. link
end

-- ---------------------------------------------------------------------------------------------
-- The book of a profession, sent from a conversation window. The game gives its link only while the window is
-- open, so it is kept when the window is read (Engine.lua, X.Scan).
local function bookLink(pid)
	local p = X.db().profs[pid]
	return type(p) == "table" and type(p.bookLink) == "string" and p.bookLink or nil
end
function X.BookText(pid, lang)
	local link = bookLink(pid)
	if not link then return nil end
	local title = X.profTitle(pid, nil, lang):lower()
	return (lang == "fr" and "mon livre de %s : %s" or "my %s book: %s"):format(title, link)
end
local function sendBook(pid, name, t)
	local lang = (t and t.lang) or BFF.Lang()
	local text = X.BookText(pid, lang)
	if not text then return nil end
	BFF.Mats.Tell(t or { name = name, key = BFF.KeyOf and BFF.KeyOf(name) }, text, nil, "craft")
	BFF.Print(L["%s book sent to %s."]:format(X.profTitle(pid), BFF.FirstName and BFF.FirstName(name) or name))
	return text
end
X.SendBook = sendBook

-- Older saved books have no headings until their next scan. Use the same kind words the matcher
-- understands (potion, bag, etc.) when the game hasn't supplied a section.
local function sectionOf(e)
	if e.section then return e.section end
	local kind = X.prep(e).cats[1]
	return kind and kind:gsub("^%l", string.upper) or L["Other"]
end

function MODULE.chatSends(name, t)
	local profs = X.myProfs()
	if #profs == 0 then return nil end
	-- the profession of what they ordered first
	local order, seen = {}, {}
	for _, l in ipairs(t and t.lines or {}) do
		local pid = l.module == X.MODULE and not l.done and X.has and X.has[l.service]
		if pid and not seen[pid] then seen[pid] = true order[#order + 1] = pid end
	end
	for _, pid in ipairs(profs) do
		if not seen[pid] then seen[pid] = true order[#order + 1] = pid end
	end
	local linked = {}
	for _, pid in ipairs(order) do if bookLink(pid) then linked[#linked + 1] = pid end end
	local first = linked[1] or order[1]
	local function titleOf(pid) return X.profTitle(pid, X.db().profs[pid].name) end
	local title = titleOf(first)
	local function menu()
		local out = {}
		-- Keep the existing choice of whole books. A profession without a book link still has sections.
		if #order > 1 then
			for _, pid in ipairs(linked) do
				out[#out + 1] = { text = L["%s (whole book)"]:format(titleOf(pid)), pick = function() sendBook(pid, name, t) end }
			end
		end
		for _, pid in ipairs(order) do
			local sections = BFF.Mats.BookMenu(name, t, X.own(pid), sectionOf, "craft")
			table.sort(sections, function(a, b) return a.text < b.text end)
			local prefix = #order > 1 and (titleOf(pid) .. " - ") or ""
			for _, option in ipairs(sections) do
				option.text = prefix .. option.text
				out[#out + 1] = option
			end
		end
		return out
	end
	local tip = #linked > 0 and L["Left-click to send your whole %s book."]:format(title)
		or L["Open your %s window once so BFF can keep the link of the book."]:format(title)
	local icon = X.profInfo(first).icon or "Interface\\Icons\\INV_Misc_Book_09"
	return {
		{ id = "profBook", icon = icon, title = L["Send my %s book"]:format(title), tip = tip,
			menu = menu, menuTip = #order > 1 and #linked > 0 and L["Right-click to send a whole book or all the recipes in one section."]
				or L["Right-click to send all the recipes in one section."],
			run = function() if #linked > 0 then sendBook(first, name, t) else BFF.Print(tip) end end },
		BFF.Mats.SendIcon(name, t),
	}
end

-- ---------------------------------------------------------------------------------------------
-- "Sorry, I don't have Major Mana Potion - the closest I have is Superior Mana Potion, want that one?"
-- The nearest is a learned recipe of the same profession with the same telling words (every one of theirs, at
-- most one more), the same kind of thing first ("potion"), then the strength nearest theirs, then the stronger.
function MODULE.closest(line, lang)
	if not (line and line.module == X.MODULE and line.item) or line.alt or X.recipe(line.item) then return nil end
	local pid = X.has and X.has[line.service]
	local want = X.entry(line.item)
	local name = (want and want.name) or line.label
	if not (pid and type(name) == "string" and name ~= "") then return nil end
	local wp = X.prep({ name = name })
	if #wp.core == 0 then return nil end
	local wantCore, wantCats = {}, {}
	for _, w in ipairs(wp.core) do wantCore[w] = true end
	for _, w in ipairs(wp.cats) do wantCats[w] = true end
	local best, bestKey
	for _, e in ipairs(X.own(pid)) do
		if not X.db().off[e.key] and e.key ~= line.item then
			local p = X.prep(e)
			local shared, extra = 0, 0
			for _, w in ipairs(p.core) do
				if wantCore[w] then shared = shared + 1 else extra = extra + 1 end
			end
			if shared == #wp.core and extra <= 1 and p.norm ~= wp.norm then
				local kinds = 0
				for _, w in ipairs(p.cats) do if wantCats[w] then kinds = kinds + 1 end end
				-- bigger is better: same kind, no extra word, strength nearest theirs, then the stronger
				local k = { kinds, -extra, -math.abs(p.rank - wp.rank), p.rank }
				local better = not bestKey
				if not better then
					for i = 1, #k do
						if k[i] ~= bestKey[i] then better = k[i] > bestKey[i] break end
					end
				end
				if better then best, bestKey = e, k end
			end
		end
	end
	if not best then return nil end
	return { key = best.key, text = realLink(best) or best.name }
end
