-- A raid icon over a customer's head, so the one to trade with is found in a crowd.
-- This client lets only a secure button set an icon, with the game's own /tm command (addon code is refused, even
-- from a click). So nothing here sets one: it gives the /tm line to the secure buttons of a conversation window.
--   the mark button of the window: sets the icon, or takes it off
--   "Open trade", with "Mark the customer when I open the trade" on: sets it as the trade is asked for
-- GetRaidTargetIndex may hand over a "secret" value, so only "nothing or something" is read from it; which icon a
-- customer carries is what we set ourselves in this session.
local ADDON, ns = ...
local L = ns.L
local M = {}
ns.Marks = M

ns.AddStrings("frFR", {
	["Mark this customer"] = "Marquer ce client",
	["Take the mark off"] = "Retirer la marque",
	["Puts a raid icon over their head, so you find them in a crowd. Your group sees it too. Click again to take it off."] = "Place une icône de raid au-dessus de sa tête, pour le retrouver dans la foule. Votre groupe la voit aussi. Cliquez de nouveau pour la retirer.",
	["Only the raid leader or an assistant can set a mark."] = "Seul le chef de raid ou un assistant peut placer une marque.",
	["No icon is free: six customers carry one already."] = "Aucune icône libre : six clients en portent déjà une.",
})

-- star, circle, diamond, triangle, moon, square. Not the cross and the skull: those say "kill this".
M.ORDER = { 1, 2, 3, 4, 5, 6 }
local set = {} -- player key -> the icon we set

function M.Texture(icon) return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. (icon or 1) end
function M.Auto() return ns.db ~= nil and ns.db.autoMark == true end

local function carrying(unit)
	if not (unit and GetRaidTargetIndex) then return false end
	local ok, cur = pcall(GetRaidTargetIndex, unit)
	return ok and cur ~= nil
end
-- May we set one now? In a party everybody may; in a raid the leader and the assistants.
function M.Can()
	local G = ns.Group
	if not G.InGroup() then return false end
	if G.InRaid() then
		local lead = UnitIsGroupLeader and UnitIsGroupLeader("player")
		local assist = UnitIsGroupAssistant and UnitIsGroupAssistant("player")
		if not (lead or assist) then return false, "raid" end
	end
	return true
end
-- The icon this player carries: the one we set, 0 for one somebody else set, nil for none (or not in the group).
function M.Of(key)
	local unit = key and ns.Group.UnitFor(key)
	if not unit then
		if key then set[key] = nil end
		return nil
	end
	if not GetRaidTargetIndex then return set[key] end
	if carrying(unit) then return set[key] or 0 end
	-- ours, set a moment ago: the game has not said so yet
	if set[key] and (GetTime and GetTime() or 0) - (M.at or 0) < 2 then return set[key] end
	set[key] = nil
	return nil
end
-- The first icon nobody of ours carries. Not the one a module keeps for the seller (the mage's "Find me").
function M.Free()
	local used = {}
	for key, icon in pairs(set) do
		if M.Of(key) then used[icon] = true end
	end
	for _, m in ipairs(ns.ActiveModules()) do
		if m.ownMark then
			local ok, icon = pcall(m.ownMark)
			if ok and tonumber(icon) then used[tonumber(icon)] = true end
		end
	end
	for _, icon in ipairs(M.ORDER) do
		if not used[icon] then return icon end
	end
	return nil
end
-- The /tm line for a press of a secure button, or nil. The game acts on the press or on the release of a click,
-- depending on a setting of its own: the line is given to that one only, so it never runs twice (a second run
-- would take the icon off again). toggle: the mark button, which also takes it off.
function M.Line(key, down, toggle)
	local onDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") and true or false
	if (down and true or false) ~= onDown then return nil end
	local unit = key and ns.Group.UnitFor(key)
	if not unit then return nil end
	local can, why = M.Can()
	if not can then return nil, why end
	local have = M.Of(key)
	if have then
		if not toggle then return nil end
		set[key] = nil
		M.at = nil
		return "/tm [@" .. unit .. "] 0", 0
	end
	local icon = M.Free()
	if not icon then return nil, "full" end
	set[key] = icon
	M.at = GetTime and GetTime() or 0
	return "/tm [@" .. unit .. "] " .. icon, icon
end
-- Why a click did nothing, said once in your chat frame.
function M.Explain(why)
	if why == "raid" then ns.Print(L["Only the raid leader or an assistant can set a mark."])
	elseif why == "full" then ns.Print(L["No icon is free: six customers carry one already."]) end
end
function M.Forget() set = {} end

ns.Listen("READY", function()
	pcall(ns.On, "RAID_TARGET_UPDATE", function() ns.Signal("MARKS_CHANGED") end)
	ns.On("GROUP_ROSTER_UPDATE", function()
		if not ns.Group.InGroup() then set = {} end
	end)
end)
