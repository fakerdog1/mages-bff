-- Draws the conversation windows and the request pop-up as a web page, from the addon's own code: every frame, texture
-- and text is placed by the anchors the code gives it. It shows overlaps, cut-off text and sizes without the game;
-- it is not the game's own drawing (fonts and button art are stand-ins).
-- Run:  lua5.1 tests/draw.lua out.html [frFR|enUS] [WIDTHxHEIGHT|tabs]     then open or screenshot out.html
local out, locale, SIZE = arg[1] or "draw.html", arg[2], arg[3]
local src = {}
for line in io.lines("tests/smoke.lua") do
	if line:match("^check%(\"default portal price\"") then break end
	src[#src + 1] = line
end
src = table.concat(src, "\n")
-- the stand-in widget of the smoke test, replaced by one that remembers where things are
local a = src:find("local function widget()", 1, true)
local b = src:find("\nfunction CreateFrame", a, true)
src = src:sub(1, a - 1) .. [[
ALL = {}
local function plain(t) return (tostring(t or ""):gsub("|T.-|t", "##"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")) end
PLAIN = plain
local FONT = { GameFontNormalLarge = { 16, "#ffd100" }, GameFontNormal = { 12, "#ffd100" }, GameFontNormalSmall = { 10, "#ffd100" },
	GameFontHighlight = { 12, "#ffffff" }, GameFontHighlightSmall = { 10, "#ffffff" }, GameFontHighlightLarge = { 16, "#ffffff" },
	GameFontDisable = { 12, "#808080" }, GameFontDisableSmall = { 10, "#808080" } }
local M = {}
local function new(kind, parent, name, template)
	local w = setmetatable({ kind = kind, parent = parent, name = name, template = template, pts = {}, scripts = {}, events = {}, attrs = {}, shown = true, alpha = 1 }, { __index = function(_, k)
		if M[k] then return M[k] end
		if type(k) == "string" and k:match("^[A-Z]") then return function() end end
	end })
	ALL[#ALL + 1] = w
	w._order = #ALL
	return w
end
function widget() return new("Frame", nil) end
function M:SetScript(n, fn) self.scripts[n] = fn end
function M:HookScript(n, fn) self.scripts[n] = fn end
function M:RegisterEvent(e) self.events[e] = true end
function M:CreateFontString(_, _, font) local f = new("Font", self) f.font = FONT[font] or FONT.GameFontNormal return f end
function M:CreateTexture(_, layer) local t = new("Texture", self) t.layer = layer return t end
function M:SetFontObject(font) self.font = FONT[font] or self.font end
function M:SetNormalFontObject(font) self.bfont = FONT[font] end
function M:IsShown() return self.shown end
M.IsVisible = M.IsShown
function M:SetShown(on) self.shown = on and true or false end
function M:Show() self.shown = true end
function M:Hide() self.shown = false end
function M:SetText(t) self.text = t end
function M:GetText() return self.text or "" end
function M:SetTextColor(r, g, b) self.color = { r, g, b } end
function M:SetAlpha(v) self.alpha = v end
function M:SetColorTexture(r, g, b, al) self._fill, self.tex = { r, g, b, al or 1 }, nil end
function M:SetTexture(t) self.tex = t end
function M:SetNormalTexture(t) self._art = t end
function M:SetNormalAtlas(t) self._glyph = t:find("Expand") and "□" or "_" end
function M:SetBackdropBorderColor(r, g, b) self._edge = { r, g, b, 1 } end
function M:SetBackdropColor(r, g, b, al) self._back = { r, g, b, al or 1 } end
function M:SetSize(w, h) self.w0, self.h0 = w, h end
function M:SetWidth(w) self.w0 = w end
function M:SetHeight(h) self.h0 = h end
function M:SetEnabled(v) self._off = not v end
function M:SetJustifyH(v) self.jh = v end
function M:SetWordWrap(v) self.wrap = v end
function M:SetMaxLines(v) self.maxLines = v end
function M:SetSpacing(v) self.spacing = v end
function M:SetClipsChildren(v) self._clip = v end
function M:SetChecked(v) self.checked = v end
function M:GetChecked() return self.checked end
function M:SetAttribute(k, v) self.attrs[k] = v end
function M:GetAttribute(k) return self.attrs[k] end
function M:SetID(v) self.id = v end
function M:GetID() return self.id end
function M:HasFocus() return false end
function M:GetFrameLevel() return 1 end
function M:ClearAllPoints() self.pts = {} end
function M:SetAllPoints() self.pts = { { "TOPLEFT", self.parent, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", self.parent, "BOTTOMRIGHT", 0, 0 } } end
function M:SetPoint(p, r, rp, x, y)
	if type(r) == "number" then r, rp, x, y = nil, nil, r, rp end
	if type(r) == "string" then r, rp, x, y = nil, r, rp, x end
	if type(rp) == "number" then rp, x, y = nil, rp, x end
	local e = { p, r or self.parent or UIParent, rp or p, tonumber(x) or 0, tonumber(y) or 0 }
	for i, q in ipairs(self.pts) do if q[1] == p then self.pts[i] = e return end end
	self.pts[#self.pts + 1] = e
end
function M:GetPoint() local q = self.pts[1] if q then return q[1], q[2], q[3], q[4], q[5] end return "CENTER", nil, "CENTER", 0, 0 end
function M:GetStringWidth() return #plain(self.text) * (self.font or FONT.GameFontNormal)[1] * 0.53 end
function M:lines()
	local w = self.w0 or (RECT(self).r - RECT(self).l)
	if self.wrap == false or not w or w <= 0 then return 1 end
	return math.min(self.maxLines or 99, math.max(1, math.ceil(self:GetStringWidth() / w)))
end
function M:GetStringHeight() return self:lines() * ((self.font or FONT.GameFontNormal)[1] * 1.2 + (self.spacing or 0)) end
function M:GetEffectiveScale() return 1 end
function M:GetWidth() local r = RECT(self) return r.r - r.l end
function M:GetHeight() local r = RECT(self) return r.t - r.b end
function M:GetSize() return self:GetWidth(), self:GetHeight() end
function M:GetLeft() return RECT(self).l end
function M:GetRight() return RECT(self).r end
function M:GetTop() return RECT(self).t end
-- y grows upwards, as in the game
local busy = {}
function RECT(f)
	if f == UIParent then return { l = 0, r = 1600, b = 0, t = 900 } end
	if busy[f] then return { l = 0, r = 0, b = 0, t = 0 } end
	busy[f] = true
	local l, r, t, bt, cx, cy
	for _, q in ipairs(f.pts) do
		local R = RECT(q[2])
		local p, rp = q[1], q[3]
		local x = (rp:find("LEFT") and R.l or rp:find("RIGHT") and R.r or (R.l + R.r) / 2) + q[4]
		local y = (rp:find("TOP") and R.t or rp:find("BOTTOM") and R.b or (R.t + R.b) / 2) + q[5]
		if p:find("LEFT") then l = x elseif p:find("RIGHT") then r = x else cx = x end
		if p:find("TOP") then t = y elseif p:find("BOTTOM") then bt = y else cy = y end
	end
	local w, h = f.w0, f.h0
	if l and r then w = r - l end
	if f.kind == "Font" and not w then w = f:GetStringWidth() end
	w = w or 0
	if not l then l = r and r - w or (cx or 0) - w / 2 end
	r = l + w
	if not (t and bt) then
		if f.kind == "Font" then
			local size = (f.font or FONT.GameFontNormal)[1]
			local n = 1
			if f.wrap ~= false and w > 0 then n = math.min(f.maxLines or 99, math.max(1, math.ceil(f:GetStringWidth() / w))) end
			h = n * (size * 1.2 + (f.spacing or 0))
		end
		h = h or 0
		if t then bt = t - h elseif bt then t = bt + h else t = (cy or 0) + h / 2 bt = t - h end
	end
	busy[f] = nil
	return { l = l, r = r, t = t, b = bt }
end
]] .. src:sub(b)
src = src:gsub("function CreateFrame%(kind, name%).-\n", function()
	return "function CreateFrame(kind, name, parent, template) local f = widget() f.kind, f.parent, f.name, f.template = kind, parent or UIParent, name, template if template and template:find('UIPanelButton') then f.button = true end if kind == 'EditBox' then f.edit = true end frames[#frames + 1] = f if name then _G[name] = f end return f end\n"
end, 1)
src = src .. [==[

local out, SIZE = ...
local D = BFF.Desk
db.prices.portal = { mode = "fixed_tip", amount = 2000 }
db.prices.enchant = { mode = "mats_fee", amount = 15000 }
db.setupDone = true
local names = { [14344] = "Large Brilliant Shard", [11178] = "Large Radiant Shard", [7078] = "Essence of Fire", [16204] = "Illusion Dust", [12811] = "Righteous Orb" }
GetItemInfo = function(id) if names[id] then return names[id], "|cff0070dd|Hitem:" .. id .. "|h[" .. names[id] .. "]|h|r" end end
GetSpellLink = function(id) return "|cffffd000|Henchant:" .. id .. "|h[Enchant " .. id .. "]|h|r" end
local recipes = {}
for id, r in pairs(BFFEnchantCharDB.recipes) do recipes[id] = r end
recipes[20034].reagents = { { id = 14344, count = 4, name = names[14344] }, { id = 12811, count = 2, name = names[12811] } }
recipes[13898] = { name = "Enchant Weapon - Fiery Weapon", reagents = { { id = 11178, count = 4, name = names[11178] }, { id = 7078, count = 1, name = names[7078] } } }
BFFEnchantCharDB.recipes = recipes
Auctionator = { API = { v1 = { ConvertToSearchString = function() return "x" end, CreateShoppingList = function() end,
	GetAuctionPriceByItemID = function(_, id) return 4200 + id end } } }
db.ui.style, db.ui.chatWindows = "chat", "separate"
db.ui.chatAt = { side = "LEFT", inset = 20, top = -20 }
if SIZE == "tabs" then db.ui.chatWindows = "tabs"
elseif SIZE == "small" or SIZE == "one" or SIZE == "turn" or SIZE == "busy" then
	db.ui.chatOpen = SIZE == "one" and "one" or nil
	db.ui.chatOrder = SIZE == "turn" and "turn" or nil
elseif SIZE then db.ui.chatOpen, db.ui.chatLarge = "all", true db.ui.chatSize = { w = tonumber(SIZE:match("^%d+")), h = tonumber(SIZE:match("%d+$")) } end
-- 1: in the group, a mixed order with a guess, the materials half in
trade("LF enchanter fiery weapon", "Annabelle") join("Annabelle") advance(2)
whisper("and crusader pls, also a portal to sw", "Annabelle")
local an = ticket("Annabelle")
for _, l in ipairs(an.lines) do if l.item == "weapon:fiery:" then l.guess = true end end
an.matsGot = { [14344] = 4, [12811] = 1 }
an.paid = 5000
whisper("hey, i have most of it. where are you standing? i am near the bank and can come over", "Annabelle")
fire("CHAT_MSG_WHISPER_INFORM", "by the auction house door, take your time", "Annabelle-Market") advance(1)
fire("CHAT_MSG_PARTY", "ok omw", "Annabelle-Market") advance(1)
db.customers.annabelle.note, db.customers.annabelle.visits, db.customers.annabelle.paid = "friend of Bob", 3, 24000
BFF.ChatWindows.Open("Annabelle-Market")
-- 2: the same order, materials on view
BFF.ChatWindows.Open("Bo-Market")
join("Bo") D.Pick("Bo-Market", BFF.Enchanting.Line("weapon:fiery:")) D.Pick("Bo-Market", BFF.Enchanting.Line("weapon:crusader:"))
ticket("Bo").matsGot = { [14344] = 4, [7078] = 1 }
ticket("Bo").matsLoose = { [16204] = 2 }
-- 3: only asking, the addon is not sure
db.auto = 1
whisper("can i get fiery? got the mats", "Cleo")
ticket("Cleo").lines[1].guess = true
BFF.ChatWindows.Open("Cleo-Market")
-- 4: nothing ordered
BFF.ChatWindows.Open("Dan-Market")
for _, w in ipairs(BFF.ChatWindows.Windows()) do
	if w.short == "Bo" then w.views[2].scripts.OnClick() end
end
if SIZE == "small" or SIZE == "one" or SIZE == "turn" or SIZE == "busy" then
	-- a busy evening: seven customers, three of them not in the group yet, one in another city
	for _, n in ipairs({ "Eve", "Finn" }) do trade("LF portal to SW", n) join(n) BFF.ChatWindows.Add(n .. "-Market") end
	fire("CHAT_MSG_PARTY", "ty, one sec", "Eve-Market") fire("CHAT_MSG_PARTY", "ready when you are", "Eve-Market")
	whisper("can i get crusader? im in IF", "Gwendolyn") BFF.ChatWindows.Add("Gwendolyn-Market")
	ticket("Gwendolyn").away = { place = 1455, how = "said" }
	for _ = 1, 9 do for _, w in ipairs(BFF.ChatWindows.Windows()) do if not w.small then BFF.ChatWindows.Size(w) break end end end
	if SIZE == "busy" then for _, w in ipairs(BFF.ChatWindows.Windows()) do if w.short == "Eve" then BFF.ChatWindows.Size(w) end end end
end
if BFFChat then BFFChat:ClearAllPoints() BFFChat:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 500, -20) BFF.ChatWindows.Open("Annabelle-Market") BFFChat:ClearAllPoints() BFFChat:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 500, -20) end
BFF.Signal("DESK_CHANGED")
-- the pop-up
local at = { "Zoe-Market", "not sure: can you put something fiery on my two hander? i have some of the mats and can tip well, i am standing at the bank in sw" }
local real = D.MayAct
D.MayAct = function() return false end
D.WhyNot = function() return BFF.L["Not sure which one they mean: you decide."] end
BFF.Alert({ name = at[1], short = "Zoe", key = "zoe", stage = "lead", direct = true, text = at[2], lines = { (function() local l = BFF.Enchanting.Line("weapon:fiery:") l.guess = true return l end)() } })
D.MayAct = real
BFFAlert:ClearAllPoints()
BFFAlert:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, (SIZE == "small" or SIZE == "busy" or SIZE == "one" or SIZE == "turn") and -2000 or -480)

-- ---- to a page
local function visible(f) while f and f ~= UIParent do if not f.shown then return false end f = f.parent end return true end
local roots = { [BFFAlert] = true }
if BFFChat then roots[BFFChat] = true end
for i = 1, 10 do if _G["BFFChatWin" .. i] then roots[_G["BFFChatWin" .. i]] = true end end
for _, c in ipairs(BFF.ChatWindows.Cards()) do roots[c] = true end
for _, w in ipairs(BFF.ChatWindows.Windows()) do local r = RECT(w) print("window", w.short, w.small and "small" or "large", r.l, 900 - r.t, r.r - r.l, r.t - r.b) end
for _, w in ipairs(BFF.ChatWindows.Cards()) do local r = RECT(w) print("card", w.key, r.l, 900 - r.t, r.r - r.l, r.t - r.b) end
local function rootOf(f) while f do if roots[f] then return f end f = f.parent end end
local function css(c) return c and ("rgba(%d,%d,%d,%s)"):format(c[1] * 255, c[2] * 255, c[3] * 255, tostring(c[4] or 1)) end
local function html(t)
	t = tostring(t or ""):gsub("&", "&amp;"):gsub("<", "&lt;")
	t = t:gsub("|T(.-):(%d+).-|t", function(path, size) return "<i style='display:inline-block;width:" .. size .. "px;height:" .. size .. "px;background:#4a4;border-radius:50%%;vertical-align:-2px'></i>" end)
	t = t:gsub("|T.-|t", "<i class=ic></i>")
	t = t:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x(%x%x%x%x%x%x)", "<span style='color:#%1'>"):gsub("|r", "</span>")
	return t
end
local page = { "<!doctype html><meta charset=utf-8><style>body{margin:0;background:#46604a;width:1600px;height:900px;position:relative;font-family:'Liberation Sans',Arial}div{position:absolute;box-sizing:border-box}.ic{display:inline-block;width:12px;height:12px;background:#a80;vertical-align:-1px}</style>" }
local function depth(f) local n = 0 while f.parent do n = n + 1 f = f.parent end return n end
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4 }
local list = {}
for _, f in ipairs(ALL) do if rootOf(f) and visible(f) then list[#list + 1] = f end end
local function z(f) return depth(f) * 10 + ((f.kind == "Texture" and (LAYER[f.layer] or 3)) or (f.kind == "Font" and 5) or 0) end
for _, f in ipairs(list) do f.z = z(f) end
table.sort(list, function(x, y) if x.z ~= y.z then return x.z < y.z end return x._order < y._order end)
for _, f in ipairs(list) do
	local r = RECT(f)
	local s = ("left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;opacity:%s;"):format(r.l, 900 - r.t, r.r - r.l, r.t - r.b, tostring(f.alpha or 1))
	-- clipped to the nearest clipping parent
	local c = f.parent
	while c and not c._clip do c = c.parent end
	if c then
		local R = RECT(c)
		s = s .. ("clip-path:inset(%.1fpx -2px %.1fpx -2px);"):format(math.max(0, r.t - R.t), math.max(0, R.b - r.b))
	end
	if f.kind == "Font" then
		if (f.text or "") ~= "" then
			local font = f.font or { 12, "#ffd100" }
			local col = f.color and css(f.color) or font[2]
			page[#page + 1] = ("<div style=\"%sfont-size:%dpx;line-height:%.1fpx;color:%s;text-align:%s;%s\">%s</div>"):format(s, font[1], font[1] * 1.2 + (f.spacing or 0), col,
				(f.jh or "CENTER"):lower(), f.wrap == false and "white-space:nowrap;overflow:hidden;text-overflow:ellipsis" or (f.w0 or #f.pts > 1) and "overflow:hidden" or "white-space:nowrap", html(f.text))
		end
	elseif f.kind == "Texture" then
		if f.tex then
			local t = tostring(f.tex)
			local mark = t:find("NotReady") and "✕" or t:find("Ready") and "✓" or t:find("Gossip") and "…" or ""
			page[#page + 1] = ("<div title='%s' style=\"%sbackground:%s;border:1px solid #000;color:#fff;font-size:12px;text-align:center;line-height:1.2\">%s</div>"):format(t, s,
				t:find("NotReady") and "#a22" or t:find("Ready") and "#292" or "#665a3a", mark)
		elseif f._fill then page[#page + 1] = ("<div style=\"%sbackground:%s\"></div>"):format(s, css(f._fill)) end
	else
		if f.button then
			page[#page + 1] = ("<div style=\"%sbackground:%s;border:1px solid #221;border-radius:3px;color:%s;font-size:%dpx;text-align:center;line-height:%.1fpx;white-space:nowrap;overflow:hidden\">%s</div>"):format(s,
				f._off and "#4a4040" or "#7a1710", f._off and "#888" or "#ffd100", (f.bfont or { 12 })[1], r.t - r.b - 2, html(f.text))
		elseif f.edit then page[#page + 1] = ("<div style=\"%sbackground:#000;border:1px solid #665\"></div>"):format(s)
		elseif f._back then page[#page + 1] = ("<div style=\"%sbackground:%s;border:2px solid %s\"></div>"):format(s, css(f._back), css(f._edge) or "#8a7a50")
		elseif f._glyph then page[#page + 1] = ("<div style=\"%sbackground:#7a1710;color:#ffd100;text-align:center;font-size:14px;line-height:1.2\">%s</div>"):format(s, f._glyph)
		elseif f._art then page[#page + 1] = ("<div style=\"%sbackground:#997\"></div>"):format(s)
		elseif f.template == "UIPanelCloseButton" then page[#page + 1] = ("<div style=\"left:%.1fpx;top:%.1fpx;width:24px;height:24px;background:#7a1710;color:#ffd100;text-align:center\">X</div>"):format(r.r - 28, 900 - r.t + 4) end
	end
end
local h = io.open(out, "w")
h:write(table.concat(page, "\n"))
h:close()
print("drawn: " .. #list .. " pieces")
]==]
arg = { [0] = "tests/smoke.lua", locale }
assert(loadstring(src, "@draw"))(out, SIZE)
