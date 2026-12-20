-- Where a customer is, for every service: a portal is no use to someone who stands in another city, and neither is an
-- enchant. The ways to know, in the order they come:
--   1. what they wrote: "LF enchanter in IF", "port from IF to Darn", "port to SW" while we stand in Stormwind;
--   2. what the game tells without a question: a friend, and (once the game has loaded that list for its own window)
--      anybody we were in a group with lately (its "recent
--      allies" say where they are now), so a customer who comes back is known before the invite;
--   3. the game's /who, the same question as a shift-click on a name in chat. The game allows it only on a click of
--      yours, so it runs when you press Invite, never by itself;
--   4. once they are in the group: the game says where every member is.
-- Someone in another city is listed, not invited; someone who joined from another city is not served before they are
-- here. db.otherCity: "check" (the default), "click" (nobody is invited before a click has looked them up), "any"
-- (no checks). A mage who said they teleport to customers (Community tab) never checks.
local ADDON, ns = ...
local L = ns.L
local T = ns.Text
ns.AddStrings("frFR", {
	["another city"] = "une autre ville",
	["They are in %s, not here: you decide."] = "Ce client est à %s, pas ici : à vous de décider.",
	["They want to come to the city you are in: they are somewhere else. You decide."] = "Ce client veut venir dans la ville où vous êtes : il est ailleurs. À vous de décider.",
	["Not known where they are: Invite looks them up first."] = "On ne sait pas où est ce client : Inviter le cherche d'abord.",
	["%s is in %s, not here. Not invited: click Invite again to invite them anyway."] = "%s est à %s, pas ici. Pas d'invitation : cliquez encore sur Inviter pour l'inviter quand même.",
	["%s joined, but is in %s. They are served once they are here."] = "%s a rejoint le groupe, mais se trouve à %s. Le service attend son arrivée.",
	["%s is here now."] = "%s est arrivé.",
	["%s joined and is in %s: your next step takes you there."] = "%s a rejoint le groupe et se trouve à %s : votre prochaine étape vous y emmène.",
	["Go to %s"] = "Aller à %s",
})
local W = {}
ns.Where = W

local function now() return GetTime() end
local function secret(v) return issecretvalue and issecretvalue(v) or false end

-- Towns, English and French. map = the zone's map number, which is how a place is named here; names count anywhere
-- in a text, codes only after "in" / "at" / "à" or as the last word ("if" and "org" are words too); near = the zone
-- at its gates, which counts as being there.
W.TOWNS = {
	{ map = 1453, en = "Stormwind", fr = "Hurlevent", names = { "stormwind city", "stormwind", "hurlevent" }, codes = { "sw" }, near = { 1429 } },
	{ map = 1455, en = "Ironforge", fr = "Forgefer", names = { "ironforge", "forgefer" }, codes = { "if" }, near = { 1426 } },
	{ map = 1457, en = "Darnassus", fr = "Darnassus", names = { "darnassus", "darna" }, codes = { "darn" }, near = { 1438 } },
	{ map = 1454, en = "Orgrimmar", fr = "Orgrimmar", names = { "orgrimmar", "orgri" }, codes = { "org", "og" }, near = { 1411 } },
	{ map = 1456, en = "Thunder Bluff", fr = "les Pitons-du-Tonnerre", names = { "thunder bluff", "thunderbluff", "pitons du tonnerre", "les pitons" }, codes = { "tb" }, near = { 1412 } },
	{ map = 1458, en = "Undercity", fr = "Fossoyeuse", names = { "undercity", "fossoyeuse" }, codes = { "uc" }, near = { 1420 } },
	{ map = 1434, en = "Booty Bay", fr = "Baie-du-Butin", names = { "booty bay", "baie du butin" }, codes = { "bb" } },
	{ map = 1446, en = "Gadgetzan", fr = "Gadgetzan", names = { "gadgetzan", "gadget" }, codes = {} },
	{ map = 1452, en = "Everlook", fr = "Long-guet", names = { "everlook", "long guet" }, codes = {} },
	{ map = 1413, en = "Ratchet", fr = "Cabestan", names = { "ratchet", "cabestan" }, codes = {} },
}
local BY_MAP, NEAR = {}, {}
for _, town in ipairs(W.TOWNS) do
	BY_MAP[town.map] = town
	for _, m in ipairs(town.near or {}) do NEAR[m] = town.map end
end
local AFTER = { "in", "at", "a", "en", "sur", "dans", "inside" }
-- "port to IF" names where they are going, not where they are
local NOT_AFTER = { to = true, vers = true, port = true, portal = true, portail = true, tp = true, pour = true }

-- The towns a normalized text says they are in: { map number = true }, or nil when it names none.
-- The texts looked for, per town, put together once: names[i] = " name ", codes[i] = { pad = " code ",
-- [j] = " in code " for every word of AFTER }.
local PADS = setmetatable({}, { __mode = "k" })
local function pads(town)
	local p = PADS[town]
	if p and p.n == #town.names and p.c == #town.codes then return p end
	p = { n = #town.names, c = #town.codes, names = {}, codes = {} }
	for i, name in ipairs(town.names) do p.names[i] = " " .. name .. " " end
	for i, code in ipairs(town.codes) do
		local c = { pad = " " .. code .. " " }
		for j, before in ipairs(AFTER) do c[j] = " " .. before .. " " .. code .. " " end
		p.codes[i] = c
	end
	PADS[town] = p
	return p
end
function W.TownsIn(t)
	local out
	for _, town in ipairs(W.TOWNS) do
		local hit
		local p = pads(town)
		for i = 1, p.n do
			local pos = t:find(p.names[i], 1, true)
			if pos and not NOT_AFTER[t:sub(1, pos):match("(%S+) $") or ""] then hit = true end
		end
		for i = 1, p.c do
			local c = p.codes[i]
			local pad = c.pad
			local tail = t:sub(-#pad) == pad and t:match("(%S+) %S+ $")
			if tail and not NOT_AFTER[tail] then hit = true end
			-- " in if ": only a line that has the code as a word can have it after "in"
			if t:find(pad, 1, true) then
				for j = 1, #c do
					if t:find(c[j], 1, true) then hit = true end
				end
			end
		end
		if hit then
			out = out or {}
			out[town.map] = true
		end
	end
	return out
end

-- Does the text name any town at all? One look in the word index (Text.lua), for the short way of W.Read.
local TOWN_WORDS
function W.NamesTown(text)
	if not TOWN_WORDS then
		TOWN_WORDS = {}
		for _, town in ipairs(W.TOWNS) do
			for _, name in ipairs(town.names) do TOWN_WORDS[#TOWN_WORDS + 1] = name end
			for _, code in ipairs(town.codes) do TOWN_WORDS[#TOWN_WORDS + 1] = code end
		end
	end
	return T.hasAny(T.normalize(text), TOWN_WORDS) ~= nil
end

local function mapName(id)
	if not (C_Map and C_Map.GetMapInfo and id) then return nil end
	local ok, info = pcall(C_Map.GetMapInfo, id)
	local name = ok and type(info) == "table" and info.name or nil
	return type(name) == "string" and not secret(name) and name ~= "" and name or nil
end
-- The place a zone name is: the number of its map for a town and the zone at its gates, else the name itself.
-- Asked for every chat line, with the zone we stand in: the answer for a name is kept. (Not while the game gives
-- no map names at all: then "no town" could be wrong, and is asked again next time.)
local PLACE_OF, placesKept = {}, 0
local function placeOfName(zone)
	local z = T.normalize(zone)
	local gotNames = false
	for _, town in ipairs(W.TOWNS) do
		for _, name in ipairs(town.names) do
			if z:find(" " .. name .. " ", 1, true) then return town.map, true end
		end
		local own = mapName(town.map)
		gotNames = gotNames or own ~= nil
		if own == zone then return town.map, true end
		for _, near in ipairs(town.near or {}) do
			if mapName(near) == zone then return town.map, true end
		end
	end
	return z, gotNames
end
function W.PlaceOfName(zone)
	if type(zone) ~= "string" or secret(zone) or zone == "" then return nil end
	local kept = PLACE_OF[zone]
	if kept ~= nil then return kept end
	local place, sure = placeOfName(zone)
	if sure then
		if placesKept >= 500 then PLACE_OF, placesKept = {}, 0 end
		PLACE_OF[zone], placesKept = place, placesKept + 1
	end
	return place
end
-- The place of a unit (us, a group member), and the zone's name. Nil when the game does not say.
local ZONE = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
function W.OfUnit(unit)
	if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
	local ok, id = pcall(C_Map.GetBestMapForUnit, unit)
	if not ok or type(id) ~= "number" or secret(id) or id <= 0 then return nil end
	local zone = id
	for _ = 1, 5 do -- a floor or a quarter of a town: its zone
		if BY_MAP[zone] or NEAR[zone] or not C_Map.GetMapInfo then break end
		local good, info = pcall(C_Map.GetMapInfo, zone)
		if not good or type(info) ~= "table" or type(info.mapType) ~= "number" or secret(info.mapType) or info.mapType <= ZONE then break end
		if type(info.parentMapID) ~= "number" or secret(info.parentMapID) or info.parentMapID <= 0 then break end
		zone = info.parentMapID
	end
	if NEAR[zone] then return NEAR[zone], mapName(zone) end
	if BY_MAP[zone] then return zone, mapName(zone) end
	local name = mapName(zone)
	return name and T.normalize(name) or ("map " .. zone), name
end
function W.Here()
	local place, name = W.OfUnit("player")
	local zone = GetRealZoneText and GetRealZoneText() or nil
	if type(zone) ~= "string" or secret(zone) or zone == "" then zone = nil end
	if place and (BY_MAP[place] or not zone) then return place, name or zone end
	return W.PlaceOfName(zone), zone
end
-- What a place is called, in the customer's language where we know it.
function W.Name(place, lang, name)
	local town = BY_MAP[place]
	if town then return (lang or ns.Lang()) == "fr" and town.fr or town.en end
	return name or L["another city"]
end

function W.On()
	if ns.db.otherCity == "any" then return false end
	return not (ns.Net and ns.Net.Travels and ns.Net.Travels())
end
function W.Mode() return ns.db.otherCity == "any" and "any" or ns.db.otherCity == "click" and "click" or "check" end

-- A seller who teleports to customers (Community tab): is this customer somewhere else, and where? place, name, or nil.
-- From the group once they are in it (t.far), else from what they wrote or the game said (t.away).
function W.Travels() return ns.Net ~= nil and ns.Net.Travels ~= nil and ns.Net.Travels() == true end
function W.GoTo(t, here)
	if not (t and W.Travels()) or W.Mode() == "any" then return nil end
	if t.far then return t.far.place, t.far.name end
	local a = t.away
	if a and a.place and a.how ~= "dest" and not t.here then
		here = here or W.Here()
		if here and a.place ~= here then return a.place, a.name end
	end
	return nil
end

-- ---- 1. What they wrote
-- Reads a request (or a later line of theirs) and notes on the ticket what it says about where they are:
--   t.away = { place, name, how = "said" | "dest" | "who" }   somewhere else
--   t.here = true                                             here
-- near: the line came through the zone's own channel, or was said or yelled beside us.
local HERE = { "i m here", "im here", "am here", "here now", "i am at you", "next to you", "just arrived", "i arrived", "arrived", "made it",
	"je suis la", "j y suis", "suis arrive", "je suis arrive", "chuis la" }
function W.Read(t, text, lines, near)
	if W.Mode() == "any" then return end -- "invite anyway": nothing is looked at, nothing is looked up
	-- heard in General of this zone, said or yelled beside us: they are here, with nothing asked of the game
	-- and nothing looked up. (Only a line that names a town is still read: "port to IF" asked in Ironforge.)
	if near and not W.NamesTown(text) then
		t.away, t.here = nil, true
		return
	end
	local here = W.Here()
	if not here then return end
	local n = T.normalize(text)
	-- a module may know better what the towns of its requests mean (a portal: from where, to where)
	local place, asked
	for _, l in ipairs(lines or {}) do
		local m = ns.modules[l.module or ""]
		if m and m.whereFrom and not asked then
			local ok, from, sure = pcall(m.whereFrom, text, l)
			if ok and sure then place, asked = from, true end
		end
	end
	if not asked and (near or W.NamesTown(text)) then
		local named = W.TownsIn(n)
		if named then place = named[here] and here or next(named) end
	end
	if place == "dest" then
		t.away, t.here = { how = "dest" }, nil
	elseif place and place ~= here then
		t.away, t.here = { place = place, how = "said" }, nil
	elseif place == here or near or (t.away and (T.hasAny(n, HERE) or n == " here " or n == " la ")) then
		t.away, t.here = nil, true
	end
end
-- Is the addon free to invite them by itself, as far as the place goes? And if not, why.
function W.MayInvite(t)
	if not W.On() then return true end
	if t.away then return false end
	return W.Mode() ~= "click" or t.here == true
end
function W.Why(t)
	if not W.On() then return nil end
	if t.away then
		if t.away.how == "dest" then return L["They want to come to the city you are in: they are somewhere else. You decide."] end
		return L["They are in %s, not here: you decide."]:format(W.Name(t.away.place, nil, t.away.name))
	end
	if W.Mode() == "click" and not t.here then return L["Not known where they are: Invite looks them up first."] end
	return nil
end

-- ---- 2. What the game tells by itself
local function same(text) return type(text) == "string" and text ~= "" and not secret(text) and text or nil end
-- The zone a player is in, or nil: friends and recent allies only. No click needed, nothing is sent.
function W.Zone(name)
	if type(name) ~= "string" or name == "" then return nil end
	local names = { name }
	local bare = ns.ShortName and ns.ShortName(name)
	if bare and bare ~= name then names[2] = bare end
	local R, F = C_RecentAllies, C_FriendList
	for _, n in ipairs(names) do
		if R and R.GetRecentAllyByFullName then
			local ok, ally = pcall(R.GetRecentAllyByFullName, n)
			local state = ok and type(ally) == "table" and ally.stateData
			if type(state) == "table" and not secret(state.isOnline) and state.isOnline then
				local zone = same(state.currentLocation)
				if zone then return zone end
			end
		end
		if F and F.GetFriendInfo then
			local ok, info = pcall(F.GetFriendInfo, n)
			if ok and type(info) == "table" and not secret(info.connected) and info.connected then
				local zone = same(info.area)
				if zone then return zone end
			end
		end
	end
	return nil
end
-- Notes it on the ticket, unless their own words said it already.
function W.Glance(t)
	if t.away or t.here or W.Mode() == "any" then return end
	local here = W.Here()
	local zone = here and W.Zone(t.name)
	if not zone then return end
	local place = W.PlaceOfName(zone)
	if place == here then t.here = true
	elseif place then t.away = { place = place, name = zone, how = "game" } end
end

-- ---- 3. /who, on a click
-- done(place, zone name) once, or done(nil) when the game gives no answer in time (it answers one such question every
-- few seconds, and somebody can be hidden from it). Call it from a click only.
W.WAIT, W.EVERY = 1.5, 5
local asking, lastAsked = nil, -100
local function answer(place, name)
	local a = asking
	if not a then return end
	asking = nil
	if C_FriendList and C_FriendList.SetWhoToUi then pcall(C_FriendList.SetWhoToUi, false) end
	if a.quiet then -- after this very event has gone round
		C_Timer.After(0.2, function() if not asking then pcall(a.quiet.RegisterEvent, a.quiet, "WHO_LIST_UPDATE") end end)
	end
	a.done(place, name)
end
function W.LookUp(name, done)
	local F = C_FriendList
	if asking or now() - lastAsked < W.EVERY or ns.Refused("SendWho") or not (F and F.SendWho and F.GetWhoInfo and F.GetNumWhoResults and C_Timer and C_Timer.After) then
		return done(nil)
	end
	-- the very question the game asks on a shift-click (its ItemRefHandlers.lua): the exact name, with the two parts of
	-- a WoW Forever name joined the way links join them
	local who = (ns.ShortName and ns.ShortName(name) or name):gsub('"', "")
	if C_NameUtil and C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator then
		local ok, joined = pcall(C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator, who)
		if ok and type(joined) == "string" and joined ~= "" then who = joined end
	end
	local question = type(WHO_TAG_EXACT) == "string" and (WHO_TAG_EXACT .. who) or ('n-"' .. who .. '"')
	lastAsked = now()
	local mine = { key = ns.KeyOf(name), done = done }
	asking = mine
	-- the answer comes to addons, not as lines in chat; the game's Friends window would open itself on it, so that one
	-- answer is kept from it (left alone when the window is open)
	if type(FriendsFrame) == "table" and FriendsFrame.UnregisterEvent and not (FriendsFrame.IsShown and FriendsFrame:IsShown()) then
		mine.quiet = FriendsFrame
		pcall(FriendsFrame.UnregisterEvent, FriendsFrame, "WHO_LIST_UPDATE")
	end
	if F.SetWhoToUi then pcall(F.SetWhoToUi, true) end
	local origin = Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Item or nil
	if not ns.Ask("SendWho", F.SendWho, question, origin) then return answer(nil) end
	C_Timer.After(W.WAIT, function() if asking == mine then answer(nil) end end)
end
ns.On("WHO_LIST_UPDATE", function()
	if not asking then return end
	local F = C_FriendList
	local ok, n = pcall(F.GetNumWhoResults)
	local first, loose, several = ns.FirstName(asking.key or ""), nil, false
	for i = 1, ok and tonumber(n) or 0 do
		local good, info = pcall(F.GetWhoInfo, i)
		if good and type(info) == "table" and type(info.fullName) == "string" and not secret(info.fullName) then
			local key = ns.KeyOf(info.fullName)
			if key == asking.key then return answer(W.PlaceOfName(info.area), info.area) end
			if key and (ns.FirstName(key) or ""):lower() == (first or ""):lower() then several, loose = loose ~= nil, info end
		end
	end
	if loose and not several then return answer(W.PlaceOfName(loose.area), loose.area) end
	answer(nil)
end)

-- ---- 4. In the group
-- t.far = { place, name }: in the group, but in another city. Told once, in party chat; the order waits (Desk.Restage)
-- and goes on by itself when they arrive. Two looks in a row before it counts: the game may be a moment behind.
function W.CheckGroup()
	if not ns.queue then return end
	local here, zone = W.Here()
	local travels = W.Travels() and W.Mode() ~= "any"
	local on, any = (W.On() or travels) and here ~= nil, false
	for _, t in ipairs(ns.queue.tickets) do
		local unit = t.stage ~= "lead" and t.stage ~= "done" and ns.Group.UnitFor(t.key) or nil
		local place, name
		if unit and on then place, name = W.OfUnit(unit) end
		if unit and on and not place and GetRaidRosterInfo and unit:match("^raid%d+$") then -- the map answers for a party only
			local ok, _, _, _, _, _, _, zone = pcall(GetRaidRosterInfo, tonumber(unit:match("%d+")))
			name = ok and same(zone) or nil
			place = name and W.PlaceOfName(name) or nil
		end
		if place and place ~= here and not (W.PlaceOfName(name) == here) then
			t.farSeen = (t.farSeen or 0) + 1
			if t.farSeen >= 2 and (not t.far or t.far.place ~= place) then
				local first = not t.far
				t.far, any = { place = place, name = name }, true
				ns.Desk.Restage(t)
				if first and travels then
					ns.Print(L["%s joined and is in %s: your next step takes you there."]:format(t.short or "?", W.Name(place, nil, name)))
				elseif first then
					ns.Print(L["%s joined, but is in %s. They are served once they are here."]:format(t.short or "?", W.Name(place, nil, name)))
					ns.Desk.Tell(t, "wrongCity", { zone = W.Name(place, t.lang, name), here = W.Name(here, t.lang, zone) })
				end
			end
		elseif t.farSeen or t.far then
			local was = t.far
			t.farSeen, t.far = nil, nil
			if was then
				any = true
				if unit and place then ns.Print(L["%s is here now."]:format(t.short or "?")) end
				ns.Desk.Restage(t)
			end
		end
	end
	if any then ns.Signal("DESK_CHANGED") end
end
ns.Listen("READY", function()
	-- The list of recent allies is NOT asked for here: C_RecentAllies.TryRequestRecentAlliesData is kept for the game's
	-- own windows, and calling it put up "BFF has been blocked from an action only available to the Blizzard UI". Once
	-- the game has loaded the list itself (its recent allies window was open), W.Zone reads it.
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(2, W.CheckGroup) end
end)
