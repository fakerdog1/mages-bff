-- Chat line to invitation, timed for any addon loaded as the game loads it (ours, or another seller addon in the AddOns folder).
-- From the project folder:  SCEN=tests/bench/scen.lua REPS=30 lua5.1 tests/bench/run.lua <folder> <Addon[,Addon2]> <setup.lua>
--   ours:  ... run.lua . BFF,BFF_Mage,BFF_Enchanting,BFF_Professions tests/bench/bff.lua
-- Prints: ordinary chat line (us), then per scenario: us to the invite, how often invited, us for the whole handler.
-- tests/bench/table.sh <label> <folder> <Addon> <setup.lua> runs each scenario alone in a fresh game (invited at once / late / no).
-- Offline test for BFF_Professions: the matcher, then a selling session against a stand-in for the WoW API
-- (the stand-in is the one of tests/smoke.lua). Run:  lua5.1 tests/professions.lua [frFR]
-- Run:  lua5.1 tests/smoke.lua [frFR]
ERRORS = 0
local locale = arg[1] or "enUS"
local frames, timers, clock = {}, {}, 1000
local sentChat, invites, trades, removed, picked = {}, {}, {}, {}, 0
local party, tradePartner, money, targetMoney, tradeItems, bags = {}, nil, 100000, 0, {}, {}

local function widget()
	local w = { scripts = {}, events = {}, attrs = {} }
	return setmetatable(w, { __index = function(_, k)
		if k == "SetScript" then return function(self, name, fn) self.scripts[name] = fn end end
		if k == "RegisterEvent" then return function(self, e) self.events[e] = true end end
		if k == "CreateFontString" or k == "CreateTexture" then return function() return widget() end end
		if k == "IsShown" then return function(self) return self.shown end end
		if k == "SetShown" then return function(self, on) self.shown = on and true or false end end
		if k == "Show" then return function(self) self.shown = true end end
		if k == "Hide" then return function(self) self.shown = false end end
		if k == "GetID" then return function(self) return self.id end end
		if k == "SetID" then return function(self, id) self.id = id end end
		if k == "SetText" then return function(self, t) self.text = t end end
		if k == "GetText" then return function(self) return self.text or "" end end
		if k == "SetChecked" then return function(self, v) self.checked = v end end
		if k == "GetChecked" then return function(self) return self.checked end end
		if k == "SetAttribute" then return function(self, a, v) self.attrs[a] = v end end
		if k == "GetAttribute" then return function(self, a) return self.attrs[a] end end
		if k == "GetWidth" then return function() return 800 end end
		if k == "GetHeight" then return function() return 420 end end
		if k == "GetStringWidth" then return function() return 60 end end
		if k == "GetPoint" then return function() return "CENTER", nil, "CENTER", 0, 0 end end
		if k == "GetFrameLevel" then return function() return 1 end end
		if k == "HasFocus" then return function() return false end end
		if k:match("^Create") then return function() return widget() end end
		if k == "GetParent" and os.getenv("LOOSE") then return function(self) self._parent = self._parent or widget() return self._parent end end
		if k:match("^Get%a*Texture$") or k == "GetFontString" or k == "GetScrollChild" then return function(self) self["_" .. k] = self["_" .. k] or widget() return self["_" .. k] end end
		if k == "GetStringHeight" or k == "GetLineHeight" or k == "GetFontHeight" or k == "GetLeft" or k == "GetBottom" or k == "GetNumLines" then return function() return 12 end end
		if k == "GetRight" or k == "GetTop" then return function() return 100 end end
		if k == "GetScale" or k == "GetEffectiveScale" or k == "GetAlpha" then return function() return 1 end end
		if k == "GetCenter" or k == "GetSize" then return function() return 100, 100 end end
		if k == "GetFont" then return function() return "Fonts\\FRIZQT__.TTF", 12, "" end end
		if k == "GetTextColor" or k == "GetVertexColor" or k == "GetBackdropColor" then return function() return 1, 1, 1, 1 end end
		if k == "GetChildren" or k == "GetRegions" then return function() return nil end end
		if k == "IsVisible" then return function(self) return self.shown end end
		if k == "GetName" then return function() return nil end end
		if k:match("^[A-Z]") then return function() end end
		return nil
	end })
