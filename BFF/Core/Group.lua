-- Group handling: who is in our party or raid, invites, and removing served customers.
local ADDON, ns = ...
local G = {}
ns.Group = G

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
function G.Invite(name)
	if not G.CanInvite() then return false, "leader" end
	if G.Room() <= 0 then
		if ns.db.autoRaid and G.InGroup() and not G.InRaid() and ConvertToRaid then pcall(ConvertToRaid) end
		return false, "full"
	end
	local fn = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
	if fn and pcall(fn, name) then return true end
	return false, "error"
end

-- Only from a click: the client blocks it from timers and events.
function G.Remove(name)
	local fn = (C_PartyInfo and C_PartyInfo.UninviteUnit) or UninviteUnit
	return fn and pcall(fn, name) or false
end
