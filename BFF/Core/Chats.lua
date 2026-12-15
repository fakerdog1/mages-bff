-- Conversations: what each player whispered to you and what you (or the addon) whispered back, plus what they said
-- in your group. Kept for the session, 60 lines a player. The chat windows read from here.
local ADDON, ns = ...
local Ch = {}
ns.Chats = Ch

local MAX = 60
Ch.log, Ch.unread, Ch.names = {}, {}, {}

-- Forever names have two words ("Anna Stone"), and the game does not always write them the same way: a whisper
-- may come from "Anna Stone", the group may know "Anna", a reply may go to "Anna-Market". One player must still be
-- one conversation, so a name is matched in full first and then by its first word.
local function firstWord(key) return key:match("^[^ %-]+") or key end
function Ch.Key(name)
	local key = ns.KeyOf(name)
	if not key then return nil end
	if Ch.log[key] then return key end
	local first = firstWord(key)
	for known in pairs(Ch.log) do
		if firstWord(known) == first then return known end
	end
	return key
end

local function add(name, text, mine, where)
	local key = Ch.Key(name)
	if not key or type(text) ~= "string" then return end
	local list = Ch.log[key]
	if not list then list = {} Ch.log[key] = list end
	local fresh = #list == 0
	list[#list + 1] = { text = text, mine = mine, where = where, at = date and date("%H:%M") or "", day = date and date("%d/%m") or nil,
		stamp = (time and time()) or (GetTime and GetTime()) or 0 }
	while #list > MAX do table.remove(list, 1) end
	-- remember the longest spelling we have seen: that is the one a whisper needs
	local short = ns.ShortName(name) or name
	if not Ch.names[key] or #short > #Ch.names[key] then Ch.names[key] = short end
	if not mine then Ch.unread[key] = (Ch.unread[key] or 0) + 1 end
	if fresh then Ch.Trim() end
	ns.Signal("CHAT_LINE", key)
end

-- What they asked for in a channel, in /say or in /yell: the message the addon took their request from. It is not a
-- whisper, so the game events below never bring it; the Desk hands it over once the customer is ours (Ch.Asked), and
-- it is filed at the moment it was said. It never counts as unread, and the same words are filed once.
function Ch.Heard(name, text, source, stamp)
	local key = Ch.Key(name)
	if not key or type(text) ~= "string" or text == "" then return false end
	local list = Ch.log[key]
	if not list then list = {} Ch.log[key] = list end
	for _, l in ipairs(list) do
		if l.where == "c" and l.text == text then return false end
	end
	local fresh = #list == 0
	stamp = stamp or (time and time()) or 0
	local at = #list + 1
	while at > 1 and (list[at - 1].stamp or 0) > stamp do at = at - 1 end
	table.insert(list, at, { text = text, where = "c", src = source and tostring(source) or nil,
		at = date and date("%H:%M", stamp) or "", day = date and date("%d/%m", stamp) or nil, stamp = stamp })
	while #list > MAX do table.remove(list, 1) end
	local short = ns.ShortName(name) or name
	if not Ch.names[key] or #short > #Ch.names[key] then Ch.names[key] = short end
	if fresh then Ch.Trim() end
	ns.Signal("CHAT_LINE", key)
	return true
end
-- A ticket whose last request was heard in public (t.heard: where), once it is more than a lead.
function Ch.Asked(t)
	if type(t) ~= "table" or not t.heard or not t.text or t.stage == "lead" then return end
	Ch.Heard(t.name or t.key, t.text, t.heard, t.heardAt)
end
ns.Listen("CUSTOMER_ACCEPTED", function(t)
	if type(t) == "table" and t.heard and t.text then Ch.Heard(t.name or t.key, t.text, t.heard, t.heardAt) end
end)

