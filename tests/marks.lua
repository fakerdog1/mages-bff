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
-- what the game does with a /tm line
local function run(line)
	local unit, icon = line:match("^/tm %[@(%w+)%] (%d)$")
	icons[unit] = tonumber(icon) ~= 0 and tonumber(icon) or nil
end

eq("off until switched on", M.Auto(), false)
ns.db.autoMark = true
eq("switched on", M.Auto(), true)
eq("nobody marked", { n = 2, M.Of("anna"), M.Of("carl") }, { n = 2, nil, nil })
-- the game acts on the release (the default): nothing on the press
eq("press: nothing", { n = 1, (M.Line("anna", true, true)) }, { n = 1, nil })
local line, icon = M.Line("anna", false, true)
eq("release: the first icon", { line, icon }, { "/tm [@party1] 1", 1 })
eq("ours at once, before the game says so", M.Of("anna"), 1)
run(line)
clock = clock + 10
eq("still theirs", M.Of("anna"), 1)
line, icon = M.Line("bob", false, false)
eq("the next customer gets the next icon", { line, icon }, { "/tm [@party2] 2", 2 })
run(line)
-- opening the trade again must not take the icon off
eq("marked already: the trade press sets nothing", { n = 1, (M.Line("anna", false, false)) }, { n = 1, nil })
line, icon = M.Line("anna", false, true)
eq("the mark button takes it off", { line, icon }, { "/tm [@party1] 0", 0 })
run(line)
eq("off", { n = 1, M.Of("anna") }, { n = 1, nil })
eq("the freed icon is used again", select(2, M.Line("anna", false, true)), 1)
run("/tm [@party1] 1")
-- an icon somebody else set: something is there, we do not know which
icons.party2 = nil
clock = clock + 10
eq("taken off by someone else", { n = 1, M.Of("bob") }, { n = 1, nil })
icons.party2 = 7
eq("set by someone else", M.Of("bob"), 0)
eq("theirs is left alone by the trade press", { n = 1, (M.Line("bob", false, false)) }, { n = 1, nil })
icons.party2 = nil
-- the seller's own icon (the mage's "Find me") is never given to a customer
modules[1] = { ownMark = function() return 2 end }
eq("the seller's own icon is skipped", select(2, M.Line("bob", false, true)), 3)
modules[1] = nil
-- "cast on key down": the press acts, the release does not
keyDown = true
units.carl = "party3"
eq("key down: nothing on the release", { n = 1, (M.Line("carl", false, true)) }, { n = 1, nil })
eq("key down: on the press", (M.Line("carl", true, true)), "/tm [@party3] 2")
keyDown = false
-- not in the group: nothing to mark
eq("not in the group", { n = 1, (M.Line("dora", false, true)) }, { n = 1, nil })
-- in a raid only the leader and assistants may
raid, lead = true, false
units.eve = "raid5"
local none, why = M.Line("eve", false, true)
eq("raid, not leading", { n = 2, none, why }, { n = 2, nil, "raid" })
M.Explain(why)
eq("said why", #printed, 1)
lead = true
eq("raid leader", (M.Line("eve", false, true)), "/tm [@raid5] 4")
-- six icons at most
raid = false
M.Forget()
icons = {}
for i = 1, 6 do
	units["c" .. i] = "p" .. i
	local l = M.Line("c" .. i, false, true)
	run(l)
end
units.c7 = "p7"
none, why = M.Line("c7", false, true)
eq("no icon free", { n = 2, none, why }, { n = 2, nil, "full" })
eq("texture", M.Texture(3), "Interface\\TargetingFrame\\UI-RaidTargetingIcon_3")
print(("%d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
