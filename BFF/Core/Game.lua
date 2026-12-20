-- The thin layer that touches the game: events, saved settings, names, chat output, slash commands.
local ADDON, ns = ...
local L = ns.L

local frame = CreateFrame("Frame")
local handlers = {}
-- ns.On("CHAT_MSG_SAY", fn): several functions may listen to one game event.
function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		frame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end
-- Some calls the game keeps for its own windows, or for a click. A refused one puts up the game's "has been blocked"
-- window, and pcall does not prevent that. So whatever was refused is written to the log by its name, and a call made
-- through ns.Ask is not tried again in this version of the game. The refusal arrives while the call is running.
local trying
local function build() return tostring(GetBuildInfo and select(2, GetBuildInfo()) or "") end
function ns.Refused(name)
	local r = ns.db and ns.db.refused
	return type(r) == "table" and r[name] == build()
end
-- true = the game took it.
function ns.Ask(name, fn, ...)
	if type(fn) ~= "function" or ns.Refused(name) then return false end
	trying = name
	local ok = pcall(fn, ...)
	trying = nil
	return ok and not ns.Refused(name)
end
local told = {}
local function refused(addon, what)
	if ns.Secret(addon) or ns.Secret(what) or type(addon) ~= "string" or not addon:find("^BFF") then return end
	what = tostring(what or "?")
	local name = trying or what:match("([%w_]+)%(") or what:match("([%w_]+)$") or what
	if ns.db and not (InCombatLockdown and InCombatLockdown()) then -- in combat more is refused than usual
		ns.db.refused = type(ns.db.refused) == "table" and ns.db.refused or {}
		ns.db.refused[name] = build()
	end
	if told[name] then return end -- it can come every second: one line each
	told[name] = true
	if ns.Log then ns.Log("error", ns.L["The game refused a call by %s: %s"]:format(addon, what)) end
end
ns.On("ADDON_ACTION_FORBIDDEN", refused)
ns.On("ADDON_ACTION_BLOCKED", refused)
-- Inside dungeons and raids this client hands chat over as "secret" values: text and names that may be shown but
-- not read, compared or cut. Nothing can be done with such a line, so it is dropped before anyone looks at it.
function ns.Secret(v)
	return issecretvalue ~= nil and issecretvalue(v) == true
