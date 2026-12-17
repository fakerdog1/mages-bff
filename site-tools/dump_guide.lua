-- Prints what the addon itself says about its options, texts and versions, for the plain-text guide on the website
-- (gen_ai.py). Nothing is typed twice: the sentences, the explanations, the choices and the defaults come from the
-- running code, in the language asked for.
-- Run from the addon folder:  lua5.1 site-tools/dump_guide.lua enUS|frFR
local locale = arg[1] or "enUS"
local src = {}
for line in io.lines("tests/smoke.lua") do
	if line:match("^db%.sign = false") then break end
	src[#src + 1] = line
end
src = table.concat(src, "\n")
-- frames remember what kind they are and where they hang
-- (the stand-in may already take a parent and a template; the line break before "frames" is kept)
local hooked
src = src:gsub("function CreateFrame%(kind, name%)", "function CreateFrame(kind, name, parent)", 1)
src, hooked = src:gsub("local f = widget%(%)(%s+)frames", "local f = widget() f._kind, f._parent, f._n = kind, parent, #frames%1frames", 1)
assert(hooked == 1, "dump_guide: CreateFrame in tests/smoke.lua changed shape, update the two lines above")
local quiet = print
print = function() end
arg = { [0] = "tests/smoke.lua", locale }
local frames = assert(loadstring(src .. "\nreturn frames", "@dump"))()
local L, db = BFF.L, BFF.db

local function plain(s)
	s = tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("||", "|")
	return (s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end
local function q(v)
	if type(v) == "table" then
		if #v > 0 or next(v) == nil then
			local o = {}
			for i, x in ipairs(v) do o[i] = q(x) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		local keys, o = {}, {}
		for k in pairs(v) do keys[#keys + 1] = k end
		table.sort(keys)
		for i, k in ipairs(keys) do o[i] = q(k) .. ":" .. q(v[k]) end
		return "{" .. table.concat(o, ",") .. "}"
	elseif type(v) == "string" then
		return '"' .. v:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"'
	end
	return tostring(v)
end
-- a local of one of the addon's functions, by name (the lists are private to their files)
local function reach(fn, name, seen, deep)
	seen, deep = seen or {}, deep or 0
	if seen[fn] or deep > 4 then return nil end
	seen[fn] = true
	local inner = {}
	for i = 1, 60 do
		local n, v = debug.getupvalue(fn, i)
		if not n then break end
		if n == name then return v end
		if type(v) == "function" then inner[#inner + 1] = v end
	end
	for _, f in ipairs(inner) do
		local v = reach(f, name, seen, deep + 1)
		if v ~= nil then return v end
	end
end

-- drop-downs keep their choices
local dropdown = BFF.UI.Dropdown
BFF.UI.Dropdown = function(parent, width, label, list, get, set)
	local b = dropdown(parent, width, label, list, get, set)
	b._list, b._get, b._parent = list, get, b._parent or parent
	return b
end
local got
GameTooltip = setmetatable({ SetText = function(_, t) got = { plain(t) } end,
	AddLine = function(_, t) if got then got[#got + 1] = plain(t) end end }, { __index = function() return function() end end })
-- what hovering it says: its sentence and the explanation under it
local function hover(f)
	got = nil
	local fn = f.scripts and f.scripts.OnEnter
	if fn then pcall(fn, f) end
	return got
end
local function describe(f)
	local tip = hover(f) or {}
	local out = { label = tip[1], tip = table.concat(tip, " ", 2) }
	if f._list then
		out.kind, out.choices = "choice", {}
		local list = type(f._list) == "function" and f._list() or f._list
		for _, c in ipairs(list) do
			out.choices[#out.choices + 1] = plain(c[2])
			if c[1] == f._get() then out.default = plain(c[2]) end
		end
		out.default = out.default or out.choices[1]
	elseif f._kind == "CheckButton" then
		out.kind, out.default = "tick", f.checked and "on" or "off"
	elseif f._kind == "EditBox" then
		out.kind, out.default = "field", plain(f.text)
	else
		out.kind, out.button = "button", plain(f.text)
	end
	return out
end

db.setupDone = true
local out = { version = BFF.VERSION, tabs = {}, settings = {}, pages = {}, messages = {}, news = {} }

-- every tab, built and refreshed once
local defs = reach(BFF.UI.AddPage, "defs")
BFF.UI.ShowPage("desk") -- builds them, and puts them in their order
local built = reach(BFF.UI.ShowPage, "pages")
for _, d in ipairs(defs) do
	BFF.UI.ShowPage(d.id)
	out.tabs[#out.tabs + 1] = { id = d.id, title = plain(d.title) }
end
for _, d in ipairs(defs) do BFF.UI.ShowPage(d.id) end

-- Settings, section by section, in the order they stand there
local page = reach(BFF.UI.SettingsFind, "page")
for _, id in ipairs(page.order) do
	BFF.UI.ShowPage("settings") BFF.UI.SettingsSection(id)
	local sec = page.sections[id]
	sec.open = true
	BFF.UI.Refresh()
	local s = { id = id, title = plain(sec.title), rows = {} }
	for _, r in ipairs(sec.rows) do
		local o
		for _, x in ipairs(page.options) do if x.row == r then o = x end end
		local row = { text = o and plain(o.text), tip = o and plain(o.tip), more = r.more or false, parts = {} }
		if not o and r.text then row.note = plain(r.text.text) end
		for _, f in ipairs(frames) do
			if f._parent == r then row.parts[#row.parts + 1] = describe(f) end
		end
		if row.text or (row.note and row.note ~= "") then s.rows[#s.rows + 1] = row end
	end
	out.settings[#out.settings + 1] = s
end

-- ticks and drop-downs with an explanation on the other tabs
local settingsRoot = page.frame
local roots = {}
for _, d in ipairs(defs) do
	for _, p in ipairs(built) do if p.id == d.id then roots[p.page] = d end end
end
local function pageOf(f)
	local guard = 0
	while f and guard < 40 do
		if f == settingsRoot then return nil end
		if roots[f] then return roots[f] end
		f, guard = rawget(f, "_parent"), guard + 1
	end
end
for _, d in ipairs(defs) do
	if d.id ~= "settings" then
		BFF.UI.ShowPage(d.id)
		local p, seen = { id = d.id, title = plain(d.title), parts = {} }, {}
		for _, f in ipairs(frames) do
			if pageOf(f) == d and (f._kind == "CheckButton" or f._list or f._kind == "Button" or f._kind == "EditBox") then
				local x = describe(f)
				if x.label and x.label ~= "" and x.tip ~= "" and not seen[x.label] then seen[x.label] = true p.parts[#p.parts + 1] = x end
			end
		end
		out.pages[#out.pages + 1] = p
	end
end

-- every text the addon can send
if BFF.Texts and BFF.Texts.Open then pcall(BFF.Texts.Open) end
local list = reach(BFF.Texts.Open, "LIST") or {}
for _, m in ipairs(list) do
	local lang = locale == "frFR" and "fr" or "en"
	out.messages[#out.messages + 1] = { key = m[1], how = plain(L[m[2]]), when = plain(L[m[3]]), text = plain(BFF.MSG_DEFAULTS[lang][m[1]] or BFF.MSG_DEFAULTS.en[m[1]]) }
end
for _, v in ipairs(BFF.News.CHANGES) do
	local lines = {}
	for i, t in ipairs(v[2]) do lines[i] = plain(L[t]) end
	out.news[#out.news + 1] = { version = v[1], lines = lines }
end
-- why a request is listed and not invited for: the sentences of the pop-up and of the conversation window
out.reasons = {}
for i, r in ipairs({ "Shop closed: you decide.", "You are away (AFK): you decide.", "Automation is off: you decide.", "Not sure this is a request: you decide.",
	"Someone else leads your group and cannot be asked to invite them: you decide.", "Not sure which one they mean: you decide.",
	"Your setting for this service is to do nothing.", "They are in %s, not here: you decide.", "Not known where they are: Invite looks them up first.",
	"They want to come to the city you are in: they are somewhere else. You decide.",
	"They were in your group and left: left alone, unless they ask for something else or whisper you.",
	"They declined a moment ago: left alone for now.", "Whispered a moment ago: left alone for now.",
	"Not invited automatically for this kind of request." }) do out.reasons[i] = plain(L[r]) end
quiet(q(out))