end
function CreateFrame(kind, name) local f = widget() frames[#frames + 1] = f if name then _G[name] = f end return f end
UIParent, UISpecialFrames, SlashCmdList = widget(), {}, {}
Minimap = widget()
afk = false
function UnitIsAFK() return afk end
GameTooltip, TradeFrame = widget(), widget()
TradeFrame.shown = false
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
function GetLocale() return locale end
function GetTime() return clock end
function time() return 1796600000 + clock end
function date(f) return f == "%H:%M" and "12:00" or "2026-12-07" end
function geterrorhandler() return function(e) error(e, 0) end end
C_Timer = { After = function(d, fn) timers[#timers + 1] = { at = clock + (tonumber(d) or 1), fn = fn } end, NewTicker = function() return { Cancel = function() end } end,
	NewTimer = function(d, fn) local t = { at = clock + (tonumber(d) or 1), fn = fn, Cancel = function(self) self.fn = function() end end } timers[#timers + 1] = t return t end }
local function advance(seconds)
	clock = clock + seconds
	local again = true
	while again do
		again = false
		table.sort(timers, function(a, b) return a.at < b.at end)
		if timers[1] and timers[1].at <= clock then
			local t = table.remove(timers, 1)
			pcall(t.fn)
			again = true
		end
	end
end
function UnitName(unit)
	if unit == "player" then return "Testmagus" end
	if unit == "NPC" then return tradePartner end
	local i = tonumber(unit:match("^party(%d)$"))
	return i and party[i] or nil
end
function UnitExists(unit) return UnitName(unit) ~= nil end
function UnitIsUnit(a, b) return a == b end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel(unit) return unit == "player" and 43 or 30 end
function UnitFactionGroup() return "Alliance" end
function UnitIsGroupLeader() return true end
function IsInGroup() return #party > 0 end
function IsInRaid() return false end
function GetNumGroupMembers() return #party + 1 end
function GetRealZoneText() return "Ironforge" end
function GetRealmName() return "Market" end
function Ambiguate(n) return (n:gsub("%-.*", "")) end
local KNOWN = { [10059] = true, [11416] = true, [3561] = true, [3562] = true, [5504] = true, [5505] = true, [587] = true }
local NAMES = { [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge", [5504] = "Conjure Water", [587] = "Conjure Food" }
function IsSpellKnown(id) return KNOWN[id] or false end
function IsUsableSpell() return true, false end
function GetSpellInfo(id) return NAMES[id] end
function InCombatLockdown() return false end
function IsShiftKeyDown() return false end
function PlaySound() end
function GetBindingKey() return "F5" end
function GetBindingText(k) return k end
function SendChatMessage(text, kind, _, target) sentChat[#sentChat + 1] = { text = text, kind = kind, target = target } if os.getenv("SAY") then io.stderr:write("says: ", tostring(text), "\n") end end
function InviteUnit(name) invites[#invites + 1] = name invitedAt = os.clock() end
function UninviteUnit(name) removed[#removed + 1] = name end
function InitiateTrade(unit) trades[#trades + 1] = UnitName(unit) end
function GetMoney() return money end
runes = 10
function GetItemCount(id) return id == 17032 and runes or 7 end
function GetItemIcon() return "icon" end
function GetTargetTradeMoney() return targetMoney end
function GetTradePlayerItemInfo(i) local it = tradeItems[i] if it then return "item", nil, it.count end end
function GetTradePlayerItemLink(i) local it = tradeItems[i] return it and ("|Hitem:" .. it.id .. "::|h[x]|h") or nil end
function ClickTradeButton(slot) if picked then tradeItems[slot] = picked picked = nil end end
function ClearCursor() end
function GetChannelList() return 1, "General", false, 2, "Trade - City", false end
NUM_BAG_SLOTS = 4
C_Container = {
	GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
	GetContainerItemID = function(bag, slot) return bags[slot] and bags[slot].id end,
	GetContainerItemInfo = function(bag, slot) local b = bags[slot] return b and { stackCount = b.count, isLocked = b.locked } end,
	PickupContainerItem = function(bag, slot) local b = bags[slot] b.locked = true picked = { id = b.id, count = b.count } end,
}

local function fire(event, ...)
	for _, f in ipairs(frames) do
		-- as in the game: an error in one handler stops that handler only
		if f.events[event] and f.scripts.OnEvent then
			local ok, err = pcall(f.scripts.OnEvent, f, event, ...)
			if not ok then ERRORS = (ERRORS or 0) + 1 if os.getenv("DEBUG") then io.stderr:write(event, ": ", tostring(err), "\n") end end
		end
	end
end
-- ---- one addon, loaded as the game loads it, and timed from the chat event to its call of InviteUnit
local DIR, NAME, SETUP = arg[1], arg[2], arg[3]
C_PartyInfo = nil
-- ten Runes of Portals in the first bag slot (some addons count them in the bags before they invite)
C_Container = { GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
	GetContainerItemID = function(bag, slot) return bag == 0 and slot == 1 and 17032 or nil end,
	GetContainerItemInfo = function(bag, slot) if bag == 0 and slot == 1 then return { itemID = 17032, itemName = "Rune of Portals", stackCount = 10, isLocked = false, hyperlink = "|Hitem:17032::|h[Rune of Portals]|h" } end end,
	GetContainerItemLink = function(bag, slot) return bag == 0 and slot == 1 and "|Hitem:17032::|h[Rune of Portals]|h" or nil end,
	PickupContainerItem = function() end }
function GetItemInfo(id) if id == 17032 then return "Rune of Portals" end end
Enum = Enum or setmetatable({}, { __index = function(t, k) local v = setmetatable({}, { __index = function() return 0 end }) rawset(t, k, v) return v end })
do -- the clock of the stand-in, with the real date arithmetic other addons do
	local fake = time
	time = function(t) if t then return os.time(t) end return fake() end
	date = function(f, t) return os.date(f or "%c", t or fake()) end
end
function CreateFont(name) local w = CreateFrame("Font", name) return w end
function GetBuildInfo() return "1.60.1", "71346", "Dec 1 2026", 16001 end
function UnitGUID() return "Player-1-0" end
function UnitInParty() return false end
function UnitInRaid() return false end
function GetNumSubgroupMembers() return 0 end
function IsResting() return true end
function GetZoneText() return "Ironforge" end
function GetSubZoneText() return "The Commons" end
function GetMinimapZoneText() return "The Commons" end
function PlaySoundFile() end
function hooksecurefunc() end
function GetCursorPosition() return 0, 0 end
function GetScreenWidth() return 1920 end
function GetScreenHeight() return 1080 end
function InCombatLockdown() return false end
function GetAddOnMetadata() return "1" end
function IsAddOnLoaded() return false end
function GetServerTime() return 1796600000 end
function GetNumSkillLines() return 0 end
function GetSpellCooldown() return 0, 0, 1 end
function IsPlayerSpell(id) return IsSpellKnown(id) end
function UnitRace() return "Human", "Human" end
function UnitSex() return 2 end
function GetPlayerInfoByGUID() return "Warrior", "WARRIOR", "Human", "Human", 2, "Buyer", "Market" end
function strsplit(sep, s) local out = {} for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end return unpack(out) end
strtrim = function(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end
strlower, strupper, strfind, strsub, strmatch, strlen, format, gsub, tinsert, tremove, wipe = string.lower, string.upper, string.find, string.sub, string.match, string.len, string.format, string.gsub, table.insert, table.remove, function(t) for k in pairs(t) do t[k] = nil end return t end
tContains = function(t, v) for _, x in pairs(t) do if x == v then return true end end return false end
CopyTable = function(t) local o = {} for k, v in pairs(t) do o[k] = type(v) == "table" and CopyTable(v) or v end return o end
Mixin = function(o, ...) for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do o[k] = v end end return o end
bit = bit or { band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2 end return r end }
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, colorStr = "ffffffff" } end })
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
ChatFontNormal, GameFontNormal, GameFontHighlight, GameFontNormalSmall, GameFontHighlightSmall, GameFontNormalLarge, GameFontDisable = CreateFrame("Font"), CreateFrame("Font"), CreateFrame("Font"), CreateFrame("Font"), CreateFrame("Font"), CreateFrame("Font"), CreateFrame("Font")
StaticPopupDialogs = {}
function StaticPopup_Show() end
function ChatFrame_AddMessageEventFilter() end
ERR_DECLINE_GROUP_S, ERR_ALREADY_IN_GROUP_S, ERR_BAD_PLAYER_NAME_S, ERR_INVITE_PLAYER_REFUSED_S, ERR_JOINED_GROUP_S, ERR_LEFT_GROUP_S = "%s declines your group invitation.", "%s is already in a group.", "Cannot find player '%s'.", "%s refused.", "%s joins the party.", "%s leaves the party."
-- A file of an addon, as the game reads it (a byte-order mark at the start is skipped).
local function loadLua(full)
	local fh = io.open(full, "rb")
	if not fh then return nil, "no file " .. full end
	local src = fh:read("*a")
	fh:close()
	if src:sub(1, 3) == "\239\187\191" then src = src:sub(4) end
	return loadstring(src, "@" .. full)
end
-- An .xml of the addon: the scripts it lists, and the .xml files it includes (the libraries).
local function loadXml(path, addon, ns)
	local fh = io.open(path)
	if not fh then return end
	local src = fh:read("*a")
	fh:close()
	local dir = path:match("^(.*)/[^/]*$") or "."
	src = src:gsub("<!%-%-.-%-%->", "")
	for tag, file in src:gmatch("<(%a+)%s+file%s*=%s*\"([^\"]+)\"") do
		local full = dir .. "/" .. file:gsub("\\", "/")
		if tag == "Script" then
			local chunk, err = loadLua(full)
			if not chunk then error(err) end
			chunk(addon, ns)
		elseif tag == "Include" then
			loadXml(full, addon, ns)
		end
	end
end
local function loadToc(dir, addon, ns)
	for line in io.lines(dir .. "/" .. addon .. ".toc") do
		line = line:gsub("\r", "")
		local file = line:match("^([%w_\\/%.%-]+%.lua)%s*$")
		local xml = line:match("^([%w_\\/%.%-]+%.xml)%s*$")
		if file then
			local chunk, err = loadLua(dir .. "/" .. file:gsub("\\", "/"))
			if not chunk then error(err) end
			chunk(addon, ns)
		elseif xml and xml:lower() ~= "bindings.xml" then
			loadXml(dir .. "/" .. xml:gsub("\\", "/"), addon, ns)
		end
	end
end
local ns = {}
-- tickers run, as in the game (an addon that clears old requests every few seconds must get to do it: without
-- this its list grows with every line of the run, and the run times the list, not the addon)
C_Timer.NewTicker = function(d, fn)
	local t = {}
	d = math.max(1, tonumber(d) or 1)
	local function arm()
		timers[#timers + 1] = { at = clock + d, fn = function() if not t.off then arm() fn(t) end end }
	end
	arm()
	t.Cancel = function() t.off = true end
	return t
end
if SETUP then assert(loadfile(SETUP))("before", ns) end
local first
for one in NAME:gmatch("[^,]+") do -- several addons of one project: each in its folder under DIR
	if NAME:find(",", 1, true) then loadToc(DIR .. "/" .. one, one, {}) else loadToc(DIR, one, ns) end
	first = first or one
end
fire("ADDON_LOADED", first)
fire("VARIABLES_LOADED")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
if SETUP then assert(loadfile(SETUP))("after", ns, fire, advance) end
advance(10)
local CHATTER = {
	"LFM UBRS need tank and healer then g2g", "WTS [Krol Blade] 120g obo pst", "LF2M Strat live, need 1 dps 1 heal, have key",
	"anyone know where the mage trainer is?", "<Knights of Azeroth> recruiting all classes for MC and ONY, raid times tue/thu 20:00 server, pst for info",
	"WTS Arcanite Bar x4, Large Brilliant Shard x10, cheap", "lol that guy just fell off the bridge", "WTB Black Lotus paying well",
	"selling portals to SW IF Darn 1g each whisper me", "LFG ZG any spot, 60 rogue full pre-bis", "WTS [Fiery War Axe] 30g",
	"LFW [Enchanting] 300 - crusader, +55 healing, +15 agi, your mats tips appreciated", "need 1 more for arena 2v2 pst",
	"WTS Devilsaur set, have all mats, 80g", "can someone summon me to BRM please will tip", "gz on the mount!",
	"WTS runecloth 20 stacks cheap", "LF healer scholo then we go", "any guild recruiting a 60 warrior?", "WTB Thorium bars 30 of them",
}
-- scenarios: { line, whisper, should it be invited for (by an addon that sells this) }
local SCEN = dofile(os.getenv("SCEN"))
local REPS = tonumber(os.getenv("REPS")) or 30
local n = 0
local function say(msg, direct)
	n = n + 1
	local who = "Buyer" .. string.char(97 + n % 26, 97 + math.floor(n / 26) % 26, 97 + math.floor(n / 676) % 26, 97 + math.floor(n / 17576) % 26) .. "-Market"
	if os.getenv("SAME") then who = "Samebuyer-Market" end -- SAME=1: every line from one person (a talk that goes on)
	invitedAt = nil
	local before = #invites
	local c = os.clock()
	if direct then fire("CHAT_MSG_WHISPER", msg, who, "", "", who, "", 0, 0, "", 0, n, "Player-1-" .. n)
	else fire("CHAT_MSG_CHANNEL", msg, who, "", "2. Trade - City", who, "", 2, 2, "Trade", 0, n, "Player-1-" .. n) end
	local done = os.clock()
	local now = invitedAt and (invitedAt - c) or nil
	-- an invitation that comes later, from a timer
	local late
	if not now then
		for _ = 1, 20 do advance(0.25) if #invites > before then late = true break end end
	end
	return done - c, now, late
end
for _, l in ipairs(CHATTER) do say(l, false) end
-- ONE=i: that scenario alone, once, in a fresh game: does it invite, and when
if os.getenv("ONE") then
	local s = SCEN[tonumber(os.getenv("ONE"))]
	local all, now, late = say(s[1], s[2])
	io.write(now and ("now\t%.1f"):format(now * 1e6) or late and "late" or "no", "\n")
	return
end
-- ACC=1: every scenario once in one game, a quarter of an hour apart: "i <tab> 1 or 0" (invited or not).
-- ACC=i,j,k: only those, each still in this one game (acc.sh asks again, alone, for every answer that differs from the corpus).
if os.getenv("ACC") then
	local only
	if os.getenv("ACC") ~= "1" or os.getenv("ONLY") then
		only = {}
		for i in (os.getenv("ONLY") or os.getenv("ACC")):gmatch("%d+") do only[#only + 1] = tonumber(i) end
	end
	local buf = {}
	local function one(i)
		local _, now, late = say(SCEN[i][1], SCEN[i][2])
		buf[#buf + 1] = i .. "\t" .. ((now or late) and 1 or 0)
		advance(900)
	end
	if only then for _, i in ipairs(only) do one(i) end else for i = 1, #SCEN do one(i) end end
	io.write(table.concat(buf, "\n"), "\n")
	return
end
local chat, chatN, chatInv = 0, 0, 0
local res = {}
for rep = 1, REPS do
	for _, l in ipairs(CHATTER) do local all, now, late = say(l .. " " .. rep, false) chat, chatN = chat + all, chatN + 1 if now or late then chatInv = chatInv + 1 end end
	for i, s in ipairs(SCEN) do
		local all, now, late = say(s[1], s[2])
		local r = res[i] or { t = 0, n = 0, late = 0, all = 0 }
		res[i] = r
		r.all = r.all + all
		if now then r.t, r.n = r.t + now, r.n + 1 elseif late then r.late = r.late + 1 end
	end
	advance(900)
end
local out = { ("chat\t%.1f\t%d"):format(chat / chatN * 1e6, chatInv) }
for i, s in ipairs(SCEN) do
	local r = res[i]
	out[#out + 1] = ("%d\t%s\t%s\t%.1f\t%s"):format(i, r.n > 0 and ("%.1f"):format(r.t / r.n * 1e6) or "-", r.n .. "/" .. REPS .. (r.late > 0 and (" late " .. r.late) or ""), r.all / REPS * 1e6, s[1]:sub(1, 70))
end
io.write(table.concat(out, "\n"), "\n")