end
-- Optional timing in this session only. Store numbers, never text or identities.
local probe = { enabled = false, rows = {}, pos = 0 }
ns.InviteProbe = probe
frame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if not list then return end
	-- switched off on this character: nothing is read and nothing reacts, only the start-up itself
	if ns.off and event ~= "ADDON_LOADED" and event ~= "PLAYER_LOGIN" then return end
	if event:sub(1, 9) == "CHAT_MSG_" then
		local text, sender = ...
		if ns.Secret(text) or ns.Secret(sender) then return end
	end
	-- Nested events must not inherit the public chat timer.
	local timing, previous = probe.enabled
	if timing then
		previous = probe.started
		probe.started = (event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL")
			and debugprofilestop() or nil
	end
	for i = 1, #list do
		local ok, err = pcall(list[i], ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end
	if timing then probe.started = previous end
end)

function ns.Print(msg)
	local f = DEFAULT_CHAT_FRAME or ChatFrame1
	if f then f:AddMessage("|cff3fc7ebBFF|r " .. tostring(msg)) end
end

-- The sound of a new request: one of the game's own, chosen in Settings (db.soundKit; db.sound = false is no sound).
-- { key, label, the game's name for it, its number where the game has no such name }
ns.SOUNDS = {
	{ "raid", "Raid warning", "RAID_WARNING", 8959 }, { "ready", "Ready check", "READY_CHECK", 8960 },
	{ "tell", "Whisper", "TELL_MESSAGE", 3081 }, { "ping", "Map ping", "MAP_PING", 3175 },
	{ "invite", "Group invitation", "IG_PLAYER_INVITE", 880 }, { "auction", "Auction house opens", "AUCTION_WINDOW_OPEN", 5274 },
	{ "auctionClose", "Auction house closes", "AUCTION_WINDOW_CLOSE", 5275 }, { "coin", "Coins", "LOOT_WINDOW_COIN_SOUND", 120 },
	{ "money", "Money changes hands", "MONEY_FRAME_OPEN", 891 }, { "quest", "Quest complete", "IG_QUEST_LIST_COMPLETE", 878 },
	{ "level", "Level up", "LEVEL_UP", 888 }, { "queue", "Battleground is ready", "PVP_THROUGH_QUEUE", 8459 },
	{ "alarm", "Alarm clock", "ALARM_CLOCK_WARNING_2", 12867 }, { "alarm2", "Alarm clock, longer", "ALARM_CLOCK_WARNING_3", 12889 },
	{ "toast", "Friend comes online", "UI_BNET_TOAST", 18019 }, { "role", "Role check", "LFG_ROLE_CHECK", 17317 },
	{ "reward", "Dungeon reward", "LFG_REWARDS", 17316 }, { "repair", "Repair", "ITEM_REPAIR", 7994 },
	{ "menu", "Menu opens", "IG_MAINMENU_OPEN", 850 }, { "bag", "Bag opens", "IG_BACKPACK_OPEN", 862 },
}
-- Plays it. key: that one whatever the settings say (the preview in Settings).
function ns.Chime(key)
	if not PlaySound or (not key and ns.db and ns.db.sound == false) then return end
	local want = key or (ns.db and ns.db.soundKit) or "raid"
	local s = ns.SOUNDS[1]
	for _, one in ipairs(ns.SOUNDS) do if one[1] == want then s = one end end
	local id = (type(SOUNDKIT) == "table" and SOUNDKIT[s[3]]) or s[4]
	pcall(PlaySound, id, "Master")
end

-- Saved settings. Account-wide: BFFDB (customers, ledger, options; the per-character setups are in BFFDB.chars).
ns.DEFAULTS = {
	open = true,        -- the shop: closed = the addon only shows requests, it never whispers or invites
	auto = 2,           -- 1 show me only, 2 reply and invite for me, 3 also fill trades for me
	autoKick = true,    -- served customers leave the group on the next key press after a short delay
	autoRaid = false,   -- turn the party into a raid when it is full
	autoMark = false,   -- a raid icon on the customer with the press that opens the trade (Core/Marks.lua)
	sound = true,
	listen = { trade = true, general = true, other = true, say = true, whisper = true, group = true },
	prices = {},        -- service id -> { mode = , amount = copper, first = pay before service }
	sell = {},          -- service id -> false when switched off
	rules = {},         -- queue rules: quickFirst, priorityTags, maxWait
	msg = { en = {}, fr = {} }, msgOff = {}, msgOn = {}, collectFirst = false, kickDelay = 45, noShow = 300, -- the player's own message texts
	ad = { channel = "trade" },
	ignore = {},
	customers = {},
	ledger = {},
	days = {},
	ui = {},
}
local function fill(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			fill(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
end
-- What belongs to the character, not the account: what it sells, its prices, the shop switch, the automation
-- level and the mage stock targets. BFFDB.chars["Realm-Name"] holds them; BFFDB itself answers for these keys
-- through a metatable, so `ns.db.prices[...]` and `ns.db.auto = 2` keep working everywhere, for reads and writes.
-- Customers, blocked players, the ledger and every other option stay account-wide.
local CHAR_KEYS = { sell = true, prices = true, auto = true, open = true, mage = true }
local MAX_CHARS = 40
ns.CHAR_KEYS = CHAR_KEYS
local function copy(v, depth)
	if type(v) ~= "table" then return v end
	depth = depth or 0
	local out = {}
	if depth < 6 then
		for k, x in pairs(v) do out[k] = copy(x, depth + 1) end
	end
	return out
end
ns.Copy = copy
local function now() return (time and time()) or 0 end
function ns.CharKey()
	local ok, name = pcall(UnitName, "player")
	if not ok or type(name) ~= "string" or name == "" or (UNKNOWNOBJECT and name == UNKNOWNOBJECT) then return nil end
	local realm = GetRealmName and GetRealmName()
	return (type(realm) == "string" and realm ~= "" and realm or "?") .. "-" .. name
end
local function defaults(c)
	if type(c.sell) ~= "table" then c.sell = {} end
	if type(c.prices) ~= "table" then c.prices = {} end
	if c.auto == nil then c.auto = ns.DEFAULTS.auto end
	if c.open == nil then c.open = ns.DEFAULTS.open end
end
-- Points ns.db at this character's own tables. The first time (an update from the account-wide version) today's
-- values are kept in db.shared, and every character starts from them at its first login.
function ns.UseCharacter(key)
	local db = ns.db
	key = key or ns.CharKey()
	if not db or not key then return false end
	if ns.charKey == key and ns.me and getmetatable(db) then return true end
	setmetatable(db, nil)
	if type(db.chars) ~= "table" then db.chars = {} end
	if not db.perChar then
		db.shared = {}
		for k in pairs(CHAR_KEYS) do db.shared[k] = copy(rawget(db, k)) end
		db.perChar = true
	end
	local c = db.chars[key]
	if type(c) ~= "table" then
		c = { from = "shared" }
		ns.newChar = true -- first time this character is seen
		for k in pairs(CHAR_KEYS) do c[k] = copy(db.shared and db.shared[k]) end
		db.chars[key] = c
	end
	defaults(c)
	c.seen = now()
	-- bounded: characters not seen for the longest time go first
	local list = {}
	for k, v in pairs(db.chars) do list[#list + 1] = { k = k, seen = type(v) == "table" and v.seen or 0 } end
	if #list > MAX_CHARS then
		table.sort(list, function(a, b) return a.seen < b.seen end)
		for i = 1, #list - MAX_CHARS do db.chars[list[i].k] = nil end
	end
	for k in pairs(CHAR_KEYS) do rawset(db, k, nil) end
	ns.me, ns.charKey = c, key
	setmetatable(db, {
		__index = function(_, k) if CHAR_KEYS[k] then return ns.me[k] end end,
		__newindex = function(t, k, v) if CHAR_KEYS[k] then ns.me[k] = v else rawset(t, k, v) end end,
	})
	return true
end
ns.Chars = {}
-- The other characters with a setup of their own, most recently played first.
function ns.Chars.List()
	local out = {}
	for k, v in pairs((ns.db and ns.db.chars) or {}) do
		if k ~= ns.charKey and type(v) == "table" then out[#out + 1] = k end
	end
	table.sort(out, function(a, b) return (ns.db.chars[a].seen or 0) > (ns.db.chars[b].seen or 0) end)
	return out
end
-- Takes what another character sells, its prices, stock targets and automation level. Its own tables are untouched.
function ns.Chars.CopyFrom(key)
	local src = ns.db and ns.db.chars and ns.db.chars[key]
	if type(src) ~= "table" or key == ns.charKey or not ns.me then return false end
	for k in pairs(CHAR_KEYS) do ns.me[k] = copy(src[k]) end
	defaults(ns.me)
	ns.me.from = key
	ns.Signal("MODULES_CHANGED") -- services this character has and the other did not get their default price
	ns.Signal("DESK_CHANGED")
	return true
end

-- Language of the interface: the game's, or the one chosen in Settings (db.lang = "enUS" | "frFR"). Saved settings
-- are not readable before ADDON_LOADED, so texts fetched while the files load are in the game's language; ns.Tr
-- turns such a text into the chosen language (the window does it for the tab titles).
ns.gameLocale = ns.locale
local reverse
function ns.Tr(text)
	if ns.locale == ns.gameLocale or type(text) ~= "string" then return text end
	if not reverse then
		reverse = {}
		for k, v in pairs(ns.strings[ns.gameLocale] or {}) do reverse[v] = k end
	end
	return L[reverse[text] or text]
end
function ns.ApplyLanguage()
	local want = ns.db and ns.db.lang
	ns.locale = (want == "enUS" or want == "frFR") and want or ns.gameLocale
end
-- The language customers are answered in: db.replyLang = nil (theirs: French when they write French, else
-- English), "en" or "fr" (always that one). The parser's reading is corrected here so the Desk needs no change.
if ns.Parser and ns.Parser.parse then
	local parse = ns.Parser.parse
	ns.Parser.parse = function(message, opts)
		local req = parse(message, opts)
		local forced = ns.db and ns.db.replyLang
		if req and (forced == "en" or forced == "fr") then req.lang = forced end
		return req
	end
end

ns.On("ADDON_LOADED", function(name)
	if name ~= ADDON then return end
	local db, char = _G[ns.accountKey], _G[ns.characterKey]
	if type(db) ~= "table" then db = {} end
	if type(char) ~= "table" then char = {} end
	_G[ns.accountKey], _G[ns.characterKey] = db, char
	-- 0.3.2: collecting from everyone before a shared portal is now off unless ticked (customers are scattered
	-- across the city, and waiting for all of them holds the portal up). A setup saved before that is switched once.
	if db.collectFirst ~= nil and not db.collectV2 then db.collectFirst = false end
	db.collectV2 = true
	fill(db, ns.DEFAULTS)
	ns.db, ns.char = db, char
	ns.ApplyLanguage()
	ns.UseCharacter() -- when the character's name is not known yet, PLAYER_LOGIN does it
	ns.Switch.Decide()
end)
ns.On("PLAYER_LOGIN", function()
	if not ns.UseCharacter() then ns.UseCharacter("?-?") end
	if ns.Switch.Decide() then
		ns.Signal("READY")
	elseif ns.char.on == nil then
		-- never answered for this character: asked once, a moment after the loading screen
		local function ask() if ns.Switch.Ask then ns.Switch.Ask() end end
		if C_Timer and C_Timer.After then C_Timer.After(4, ask) else ask() end
	end
end)

-- On or off for this character (BFFCharDB.on, saved per character): the addon is installed for the whole account,
-- but a seller's alts have no use for it. Off means off: READY is never signalled, so no window, button or bar is
-- made, and no game event is handled (ns.off stops them above; the modules' own event frames look at BFF.off).
-- A character that never answered is asked once at its first login and nothing runs until it says yes. The one
-- exception: a mage that was already set up before this question existed stays on without being asked.
-- Switching reloads the interface: every part of the addon starts, or stays away, the same way as at login.
ns.Switch = {}
function ns.Switch.Decide()
	local c = ns.char
	if not c then ns.off = true return false end
	if c.on == nil and ns.me and not ns.newChar and ns.db and ns.db.setupDone then
		local ok, _, class = pcall(UnitClass, "player")
		if not ns.edition and ok and class == "MAGE" then c.on = true end
	end
	ns.off = c.on ~= true
	return not ns.off
end
function ns.Switch.On() return ns.char ~= nil and ns.char.on == true end
local function reload()
	local ok = ReloadUI and pcall(ReloadUI)
	if not ok then ns.Print(L["Type /reload to finish."]) end
end
-- on = true or false. Nothing to do when it already is that way; else saved, and the interface reloads (not needed
-- when it goes from "never answered" to off: nothing had started).
function ns.Switch.Set(on)
	local c = ns.char
	if not c then return false end
	on = on and true or false
	local was = c.on
	c.on = on
	if (was == true) == on then
		ns.off = not on
		return false
	end
	reload()
	return true
end

-- Names. Chat gives "Name-Realm" (or "First Surname" on Forever). name = what we show, key = what we compare.
-- Money as shown inside the addon: numbers with the game's gold, silver and copper coin icons. (Messages sent to
-- other players stay plain text: icons cannot be sent in chat.)
local COIN = { "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
	"|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" }
function ns.Coins(copper)
	copper = math.max(0, math.floor(tonumber(copper) or 0))
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. COIN[1] end
	if s > 0 then parts[#parts + 1] = s .. COIN[2] end
	if c > 0 or #parts == 0 then parts[#parts + 1] = c .. COIN[3] end
	return table.concat(parts, " ")
end

function ns.ShortName(name)
	if ns.Secret(name) or type(name) ~= "string" or name == "" then return nil end
	if Ambiguate then
		local ok, n = pcall(Ambiguate, name, "none")
		if ok and type(n) == "string" and n ~= "" then name = n end
	end
	return name
end
-- "Anna" of "Anna-Market" or "Anna Stone": how we address someone.
function ns.FirstName(name)
	name = ns.ShortName(name) or ""
	return name:match("^[^ %-]+") or name
end
-- The fullest spelling we know of a player. Names here have two words ("Anna Stone") and some parts of the game
-- hand over the first one only: the conversations and the queue usually know the rest.
function ns.FullName(name)
	local best = ns.ShortName(name)
	if not best then return name end
	local first = (best:match("^[^ %-]+") or best):lower()
	local function try(n)
		if type(n) == "string" and #n > #best and ((n:match("^[^ %-]+") or ""):lower() == first) then best = n end
	end
	if ns.Chats then for _, n in pairs(ns.Chats.names) do try(n) end end
	if ns.queue then for _, t in ipairs(ns.queue.tickets) do try(t.name) end end
	return best
end
-- Recipes that would still give you a skill point (orange or yellow in the profession window), noted each time a
-- book is read: an order for one of them is marked "skill up" so you can take it first.
function ns.NoteDifficulty(id, info)
	if not (ns.db and id and type(info) == "table") then return end
	if type(ns.db.skillUp) ~= "table" then ns.db.skillUp = {} end
	local d = info.relativeDifficulty
	if d == nil then d = info.difficulty end
	local gives = (d == 0 or d == 1 or d == "optimal" or d == "medium") and info.learned ~= false
	ns.db.skillUp[id] = gives or nil
end
-- The mark itself: a small orange arrow pointing up, after the name of what was ordered.
ns.SKILL_UP = "|TInterface\\Buttons\\Arrow-Up-Up:14:14:0:0:16:16:0:16:0:16:255:128:64|t"
function ns.GivesSkill(id)
	return id ~= nil and type(ns.db and ns.db.skillUp) == "table" and ns.db.skillUp[id] == true
end
function ns.KeyOf(name)
	name = ns.ShortName(name)
	return name and name:lower() or nil
end
function ns.IsMe(name) return ns.IsOwnKey(ns.KeyOf(name)) end
function ns.IsOwnKey(key)
	if not key then return false end
	local ok, me = pcall(UnitName, "player")
	if not ok or type(me) ~= "string" then return false end
	me = me:lower()
	return key == me or key:sub(1, #me + 1) == me .. " " or key:sub(1, #me + 1) == me .. "-"
end

if not ns.edition then
	BINDING_HEADER_BFF = "BFF"
	_G["BINDING_NAME_CLICK BFFActionButton:LeftButton"] = L["Do the next thing (portal, conjure, trade)"]
	BINDING_NAME_BFF_TOGGLE = L["Open or close the window"]
end

-- Optional timing of public chat to the first invite call. The game APIs for
-- frame rate and network statistics are sampled only after the call succeeds.
ns.AddStrings("frFR", {
	["Timer unavailable"] = "Chronomètre indisponible",
	["Chat to invite (µs)"] = "Message à invitation (µs)",
	["FPS"] = "IPS",
	["Home (ms)"] = "Domicile (ms)",
	["World (ms)"] = "Monde (ms)",
	["%s  median %.1f  p%d %.1f"] = "%s  médiane %.1f  p%d %.1f",
	["%s [start|stop|reset]   %s   n=%d"] = "%s [start|stop|reset]   %s   n=%d",
	["timing on"] = "chronométrage actif",
	["timing off"] = "chronométrage inactif",
})
function probe.record(us)
	probe.pos = probe.pos % 512 + 1
	local row = probe.rows[probe.pos] or {}
	probe.rows[probe.pos] = row
	row.us, row.fps, row.home, row.world = us, nil, nil, nil
	if GetFramerate then
		local fps = GetFramerate()
		if not ns.Secret(fps) and type(fps) == "number" then row.fps = fps end
	end
	if GetNetStats then
		local _, _, home, world = GetNetStats()
		if not ns.Secret(home) and type(home) == "number" then row.home = home end
		if not ns.Secret(world) and type(world) == "number" then row.world = world end
	end
end

local function reportTiming(key, label, percentile)
	local values = {}
	for _, row in ipairs(probe.rows) do
		if row[key] then values[#values + 1] = row[key] end
	end
	local n = #values
	if n == 0 then return end
	table.sort(values)
	local mid = (n + 1) / 2
	local median = (values[math.floor(mid)] + values[math.ceil(mid)]) / 2
	ns.Print(L["%s  median %.1f  p%d %.1f"]:format(label, median, percentile, values[math.ceil(n * percentile / 100)]))
end

local timeCommand = ns.enchantOnly and "BFFENCHTIME" or "BFFTIME"
local timeSlash = ns.enchantOnly and "/bffenchtime" or "/bfftime"
_G["SLASH_" .. timeCommand .. "1"] = timeSlash
SlashCmdList[timeCommand] = function(input)
	local action = (input or ""):lower():match("^%s*(%S*)")
	if action == "start" then
		if not debugprofilestop then ns.Print(L["Timer unavailable"]) return end
		probe.enabled = true
	elseif action == "stop" then probe.enabled = false end
	if action == "start" or action == "reset" then probe.rows, probe.pos = {}, 0 end
	ns.Print(L["%s [start|stop|reset]   %s   n=%d"]:format(timeSlash, probe.enabled and L["timing on"] or L["timing off"], #probe.rows))
	if #probe.rows == 0 then return end
	reportTiming("us", L["Chat to invite (µs)"], 95)
	reportTiming("fps", L["FPS"], 5)
	reportTiming("home", L["Home (ms)"], 95)
	reportTiming("world", L["World (ms)"], 95)
end

-- Slash commands.
SLASH_BFF1 = "/bff"
-- /bff nettest: can copies of the addon talk to each other on this client? Sends one hidden addon message on
-- every route the game has and reports, three seconds later, which ones came back. A diagnostic: plain English,
-- nothing is saved, nothing is shown to other players (the channel test joins and leaves a channel "BFFnettest").
local netTestState = {}
local function netTest()
	local out = {}
	local function say(line) out[#out + 1] = line end
	local reg = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
	if not reg or not send then
		ns.Print("net test: this client has no addon messages at all (no SendAddonMessage).")
		return
	end
	local PREFIX = "BFFnt"
	local okReg, regResult = pcall(reg, PREFIX)
	say("prefix registered: " .. tostring(okReg) .. " (" .. tostring(regResult) .. ")")
	local stamp = tostring(math.random(100000, 999999))
	local got, secret = {}, {}
	local f = netTestState.frame or CreateFrame("Frame")
	netTestState.frame = f
	f:RegisterEvent("CHAT_MSG_ADDON")
	f:SetScript("OnEvent", function(_, _, prefix, text, channel, sender)
		if ns.Secret(prefix) or ns.Secret(text) then secret.any = true return end
		if prefix ~= PREFIX or type(text) ~= "string" then return end
		local route, id = text:match("^(%u+):(%d+)$")
		if id == stamp then
			got[route] = true
			if ns.Secret(sender) or ns.Secret(channel) then secret[route] = true end
		end
	end)
	local me = UnitName("player")
	local tried = {}
	local function try(route, kind, target)
		local ok, result = pcall(send, PREFIX, route .. ":" .. stamp, kind, target)
		tried[#tried + 1] = { route = route, ok = ok, result = result }
	end
	try("WHISPER", "WHISPER", me)
	if IsInRaid and IsInRaid() then try("RAID", "RAID") elseif IsInGroup and IsInGroup() then try("PARTY", "PARTY") end
	if IsInGuild and IsInGuild() then try("GUILD", "GUILD") end
	try("SAY", "SAY")
	try("YELL", "YELL")
	-- a channel of our own: the only route that reaches every seller on the realm
	local join = JoinTemporaryChannel or JoinChannelByName
	local okJoin, joinResult = pcall(function() return join and join("BFFnettest") end)
	local function channelId()
		local id = GetChannelName and GetChannelName("BFFnettest")
		return type(id) == "number" and id > 0 and id or nil
	end
	say("join a channel from the addon: " .. (okJoin and "no error" or ("ERROR " .. tostring(joinResult))))
	ns.Print("net test running, three seconds...")
	local function finish()
		for _, t in ipairs(tried) do
			say(("%-8s sent: %s%s   came back: %s%s"):format(t.route, t.ok and "yes" or "ERROR", (t.result ~= nil and t.result ~= true) and (" (" .. tostring(t.result) .. ")") or "",
				got[t.route] and "YES" or "no", secret[t.route] and " (sender unreadable)" or ""))
		end
		if secret.any then say("some addon messages arrived unreadable (secret)") end
		local id = channelId()
		if id and LeaveChannelByName then pcall(LeaveChannelByName, "BFFnettest") end
		f:UnregisterEvent("CHAT_MSG_ADDON")
		ns.Print("net test result (please copy these lines):")
		for _, line in ipairs(out) do ns.Print("  " .. line) end
	end
	local function channelStep()
		local id = channelId()
		say("channel joined: " .. (id and ("yes, number " .. id) or "NO"))
		if id then try("CHANNEL", "CHANNEL", id) end
		if C_Timer and C_Timer.After then C_Timer.After(2, finish) else finish() end
	end
	if C_Timer and C_Timer.After then C_Timer.After(1, channelStep) else channelStep() end
end

SlashCmdList["BFF"] = function(input)
	input = tostring(input or "")
	local cmd, rest = input:match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if ns.off then
		-- switched off on this character: every /bff command only offers to switch it on
		if ns.Switch.Ask then ns.Switch.Ask() end
		return
	end
	local preview = ns.Enchanting and ns.Enchanting.PreviewBrowse
	if cmd == "enchtest" then
		if not preview then ns.Print(L["Enable BFF: Enchanting to preview enchant replies."])
		elseif not preview(rest) then ns.Print(L["Use /bff enchtest for six replies, /bff enchtest all for every slot or /bff test !chest for one."]) end
	elseif cmd == "test" and rest ~= "" then
		if preview and rest:sub(1, 1) == "!" and preview(rest) then return end
		ns.Print(ns.Radar.Explain(rest, false))
		ns.Print(L["Whisper"] .. ": " .. ns.Radar.Explain(rest, true))
	elseif cmd == "mats" then
		ns.SourcingPanel.Toggle()
	elseif cmd == "audit" then
		ns.Radar.Audit(rest:lower())
	elseif cmd == "nettest" then
		netTest()
	elseif cmd == "open" or cmd == "on" then
		ns.Desk.SetOpen(true)
	elseif cmd == "close" or cmd == "off" then
		ns.Desk.SetOpen(false)
	elseif cmd == "ad" then
		ns.Advert.Send()
	elseif cmd == "texts" or cmd == "messages" then
		if ns.Texts then ns.Texts.Open() end
	elseif cmd == "shop" then
		if ns.ShopButton then ns.ShopButton.Toggle() end
	elseif cmd == "bar" then
		ns.Bar.Toggle()
	elseif cmd == "reset" then
		ns.UI.ResetPlace()
		ns.Print(L["Window back to its default size and place."])
	elseif cmd == "log" and ns.LogWindow then
		ns.LogWindow.Toggle()
	elseif cmd == "setup" and ns.Setup then
		ns.Setup.Open()
	elseif cmd == "news" and ns.News then
		ns.News.Open()
	elseif cmd == "settings" or cmd == "options" then
		ns.UI.ShowPage("settings")
		if rest ~= "" and ns.UI.SettingsSection then ns.UI.SettingsSection(rest:lower()) end
	elseif cmd == "help" then
		ns.Print(L["Type /bff to open the window, /bff test <message> to see how a chat line is read."])
		if preview then ns.Print(L["Use /bff enchtest for six replies, /bff enchtest all for every slot or /bff test !chest for one."]) end
		ns.Print(L["Also: /bff log (what the addon did), /bff setup (the first questions again), /bff settings."])
	else
		ns.ToggleWindow()
	end
end
function BFF_OnAddonCompartmentClick()
	if ns.off then
		if ns.Switch.Ask then ns.Switch.Ask() end
		return
	end
	ns.ToggleWindow()
end

ns.AddStrings("frFR", {
	["Enable BFF: Enchanting to preview enchant replies."] = "Activez BFF: Enchanting pour tester les réponses d'enchantement.",
	["Use /bff enchtest for six replies, /bff enchtest all for every slot or /bff test !chest for one."] =
		"Essayez /bff enchtest pour six réponses, /bff enchtest tout pour toutes les pièces ou /bff test !plastron pour une seule.",
	["Type /reload to finish."] = "Tapez /reload pour terminer.",
	["Also: /bff log (what the addon did), /bff setup (the first questions again), /bff settings."] = "Aussi : /bff log (ce que l'addon a fait), /bff setup (les premières questions à nouveau), /bff settings.",
})
