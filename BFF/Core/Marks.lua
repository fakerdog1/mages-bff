-- A raid icon over a customer's head, so the one to trade with is found in a crowd.
-- This client lets only a secure button set an icon: addon code is refused, even from a click, and so is the /tm
-- command in a button's macro text ("blocked from an action only available to the Blizzard UI", seen in game on
-- 2026-12-14). The game's secure buttons have an action of their own for it (type "raidtarget", with unit, marker
-- and action "set" or "clear"): M.Arm gives that to the secure buttons of a conversation window.
--   the mark button of the window: sets the icon, or takes it off
--   the next step and the one-key bar, when the step is opening the trade and "Mark the customer when I open the
--   trade" is on: the press sets the icon as the trade is asked for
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
local since = {} -- player key -> when
M.LIFE = 60 -- seconds an icon stays before the next press takes it off again (M.ArmDue)
local function clock() return GetTime and GetTime() or 0 end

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
-- Does the game act on this edge of the click? On the press or on the release, by a setting of its own.
function M.Acting(down)
	local onDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") and true or false
	return (down and true or false) == onDown
end
-- What a press should do: { unit = , marker = , action = "set" | "clear" }, or nil and why not. Asked once per
-- click, on the edge the game acts on (a second asking would undo the first). toggle: the mark button, which also
-- takes the icon off; without it an icon that is there is left alone.
function M.Step(key, down, toggle)
	if not M.Acting(down) then return nil end
	local unit = key and ns.Group.UnitFor(key)
	if not unit then return nil end
	local can, why = M.Can()
	if not can then return nil, why end
	local have = M.Of(key)
	if have then
		if not toggle then return nil end
		set[key] = nil
		M.at = nil
		return { unit = unit, marker = have > 0 and have or 1, action = "clear" }
	end
	local icon = M.Free()
	if not icon then return nil, "full" end
	set[key] = icon
	M.at = clock()
	since[key] = M.at
	return { unit = unit, marker = icon, action = "set" }
end
-- Gives a secure button what this press should do, before the game acts on it (PreClick, out of combat). On the
-- other edge of the click nothing is changed. Returns the step, or nil and why not.
function M.Arm(b, key, down, toggle)
	if not M.Acting(down) or (InCombatLockdown and InCombatLockdown()) then return nil end
	local s, why = M.Step(key, down, toggle)
	b:SetAttribute("type", s and "raidtarget" or nil)
	b:SetAttribute("unit", s and s.unit or nil)
	b:SetAttribute("marker", s and s.marker or nil)
	b:SetAttribute("action", s and s.action or nil)
	return s, why
end
-- An icon we set a minute ago has done its work. The game takes an icon off only on a press of yours, like it sets
-- one: so the next press of the one-key bar or of a next-step button that has nothing protected of its own to do
-- (a trade, the idle bar; not a cast) takes the oldest such icon off. Called from PreClick after M.Arm had nothing
-- to set. Returns the player it was taken from, or nil; then a button left on "raidtarget" is put back to nothing,
-- so an old press is never repeated on someone else.
function M.ArmDue(b, down)
	if not M.Acting(down) or (InCombatLockdown and InCombatLockdown()) then return nil end
	local now, who, oldest = clock(), nil, nil
	for key in pairs(set) do
		local at = since[key] or 0
		if now - at >= M.LIFE and M.Of(key) and (not oldest or at < oldest) then who, oldest = key, at end
	end
	local unit = who and M.Can() and ns.Group.UnitFor(who)
	if not unit then
		if b.GetAttribute and b:GetAttribute("type") == "raidtarget" then b:SetAttribute("type", nil) end
		return nil
	end
	set[who], since[who] = nil, nil
	b:SetAttribute("type", "raidtarget")
	b:SetAttribute("unit", unit)
	b:SetAttribute("marker", 1)
	b:SetAttribute("action", "clear")
	return who -- (no repaint from here: it would put this very button back before the game acts on it)
end
-- Why a click did nothing, said once in your chat frame.
function M.Explain(why)
	if why == "raid" then ns.Print(L["Only the raid leader or an assistant can set a mark."])
	elseif why == "full" then ns.Print(L["No icon is free: six customers carry one already."]) end
end
function M.Forget() set, since = {}, {} end

ns.Listen("READY", function()
	pcall(ns.On, "RAID_TARGET_UPDATE", function() ns.Signal("MARKS_CHANGED") end)
	ns.On("GROUP_ROSTER_UPDATE", function()
		if not ns.Group.InGroup() then set, since = {}, {} end
	end)
end)
