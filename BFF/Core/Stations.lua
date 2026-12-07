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
	make(L["Raid supply"], 3)
end

function St.List() return list() end
function St.Get(name) return (find(name)) end
function St.Current() return ns.me and ns.me.station or nil end
-- For a drop-down: BFF.UI.Dropdown(parent, 170, L["Station"], BFF.Stations.Choices, BFF.Stations.Current, BFF.Stations.Apply)
function St.Choices()
	local out = { { false, L["none"] } }
	for _, s in ipairs(list()) do out[#out + 1] = { s.name, s.name } end
	return out
end

-- Saves the present setup under `name` (a new station, or over the one with that name). Returns it, or nil and why.
function St.Save(name)
	name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 30)
	if name == "" then return nil, "name" end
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
	if s.auto then db.auto = math.max(1, math.min(3, tonumber(s.auto) or 2)) end
	db.ad.channel = s.channel or db.ad.channel
	db.ad.key = (s.adKey and s.adKey ~= "ad") and s.adKey or nil
	if s.adTurn then db.ad.turn = s.adTurn end
	for key, on in pairs(s.bars or {}) do db.ui[key] = on and true or false end
	if ns.me then ns.me.station = name end
	if ns.Bar and ns.Bar.Apply then ns.Bar.Apply() end
	if ns.Log then ns.Log("invite", L["Station: %s"]:format(name)) end
	ns.Signal("STATIONS_CHANGED")
	ns.Signal("DESK_CHANGED")
	return true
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
	["Station: %s"] = "Poste : %s", ["Station"] = "Poste", ["none"] = "aucun",
})
