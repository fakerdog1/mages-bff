-- Group handling: who is in our party or raid, invites, and removing served customers.
local ADDON, ns = ...
local L = ns.L
local G = {}
ns.Group = G

ns.AddStrings("frFR", {
	["Asked the group leader to invite %s."] = "Demande envoyée au chef de groupe pour inviter %s.",
	["The group is full."] = "Le groupe est complet.",
})

function G.InGroup() return IsInGroup and IsInGroup() or false end
function G.InRaid() return IsInRaid and IsInRaid() or false end

function G.Units()
	local units = {}
	if G.InRaid() then
		for i = 1, 40 do
			if UnitExists("raid" .. i) and not UnitIsUnit("raid" .. i, "player") then units[#units + 1] = "raid" .. i end
		end
	elseif G.InGroup() then
		for i = 1, 4 do
			if UnitExists("party" .. i) then units[#units + 1] = "party" .. i end
		end
	end
	return units
end

-- Every way a unit's name can be written, lower case ("anna", "anna stone", "anna-market").
local function unitKeys(unit)
	local keys = {}
	local ok, first, second = pcall(UnitName, unit)
	if ok and type(first) == "string" and first ~= "" then
		keys[#keys + 1] = first:lower()
		if type(second) == "string" and second ~= "" then
			keys[#keys + 1] = (first .. " " .. second):lower()
			keys[#keys + 1] = (first .. "-" .. second):lower()
		end
	end
	if GetUnitName then
		local ok2, n = pcall(GetUnitName, unit, true)
		if ok2 and type(n) == "string" then keys[#keys + 1] = n:lower() end
	end
	return keys
end
G.UnitKeys = unitKeys

-- Does a name from chat (key) belong to this unit? The first name alone is enough: chat gives "Anna-Market" or
-- "Anna Stone", the unit may give just "Anna".
local function sameName(key, unit)
	local first = key:match("^[^ %-]+") or key
	for _, k in ipairs(unitKeys(unit)) do
		if k == key or k == first then return true end
	end
	return false
end
G.SameName = sameName

-- The group unit of a player key, or nil.
function G.UnitFor(key)
	if not key then return nil end
	for _, unit in ipairs(G.Units()) do
		if sameName(key, unit) then return unit end
	end
	return nil
end

function G.CanInvite()
	if not G.InGroup() then return true end
	if UnitIsGroupLeader and UnitIsGroupLeader("player") then return true end
	return G.InRaid() and UnitIsGroupAssistant and UnitIsGroupAssistant("player") or false
end

function G.Room()
	if not G.InGroup() then return 4 end
	local n = (GetNumGroupMembers and GetNumGroupMembers()) or 1
	return (G.InRaid() and 40 or 5) - n
end

-- Returns true, or false and a reason: "leader" (we may not invite) or "full".
-- suggest = in a group someone else leads, the invite goes to the leader as a suggestion (the game asks them "X would
-- like to invite Y"), and the answer is true, "suggested". By a click always; by the addon itself once per customer
-- (suggest = "auto", Desk), and never when their group is full already or inside a dungeon.
function G.MayAsk() -- may the addon ask the leader by itself now?
	return ns.db.suggest ~= false and G.Room() > 0 and not (ns.Radar and ns.Radar.InInstance and ns.Radar.InInstance())
end
function G.Invite(name, suggest)
	local mine = G.CanInvite()
	if not mine and (not suggest or (suggest == "auto" and not G.MayAsk())) then return false, "leader" end
	if G.Room() <= 0 then
		if mine and ns.db.autoRaid and G.InGroup() and not G.InRaid() and ConvertToRaid then ns.Ask("ConvertToRaid", ConvertToRaid) end
		return false, "full"
	end
	local fn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
	local probe = ns.InviteProbe
	local elapsed = mine and probe and probe.started and (debugprofilestop() - probe.started) * 1000
	if fn and pcall(fn, name) then
		if elapsed and elapsed >= 0 then
			probe.started = nil
			pcall(probe.record, elapsed)
		end
		return true, (not mine) and "suggested" or nil
	end
	return false, "error"
end
-- An invite from a click, with a word in your chat frame when it went to the leader or the group is full.
function G.InviteClicked(name)
	local ok, why = G.Invite(name, true)
	local short = ns.ShortName and ns.ShortName(name) or name
	if ok and why == "suggested" then ns.Print(L["Asked the group leader to invite %s."]:format(tostring(short or name)))
	elseif why == "full" then ns.Print(L["The group is full."]) end
	return ok, why
end

-- Only from a click: the client blocks it from timers and events.
function G.Remove(name)
	local fn = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
	return fn and pcall(fn, name) or false
end
