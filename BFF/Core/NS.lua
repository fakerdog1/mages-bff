-- BFF core namespace: module registry, internal signals, translation. No game calls in this file, so the logic
-- files that follow can be loaded by a plain Lua interpreter for the tests.
local ADDON, ns = ...
BFF = ns

ns.VERSION = "0.4.17"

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
