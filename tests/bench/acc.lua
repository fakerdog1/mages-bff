-- Accuracy of one addon over the corpus. From the project folder:
--   lua5.1 tests/bench/acc.lua <label> <sells: portal,enchant> <folder> <Addon[,Addon2]> <setup.lua> [LOOSE]
-- Every line is given once in one long game; each answer that differs from the corpus is then asked again
-- alone in a fresh game (so what an earlier customer left behind never counts against an addon).
local label, sells, dir, name, setup, loose = arg[1], arg[2], arg[3], arg[4], arg[5], arg[6]
local CASES = dofile("tests/bench/cases.lua")
local function sh(env)
	local cmd = ("SCEN=tests/bench/cases.lua %s %s lua5.1 tests/bench/run.lua '%s' %s %s 2>/dev/null"):format(env, loose and "LOOSE=1" or "", dir, name, setup)
	local p = io.popen(cmd)
	local out = p:read("*a")
	p:close()
	return out
end
local got = {}
for i, v in sh("ACC=1"):gmatch("(%d+)\t(%d)") do got[tonumber(i)] = v == "1" end
local sold = {}
for k in sells:gmatch("[^,]+") do sold[k] = true end
local function want(c) -- what this addon should do with the line: invite only for an order of something it sells
	if c[4] == nil then return nil end
	return c[4] and sold[c[3]] or false
end
local again = 0
for i, c in ipairs(CASES) do
	local w = want(c)
	if w ~= nil and got[i] ~= w then
		again = again + 1
		local r = sh("ONE=" .. i)
		got[i] = r:find("now", 1, true) ~= nil or r:find("late", 1, true) ~= nil
	end
end
local groups, order = {}, {}
for i, c in ipairs(CASES) do
	local g = groups[c[5]]
	if not g then g = { n = 0, inv = 0, want = c[4], kind = c[3], miss = {} } groups[c[5]] = g order[#order + 1] = c[5] end
	g.n = g.n + 1
	if got[i] then g.inv = g.inv + 1 end
	local w = want(c)
	if w ~= nil and got[i] ~= w and #g.miss < 400 then g.miss[#g.miss + 1] = c[1] end
end
local fh = io.open(os.getenv("OUT") or "/dev/null", "w")
for _, k in ipairs(order) do
	local g = groups[k]
	print(("%s\t%s\t%s\t%d\t%d"):format(label, k, g.want == nil and "?" or (g.want and sold[g.kind]) and "invite" or (sold[g.kind] or g.kind == "none") and "no" or "not sold", g.inv, g.n))
	for _, m in ipairs(g.miss) do fh:write(label, "\t", k, "\t", m, "\n") end
end
fh:close()
io.stderr:write(label, ": asked again alone ", again, "\n")