-- Only the 40 most recent conversations are kept.
local function trim()
	local n = 0
	for _ in pairs(Ch.log) do n = n + 1 end
	while n > 40 do
		local oldestKey, oldest
		for key, list in pairs(Ch.log) do
			local at = list[#list] and list[#list].stamp or 0
			if not oldest or at < oldest then oldestKey, oldest = key, at end
		end
		if not oldestKey then break end
		Ch.log[oldestKey], Ch.unread[oldestKey], Ch.names[oldestKey] = nil, nil, nil
		n = n - 1
	end
end
Ch.Trim = trim
function Ch.Forget(key)
	if key then
		key = Ch.Key(key) or key
		Ch.log[key], Ch.unread[key], Ch.names[key], Ch.via[key] = nil, nil, nil, nil
	else
		Ch.log, Ch.unread, Ch.names = {}, {}, {}
		if ns.db and ns.db.chatLog then ns.db.chatLog = { log = Ch.log, names = Ch.names } end
	end
	ns.Signal("CHAT_LINE", key or "")
end
-- Conversations are kept between sessions (the saved file holds the same 40 conversations of 60 lines at most),
-- unless that is switched off in Settings > Data. Deleting data there deletes them too.
function Ch.Keep(on)
	local db = ns.db
	if on == nil then on = db.keepChats ~= false else db.keepChats = on end
	if on then
		if type(db.chatLog) ~= "table" or type(db.chatLog.log) ~= "table" then db.chatLog = { log = {}, names = {} } end
		if type(db.chatLog.names) ~= "table" then db.chatLog.names = {} end
		-- what was said this session before the switch is kept too
		for k, v in pairs(Ch.log) do if Ch.log ~= db.chatLog.log and not db.chatLog.log[k] then db.chatLog.log[k] = v end end
		for k, v in pairs(Ch.names) do if Ch.names ~= db.chatLog.names and not db.chatLog.names[k] then db.chatLog.names[k] = v end end
		Ch.log, Ch.names = db.chatLog.log, db.chatLog.names
		trim()
	else
		local log, names = {}, {}
		for k, v in pairs(Ch.log) do log[k] = v end
		for k, v in pairs(Ch.names) do names[k] = v end
		Ch.log, Ch.names, db.chatLog = log, names, nil
	end
end
ns.Listen("READY", function() Ch.Keep() end)
function Ch.Count()
	local n = 0
	for _ in pairs(Ch.log) do n = n + 1 end
	return n
end
function Ch.Lines(key) return Ch.log[Ch.Key(key) or key] or {} end
function Ch.Unread(key) return Ch.unread[Ch.Key(key) or key] or 0 end
function Ch.Read(key)
	key = Ch.Key(key) or key
	if Ch.unread[key] then
		Ch.unread[key] = nil
		ns.Signal("DESK_CHANGED")
	end
end
-- Sends a whisper you typed yourself. It is logged when the game confirms it.
-- Short lines you type to customers yourself are counted (per language, 40 at most), so the Texts window can offer
-- the ones you keep typing as quick replies.
function Ch.Typed(text, lang)
	local db = ns.db
	text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if not db or #text < 2 or #text > 40 or text:find("|", 1, true) then return end
	lang = lang == "fr" and "fr" or "en"
	if type(db.typed) ~= "table" then db.typed = {} end
	local list = db.typed[lang] or {}
	db.typed[lang] = list
	local key = text:lower()
	list[key] = { n = (list[key] and list[key].n or 0) + 1, text = text, at = time and time() or 0 }
	local count, oldestKey, oldest = 0, nil, nil
	for k, v in pairs(list) do
		count = count + 1
		if not oldest or v.at < oldest then oldestKey, oldest = k, v.at end
	end
	if count > 40 and oldestKey then list[oldestKey] = nil end
end
-- Up to `max` lines typed three times or more that are not quick replies yet, most used first.
function Ch.Suggestions(lang, max)
	lang = lang == "fr" and "fr" or "en"
	local have, out = {}, {}
	for _, q in ipairs(ns.Quick(lang)) do have[q:lower()] = true end
	for k, v in pairs(ns.db and type(ns.db.typed) == "table" and ns.db.typed[lang] or {}) do
		if v.n >= 3 and not have[k] then out[#out + 1] = v end
	end
	table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.text < b.text end)
	while #out > (max or 3) do table.remove(out) end
	return out
end
function Ch.Send(name, text)
	if type(text) ~= "string" or text:gsub("%s", "") == "" then return end
	if not SendChatMessage then return end
	local t = ns.Desk and ns.Desk.FindByUnitName and ns.Desk.FindByUnitName(name)
	Ch.Typed(text, (t and t.lang) or ns.Lang())
	-- 255 letters can be more than 255 bytes: cut between words, never inside a character or a link
	for _, piece in ipairs(ns.Text.split(text, 255)) do pcall(SendChatMessage, piece, "WHISPER", nil, name) end
end
-- Whisper or party chat, chosen per conversation (the small list before the typing line): "p" = party chat as long as
-- they are in your group, "w" = always whispered. Not chosen: db.ui.chatVia, which is party chat unless it says "w".
Ch.via = {}
function Ch.SetRoute(name, via)
	local key = Ch.Key(name)
	if key then Ch.via[key] = via end
end
-- Where a line for them goes right now.
function Ch.Route(name)
	local key = Ch.Key(name)
	local via = key and Ch.via[key] or ns.db.ui.chatVia
	if via == "w" then return "w" end
	return key and ns.Group and (ns.Group.UnitFor(ns.KeyOf(name)) or ns.Group.UnitFor(key)) and "p" or "w"
end
-- What you typed in their conversation.
function Ch.Say(name, text)
	if type(text) ~= "string" or text:gsub("%s", "") == "" then return end
	if Ch.Route(name) ~= "p" then return Ch.Send(name, text) end
	local t = ns.Desk and ns.Desk.FindByUnitName and ns.Desk.FindByUnitName(name)
	Ch.Typed(text, (t and t.lang) or ns.Lang())
	ns.GroupSay(text, name)
end
-- A quick reply, or a link: the same way.
function Ch.Quick(name, text)
	if type(text) ~= "string" or text == "" then return end
	if Ch.Route(name) == "p" then ns.GroupSay(text, name) else Ch.Send(name, text) end
end

-- ---------------------------------------------------------------------------------------------
-- Whisper tab cleanup (opt-in, db.tabs = { on = false, minutes = 5 }). While the shop is open, the game's own
-- temporary whisper tabs that have been quiet for N minutes are closed. Never in combat, never a tab with unread
-- messages (its tab is flashing), never the one you are typing in.
-- UNVERIFIED in the Forever client: the modern client marks these frames with .isTemporary, .chatType = "WHISPER"
-- and .chatTarget, lists them in CHAT_FRAMES, flags unread ones with <frame>Tab.alerting, and closes them with
-- FCF_Close(frame). Every one of these is checked before use; without them nothing is closed.
Ch.tabSeen = {} -- frame name -> when we first saw it or last heard its player
function Ch.TabSettings()
	local db = ns.db
	if type(db.tabs) ~= "table" then db.tabs = { on = false, minutes = 5 } end
	local m = tonumber(db.tabs.minutes) or 5
	db.tabs.minutes = math.max(1, math.min(60, math.floor(m)))
	return db.tabs
end
local function lastHeard(target)
	local key = target and Ch.Key(target)
	local list = key and Ch.log[key]
	return list and list[#list] and list[#list].stamp or nil
end
-- The temporary whisper frames that may be closed at time `now`.
function Ch.QuietTabs(now, minutes)
	local out, alive = {}, {}
	if type(CHAT_FRAMES) ~= "table" then return out end
	for _, frameName in ipairs(CHAT_FRAMES) do
		local f = _G[frameName]
		if type(f) == "table" and rawget(f, "isTemporary") and rawget(f, "chatType") == "WHISPER" then
			alive[frameName] = true
			local seen = Ch.tabSeen[frameName] or now
			local heard = lastHeard(rawget(f, "chatTarget"))
			if heard and heard > seen then seen = heard end
			Ch.tabSeen[frameName] = seen
			local tab = _G[frameName .. "Tab"]
			local unread = type(tab) == "table" and rawget(tab, "alerting") and true or false
			local box = rawget(f, "editBox")
			local typing = false
			if type(box) == "table" and box.HasFocus then
				local ok, has = pcall(box.HasFocus, box)
				typing = ok and has and true or false
			end
			if not unread and not typing and now - seen >= minutes * 60 then out[#out + 1] = f end
		end
	end
	for frameName in pairs(Ch.tabSeen) do
		if not alive[frameName] then Ch.tabSeen[frameName] = nil end
	end
	return out
end
function Ch.CleanTabs()
	if not (ns.db and ns.db.open) then return 0 end
	local s = Ch.TabSettings()
	if not s.on or type(FCF_Close) ~= "function" then return 0 end
	if InCombatLockdown and InCombatLockdown() then return 0 end
	local n = 0
	for _, f in ipairs(Ch.QuietTabs(GetTime(), s.minutes)) do
		if pcall(FCF_Close, f) then n = n + 1 end
	end
	return n
end

-- ---------------------------------------------------------------------------------------------
-- Your own lines in group chat are said to everyone; whose conversation shows them:
--   a line the addon said for one customer (a thank you, the price, a quick reply from their window): theirs;
--   a line the addon said to the whole group (the portal is open): everyone's, as said to the group;
--   a line you typed with one person in the group: theirs;
--   a line you typed that names someone in the group ("ty Anna", "anna trade me"): theirs;
--   else, when only one of them spoke to you in the last minute: theirs (your answer to them; a wrong guess
--   now and then is better than a conversation with their half only);
--   else: everyone's, as said to the group ("g": drawn apart from lines meant for them).
-- Never someone who is not in the group.
local expected = {} -- lines the addon is about to say in group chat: { text = , about = name or "*", at = }
local function clock() return (time and time()) or (GetTime and GetTime()) or 0 end
function Ch.Expect(text, about)
	if type(text) ~= "string" or text == "" or about == nil then return end
	local now = clock()
	for i = #expected, 1, -1 do
		if now - expected[i].at > 60 then table.remove(expected, i) end
	end
	expected[#expected + 1] = { text = text, about = about, at = now }
end
local function claim(text)
	local now = clock()
	for i, e in ipairs(expected) do
		if e.text == text and now - e.at <= 60 then
			table.remove(expected, i)
			return e.about
		end
	end
	return nil
end
-- Who is in the group with us: { { key = , name = } }, ourselves left out.
local function members()
	local out = {}
	for _, unit in ipairs(ns.Group and ns.Group.Units() or {}) do
		local ok, name, realm = pcall(UnitName, unit)
		if ok and type(name) == "string" and name ~= "" and not ns.Secret(name) and name ~= UNKNOWNOBJECT then
			if type(realm) == "string" and realm ~= "" and not ns.Secret(realm) then name = name .. "-" .. realm end
			local key = Ch.Key(name)
			if key and not ns.IsMe(name) then out[#out + 1] = { key = key, name = name } end
		end
	end
	return out
end
-- The words of a line, links and colours left out, in lower case.
local function wordsOf(text)
	local plain = text:gsub("|H.-|h.-|h", " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c[^|]*", ""):gsub("|r", "")
	local out = {}
	for w in plain:lower():gmatch("[^%s%p]+") do out[#out + 1] = w end
	return out
end
-- Does the line name this player? Any word of their name ("Mara Stone": mara, stone), or its start ("vic" is
-- too short; "vicu" will do).
local function names(words, key)
	for part in key:gmatch("[^ %-]+") do
		if #part >= 3 then
			for _, w in ipairs(words) do
				if w == part or (#w >= 4 and part:sub(1, #w) == w) then return true end
			end
		end
	end
	return false
end
local function spokeLately(key, seconds)
	local list = Ch.log[key]
	local now = clock()
	for i = #(list or {}), 1, -1 do
		local l = list[i]
		if now - (l.stamp or 0) > seconds then return false end
		if not l.mine and l.where ~= "c" then return true end -- a line in Trade is not said to the group
	end
	return false
end
-- Where one of your group lines goes: { { name = , where = "p" (for them) | "g" (said to the group) } }.
function Ch.RouteMine(text)
	local all = members()
	if #all == 0 then return {} end
	local about = claim(text)
	if about == "*" then
		local out = {}
		for _, m in ipairs(all) do out[#out + 1] = { name = m.name, where = "g" } end
		return out
	elseif about then
		local key = Ch.Key(about)
		for _, m in ipairs(all) do
			if m.key == key or firstWord(m.key) == firstWord(key or "") then return { { name = m.name, where = "p" } } end
		end
		-- they left the group in the meantime: the line is read like one you typed
	end
	if #all == 1 then return { { name = all[1].name, where = "p" } } end -- one person with us: it is for them
	local words, named, recent = wordsOf(text), {}, {}
	for _, m in ipairs(all) do
		if names(words, m.key) then named[#named + 1] = { name = m.name, where = "p" } end
		if spokeLately(m.key, 60) then recent[#recent + 1] = m end
	end
	if #named > 0 then return named end
	if #recent == 1 then return { { name = recent[1].name, where = "p" } } end
	local out = {}
	for _, m in ipairs(all) do out[#out + 1] = { name = m.name, where = "g" } end
	return out
end

ns.Listen("READY", function()
	Ch.TabSettings()
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(30, function() pcall(Ch.CleanTabs) end) end
	ns.On("CHAT_MSG_WHISPER", function(text, sender) add(sender, text, false, "w") end)
	ns.On("CHAT_MSG_WHISPER_INFORM", function(text, target) add(target, text, true, "w") end)
	-- Group chat. Their lines go to their own conversation. Yours go only to people in the group at that moment
	-- (Ch.RouteMine says to whom).
	local function group(text, sender)
		if not ns.IsMe(sender) then add(sender, text, false, "p") return end
		for _, r in ipairs(Ch.RouteMine(text)) do add(r.name, text, true, r.where) end
	end
	ns.On("CHAT_MSG_PARTY", group)
	ns.On("CHAT_MSG_PARTY_LEADER", group)
	ns.On("CHAT_MSG_RAID", group)
	ns.On("CHAT_MSG_RAID_LEADER", group)
end)
