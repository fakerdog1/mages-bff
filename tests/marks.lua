-- Offline test for the raid icon on a customer (BFF/Core/Marks.lua). Run:  lua5.1 tests/marks.lua
local passed, failed = 0, 0
local function eq(name, got, want)
	local function show(v)
		if type(v) ~= "table" then return tostring(v) end
		local parts = {}
		for i = 1, (v.n or #v) do parts[#parts + 1] = tostring(v[i]) end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	if show(got) == show(want) then passed = passed + 1
	else failed = failed + 1 print("FAIL " .. name .. "\n   got  " .. show(got) .. "\n   want " .. show(want)) end
end

local units, raid, lead, icons, keyDown, clock, printed = { anna = "party1", bob = "party2" }, false, true, {}, false, 100, {}
local listeners, modules = {}, {}
local ns = {
	L = setmetatable({}, { __index = function(_, k) return k end }),
	AddStrings = function() end,
	Listen = function(name, fn) listeners[name] = fn end,
	On = function() end,
	Signal = function() end,
	Print = function(text) printed[#printed + 1] = text end,
	ActiveModules = function() return modules end,
	db = {},
	Group = {
		InGroup = function() return next(units) ~= nil end,
		InRaid = function() return raid end,
		UnitFor = function(key) return units[key] end,
	},
}
function GetRaidTargetIndex(unit) return icons[unit] end
function GetCVarBool() return keyDown end
function GetTime() return clock end
function UnitIsGroupLeader() return lead end
function UnitIsGroupAssistant() return false end
assert(loadfile("BFF/Core/Marks.lua"))("BFF", ns)
local M = ns.Marks
-- a secure button, and what the game does when it acts on it
local function button()
	local b = { a = {} }
	function b:SetAttribute(k, v) self.a[k] = v end
	return b
end
local function act(b)
	if b.a.type ~= "raidtarget" then return end
	if b.a.action == "set" then icons[b.a.unit] = b.a.marker
	elseif b.a.action == "clear" then icons[b.a.unit] = nil end
end
local function press(key, toggle, b) -- a whole click: both edges, the game acts on one
	b = b or button()
	local step, why
	for _, down in ipairs({ true, false }) do
		local s, w = M.Arm(b, key, down, toggle)
		step, why = step or s, why or w
		if M.Acting(down) then act(b) end
	end
	return step and (step.action .. " " .. step.unit .. " " .. step.marker) or nil, why
end

eq("off until switched on", M.Auto(), false)
ns.db.autoMark = true
eq("switched on", M.Auto(), true)
eq("nobody marked", { n = 2, M.Of("anna"), M.Of("carl") }, { n = 2, nil, nil })
-- the game acts on the release (the default): nothing is decided on the press
eq("press edge: nothing", { n = 1, (M.Step("anna", true, true)) }, { n = 1, nil })
local b = button()
eq("a click: the first icon", (press("anna", true, b)), "set party1 1")
eq("the button was given the game's own action", { b.a.type, b.a.unit, b.a.marker, b.a.action }, { "raidtarget", "party1", 1, "set" })
eq("marked", { icons.party1, M.Of("anna") }, { 1, 1 })
clock = clock + 10
eq("still theirs", M.Of("anna"), 1)
eq("the next customer gets the next icon", (press("bob", false)), "set party2 2")
-- opening the trade again must not take the icon off
b = button()
eq("marked already: the trade press does nothing", { n = 1, (press("anna", false, b)) }, { n = 1, nil })
eq("and the button does nothing", { n = 1, b.a.type }, { n = 1, nil })
eq("still marked", icons.party1, 1)
eq("the mark button takes it off", (press("anna", true)), "clear party1 1")
eq("off", { n = 2, icons.party1, M.Of("anna") }, { n = 2, nil, nil })
eq("the freed icon is used again", (press("anna", true)), "set party1 1")
-- an icon somebody else set: something is there, we do not know which
icons.party2 = nil
clock = clock + 10
eq("taken off by someone else", { n = 1, M.Of("bob") }, { n = 1, nil })
icons.party2 = 7
eq("set by someone else", M.Of("bob"), 0)
eq("theirs is left alone by the trade press", { n = 1, (press("bob", false)) }, { n = 1, nil })
icons.party2 = nil
-- the seller's own icon (the mage's "Find me") is never given to a customer
modules[1] = { ownMark = function() return 2 end }
eq("the seller's own icon is skipped", (press("bob", true)), "set party2 3")
modules[1] = nil
-- "cast on key down": the press acts, the release does not
keyDown = true
units.carl = "party3"
eq("key down: nothing on the release", { n = 1, (M.Step("carl", false, true)) }, { n = 1, nil })
eq("key down: a click", (press("carl", true)), "set party3 2")
keyDown = false
-- not in the group: nothing to mark
eq("not in the group", { n = 1, (press("dora", true)) }, { n = 1, nil })
-- in a raid only the leader and assistants may
raid, lead = true, false
units.eve = "raid5"
local none, why = press("eve", true)
eq("raid, not leading", { n = 2, none, why }, { n = 2, nil, "raid" })
M.Explain(why)
eq("said why", #printed, 1)
lead = true
eq("raid leader", (press("eve", true)), "set raid5 4")
-- in a fight a secure button cannot be changed: nothing is decided either
function InCombatLockdown() return true end
units.fay = "raid6"
eq("in combat: left alone", { n = 1, (press("fay", true)) }, { n = 1, nil })
InCombatLockdown = nil
-- a minute later the next press with nothing else to do takes the icon off
function InCombatLockdown() return false end
raid = false
M.Forget()
icons, units = {}, { anna = "party1", bob = "party2" }
press("anna", true)
clock = clock + 30
press("bob", true)
local bar = button()
function bar:GetAttribute(k) return self.a[k] end
local function barPress()
	local who
	for _, down in ipairs({ true, false }) do
		who = M.ArmDue(bar, down) or who
		if M.Acting(down) then act(bar) end
	end
	return who
end
eq("not a minute yet: left alone", { n = 1, barPress() }, { n = 1, nil })
clock = clock + 31
eq("a minute: the oldest goes with the next press", barPress(), "anna")
eq("taken off, the newer one stays", { n = 2, icons.party1, icons.party2 }, { n = 2, nil, 2 })
eq("nothing else is due: the button is put back", { n = 2, barPress(), bar.a.type }, { n = 2, nil, nil })
eq("the other one is untouched by that press", icons.party2, 2)
clock = clock + 30
eq("then the next", barPress(), "bob")
eq("all off", { n = 1, icons.party2 }, { n = 1, nil })
-- six icons at most
raid = false
M.Forget()
icons = {}
for i = 1, 6 do
	units["c" .. i] = "p" .. i
	press("c" .. i, true)
end
units.c7 = "p7"
none, why = press("c7", true)
eq("no icon free", { n = 2, none, why }, { n = 2, nil, "full" })
eq("texture", M.Texture(3), "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3")
print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
