-- Stations: saved presets such as "Portal stand", "Enchant bench", "Raid supply". A station remembers which
-- services are on, the automation level, where the advert goes and which advert text, and which bars show.
-- Account-wide (db.stations, at most 12); applying one only touches this character's switches.
local ADDON, ns = ...
local L = ns.L
local St = { MAX = 12, BARS = { "bar" } } -- BARS: keys of db.ui that show or hide a bar (false = hidden)
ns.Stations = St

local function services()
	local out = {}
	for _, id in ipairs(ns.moduleOrder) do
		for _, s in ipairs(ns.modules[id].services or {}) do out[#out + 1] = { id = s.id, module = id } end
	end
	return out
end
local function list()
	local db = ns.db
	if type(db.stations) ~= "table" then
		db.stations = {}
		St.Seed()
	end
	return db.stations
end
local function find(name)
	for i, s in ipairs(list()) do
		if s.name == name then return s, i end
	end
end

-- The three stations a new install starts with; each is made only when a module that sells its service is installed.
function St.Seed()
	local db = ns.db
	if type(db.stations) ~= "table" then db.stations = {} end
	local all = services()
	local function make(name, auto, keep)
		local sell, any = {}, false
		for _, s in ipairs(all) do
			sell[s.id] = (not keep) or keep(s) or false
			any = any or sell[s.id]
		end
		if not any or find(name) or #db.stations >= St.MAX then return end
		db.stations[#db.stations + 1] = { name = name, sell = sell, auto = auto, channel = "trade", adKey = "ad", bars = { bar = true } }
	end
	make(L["Portal stand"], 2, function(s) return s.id == "portal" end)
	make(L["Enchant bench"], 2, function(s) return s.module == "enchanting" end)
	if ns.maxAutomation >= 3 then make(L["Raid supply"], 3) end
end

function St.List() return list() end
function St.Get(name) return (find(name)) end
function St.Current() return ns.me and ns.me.station or nil end
-- For a drop-down: BFF.UI.Dropdown(parent, 170, L["Preset"], BFF.Stations.Choices, BFF.Stations.Current, BFF.Stations.Apply)
function St.Choices()
	local out = { { false, L["none"] } }
	for _, s in ipairs(list()) do out[#out + 1] = { s.name, s.name } end
	return out
end

-- Saves the present setup under `name` (a new station, or over the one with that name). Returns it, or nil and why.
function St.Save(name)
	name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 30)
	if name == "" then
		if #list() >= St.MAX then return nil, "full" end
		name = St.AutoName()
	end
	local s = find(name)
	if not s then
		if #list() >= St.MAX then return nil, "full" end
		s = { name = name }
		table.insert(list(), s)
	end
	local db = ns.db
	s.sell = {}
	for _, sv in ipairs(services()) do s.sell[sv.id] = db.sell[sv.id] ~= false end
	s.auto = tonumber(db.auto) or 2
	s.channel = db.ad.channel or "trade"
	s.adKey = db.ad.key or "ad"
	s.adTurn = tonumber(db.ad.turn) -- which of the saved adverts is sent next (Adverts tab)
	s.bars = {}
	for _, key in ipairs(St.BARS) do s.bars[key] = db.ui[key] ~= false end
	if ns.me then ns.me.station = name end
	ns.Signal("STATIONS_CHANGED")
	return s
end

function St.Apply(name)
	local s = find(name)
	if not s then return false end
	local db = ns.db
	for id, on in pairs(s.sell or {}) do db.sell[id] = on and true or false end
	if s.auto then db.auto = math.max(1, math.min(ns.maxAutomation, tonumber(s.auto) or 2)) end
	db.ad.channel = s.channel or db.ad.channel
	db.ad.key = (s.adKey and s.adKey ~= "ad") and s.adKey or nil
	if s.adTurn then db.ad.turn = s.adTurn end
	for key, on in pairs(s.bars or {}) do db.ui[key] = on and true or false end
	if ns.me then ns.me.station = name end
	if ns.Bar and ns.Bar.Apply then ns.Bar.Apply() end
	if ns.Log then ns.Log("invite", L["Preset: %s"]:format(name)) end
	ns.Signal("STATIONS_CHANGED")
	ns.Signal("DESK_CHANGED")
	return true
end

-- Changing a preset in place. When it is the one in use, the change is made to the live setup too.
local function live(s) return ns.me and ns.me.station == s.name end
function St.SetSell(name, id, on)
	local s = find(name)
	if not s then return false end
	s.sell = s.sell or {}
	s.sell[id] = on and true or false
	if live(s) then ns.db.sell[id] = s.sell[id] ns.Signal("DESK_CHANGED") end
	ns.Signal("STATIONS_CHANGED")
	return true
end
function St.SetAuto(name, level)
	local s = find(name)
	if not s then return false end
	s.auto = math.max(1, math.min(ns.maxAutomation, tonumber(level) or 2))
	if live(s) then ns.db.auto = s.auto ns.Signal("DESK_CHANGED") end
	ns.Signal("STATIONS_CHANGED")
	return true
end
-- Returns true, or false and why: "name" (empty) or "taken".
function St.Rename(name, new)
	local s = find(name)
	new = tostring(new or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 30)
	if not s or new == "" then return false, "name" end
	if new == name then return true end
	if find(new) then return false, "taken" end
	s.name = new
	-- every character that was using it keeps using it
	for _, c in pairs(ns.db.chars or {}) do
		if type(c) == "table" and c.station == name then c.station = new end
	end
	if ns.me and ns.me.station == name then ns.me.station = new end
	ns.Signal("STATIONS_CHANGED")
	return true
end
-- A name made of what is on right now: "Portals + Enchants". For a preset saved without a name.
function St.AutoName()
	local on = {}
	for _, id in ipairs(ns.moduleOrder) do
		local m = ns.modules[id]
		local ok, usable = true, true
		if m.usable then ok, usable = pcall(m.usable) end
		for _, sv in ipairs((ok and usable and m.services) or {}) do
			if ns.db.sell[sv.id] ~= false then on[#on + 1] = ns.Tr(tostring(sv.title or sv.id)) end
		end
	end
	local base = (#on > 0 and table.concat(on, " + ") or L["Preset"]):sub(1, 26)
	local name, n = base, 1
	while find(name) do n = n + 1 name = base .. " " .. n end
	return name
end

-- What a preset holds, in words: "Portals, Water · Reply and invite for me". Without a preset: what is set now.
local AUTO_NAME = { "Show me only", "Reply and invite for me", "Also fill trades for me" }
function St.Summary(s)
	local db = ns.db
	local on, all = {}, true
	for _, id in ipairs(ns.moduleOrder) do
		local m = ns.modules[id]
		local ok, usable = true, true
		if m.usable then ok, usable = pcall(m.usable) end
		for _, sv in ipairs((ok and usable and m.services) or {}) do
			local sells
			if s then sells = s.sell and s.sell[sv.id] else sells = db.sell[sv.id] ~= false end
			if sells then on[#on + 1] = ns.Tr(tostring(sv.title or sv.id)) else all = false end
		end
	end
	local what = (#on == 0 and L["nothing on"]) or (all and #on > 2 and L["everything on"]) or table.concat(on, ", ")
	local auto = tonumber(s and s.auto or db.auto) or 2
	return what .. "  ·  " .. L[AUTO_NAME[math.max(1, math.min(ns.maxAutomation, auto))]]
end

function St.Delete(name)
	local _, i = find(name)
	if not i then return false end
	table.remove(list(), i)
	if ns.me and ns.me.station == name then ns.me.station = nil end
	ns.Signal("STATIONS_CHANGED")
	return true
end

ns.AddStrings("frFR", {
	["Portal stand"] = "Stand de portails",
	["Enchant bench"] = "Établi d'enchantement",
	["Raid supply"] = "Ravitaillement de raid",
	["nothing on"] = "rien d'activé", ["everything on"] = "tout activé", ["in use"] = "utilisé",
	["Right now: %s"] = "En ce moment : %s",
	["Preset: %s"] = "Préréglage : %s", ["Preset"] = "Préréglage", ["none"] = "aucun",
})
