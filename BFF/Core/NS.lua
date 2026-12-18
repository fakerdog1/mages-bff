-- BFF core namespace: module registry, internal signals, translation. No game calls in this file, so the logic
-- files that follow can be loaded by a plain Lua interpreter for the tests.
local ADDON, ns = ...
BFF = ns
-- The full suite uses its original globals. Standalone packages supply their own
-- metadata before the first core file loads, while sharing the same network.
local edition = ns.edition or {}
ns.maxAutomation = edition.maxAutomation or 3
ns.enchantOnly = edition.module == "enchanting"
ns.productName = edition.name or "Mage's BFF"
ns.accountKey = edition.account or "BFFDB"
ns.characterKey = edition.character or "BFFCharDB"
ns.actionButton = edition.action or "BFFActionButton"

ns.VERSION = "0.9.2"

-- Translation: L["English text"] gives the text in the client's language, or the English text itself.
ns.locale = (GetLocale and GetLocale()) or "enUS"
ns.strings = {}
ns.L = setmetatable({}, { __index = function(_, key)
	local t = ns.strings[ns.locale]
	return (t and t[key]) or key
end })
function ns.AddStrings(locale, map)
	local t = ns.strings[locale] or {}
	ns.strings[locale] = t
	for k, v in pairs(map) do t[k] = v end
end
-- "fr" or "en": the language of the interface, and the fallback for messages.
function ns.Lang() return ns.locale == "frFR" and "fr" or "en" end

-- Names and icons are also used by Community when a seller runs a different edition.
-- Skill line IDs are the game's own (the same numbers since the first version of the game).
-- service = the id the BFF core prices and switches on/off; a profession not listed here becomes "prof<ID>".
ns.professions = {
	[171] = { service = "alchemy", en = "Alchemy", fr = "Alchimie", icon = "Interface\\Icons\\Trade_Alchemy" },
	[197] = { service = "tailoring", en = "Tailoring", fr = "Couture", icon = "Interface\\Icons\\Trade_Tailoring" },
	[164] = { service = "blacksmithing", en = "Blacksmithing", fr = "Forge", icon = "Interface\\Icons\\Trade_BlackSmithing" },
	[165] = { service = "leatherworking", en = "Leatherworking", fr = "Travail du cuir", icon = "Interface\\Icons\\INV_Misc_ArmorKit_17" },
	[202] = { service = "engineering", en = "Engineering", fr = "Ingénierie", icon = "Interface\\Icons\\Trade_Engineering" },
	[185] = { service = "cooking", en = "Cooking", fr = "Cuisine", icon = "Interface\\Icons\\INV_Misc_Food_15" },
	[129] = { service = "firstaid", en = "First Aid", fr = "Secourisme", icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice" },
	[186] = { service = "smelting", en = "Mining", fr = "Minage", icon = "Interface\\Icons\\Trade_Mining" },
}
for id, p in pairs(ns.professions) do p.id = id end

function ns.ProfessionCatalogue()
	local out = {}
	for _, id in ipairs({ 171, 164, 202, 165, 197, 185, 129, 186 }) do
		local p = ns.professions[id]
		out[#out + 1] = { id = p.service, title = p[ns.Lang()], icon = p.icon, gap = id ~= 185 and id ~= 129 and id ~= 186 }
	end
	return out
end

-- Service modules. A module is a table:
--   id        "mage"
--   title     shown on its tab
--   usable()  false when this character cannot use it (wrong class, no profession): the module stays silent
--   match(ctx, lines)        adds request lines { service = , item = , qty = } read from one chat message
--   verdict(line)            state, reason text: can we serve this line right now?
--   describe(line, lang)     "a portal to Stormwind"
--   buildPage(frame), refreshPage()   its tab in the window (optional)
ns.modules, ns.moduleOrder = {}, {}
function ns.RegisterModule(def)
	assert(type(def) == "table" and type(def.id) == "string", "BFF.RegisterModule: a table with an id is needed")
	if not ns.modules[def.id] then ns.moduleOrder[#ns.moduleOrder + 1] = def.id end
	ns.modules[def.id] = def
	ns.Signal("MODULES_CHANGED")
end
-- The modules this character can use, in the order they registered.
function ns.ActiveModules()
	local out = {}
	for _, id in ipairs(ns.moduleOrder) do
		local m = ns.modules[id]
		local ok, usable = true, true
		if m.usable then ok, usable = pcall(m.usable) end
		if ok and usable then out[#out + 1] = m end
	end
	return out
end

-- The standalone book and setup must be available before the first recipe scan.
-- Matching, adverts and network announcements still require a usable service.
function ns.DisplayModules()
	if edition.module then return { ns.modules[edition.module] } end
	return ns.ActiveModules()
end

-- Signals between our own files: ns.Listen("LEADS_CHANGED", fn), ns.Signal("LEADS_CHANGED", ...).
local listeners = {}
function ns.Listen(name, fn)
	listeners[name] = listeners[name] or {}
	table.insert(listeners[name], fn)
end
function ns.Signal(name, ...)
	local list = listeners[name]
	if not list then return end
	for i = 1, #list do list[i](...) end
end
