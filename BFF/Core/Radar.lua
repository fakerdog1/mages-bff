-- Chat radar: listens to chat, asks the parser what a line wants, asks the modules whether we can do it, and
-- hands every request to the desk.
local ADDON, ns = ...
local L = ns.L
ns.AddStrings("frFR", {
	["no longer needs it"] = "n'en a plus besoin",
	["asks what you sell"] = "demande ce que vous vendez",
	["asks where you are"] = "demande où vous êtes",
	["Recording %s. /reload to stop and save."] = "Enregistrement de %s. /reload pour arrêter et enregistrer.",
	["Audit on. Enable public channels in Settings > Listening to start recording."] = "Journal activé. Activez les canaux publics dans Réglages > Écoute pour commencer l'enregistrement.",
	["LookingForGroup and other public channels"] = "RechercheDeGroupe et autres canaux publics",
	["LookingForGroup"] = "RechercheDeGroupe",
	["Public chat audit off. /reload to save."] = "Journal public désactivé. /reload pour enregistrer.",
	["Public chat audit cleared. /reload to save."] = "Journal public effacé. /reload pour enregistrer.",
	["Audit complete (%d/%d). /reload to save."] = "Journal complet (%d/%d). /reload pour enregistrer.",
	["Public chat audit %s (%d/%d). /bff audit on, off, clear"] = "Journal public %s (%d/%d). /bff audit on, off, clear",
	["Stream heard %d public messages this session. Check the collector for saved counts."] = "Flux : %d messages publics entendus pendant cette session. Consultez le collecteur pour le nombre enregistré.",
	["WoW chat logging is on, including private chat. The local collector must run separately. /bff audit off to stop."] = "WoW enregistre aussi les conversations privées. Lancez le collecteur local séparément. /bff audit off pour arrêter.",
	["WoW chat logging was already on. Use /chatlog to stop it."] = "Le journal de WoW était déjà actif. Tapez /chatlog pour l'arrêter.",
	["WoW chat logging is off."] = "Le journal de WoW est désactivé.",
	["Could not verify WoW chat logging. Check /chatlog."] = "Impossible de vérifier le journal de WoW. Vérifiez /chatlog.",
	["(not sure)"] = "(pas sûr)",
})
local R = {}
ns.Radar = R


-- Can I do it? One wording and colour per state, shared by every module.
local STATE = {
	ready = { "Yes", 0.25, 0.9, 0.35 },
	reagent = { "No reagent", 1, 0.6, 0.1 },
	materials = { "Need materials", 1, 0.6, 0.1 },
	trainable = { "Visit your trainer", 1, 0.82, 0 },
	level = { "At level %d", 1, 0.3, 0.3 },
	faction = { "Other faction", 0.6, 0.6, 0.6 },
	impossible = { "Nobody can", 0.6, 0.6, 0.6 },
	unknown = { "?", 0.6, 0.6, 0.6 },
}
-- The text of a state and its colour (r, g, b).
function R.StateText(state, unlock)
	local s = STATE[state] or STATE.unknown
	local text = L[s[1]]
	if state == "level" then text = text:format(tonumber(unlock) or 0) end
	return text, s[2], s[3], s[4]
end
-- The short form for the desk: "Lv 50", "trainer", "no reagent". Nothing for "ready".
local SHORT = { reagent = "no reagent", materials = "no mats", trainable = "trainer", level = "Lv %d", faction = "other faction",
	impossible = "nobody can", unknown = "?" }
function R.StateShort(state, unlock)
	local s = SHORT[state]
	if not s then return nil end
	s = L[s]
	if state == "level" then s = s:format(tonumber(unlock) or 0) end
	return s
end
function R.StateColor(state)
	local s = STATE[state] or STATE.unknown
	return s[2], s[3], s[4]
end
function R.StateColored(state, unlock)
	local text, r, g, b = R.StateText(state, unlock)
	return ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, text)
end

-- What the modules want the parser to know (the city we stand in, what we can open, ...).
local function parseOpts(direct, known, hasLead, t, mods)
	local opts = { direct = direct, known = known, hasLead = hasLead }
	for _, m in ipairs(mods or ns.ActiveModules()) do
		if m.parseOpts then
			local ok, extra = pcall(m.parseOpts, t) -- t: the order they have with us
			if ok and type(extra) == "table" then
				for k, v in pairs(extra) do opts[k] = v end
			end
		end
	end
	return opts
end

-- Parses a line and judges every request line. Lines of modules this character cannot use are dropped.
-- hasLead: the sender has a request with us that we have not taken yet (only then can "nvm" cancel it).
function R.Read(text, direct, known, hasLead, t)
	local mods = ns.ActiveModules() -- asked once per line
	local req = ns.Parser.parse(text, parseOpts(direct, known, hasLead, t, mods))
	if not req then return nil end
	if req.cancel then return req end
	-- Usually a single request and only a few active modules. Keep the
	-- accepted lines in order in the parser's own array.
	local kept = 0
	R.unsold = nil
	for _, line in ipairs(req.lines) do
		local m
		for i = #mods, 1, -1 do
			if mods[i].id == line.module then m = mods[i] break end
		end
		-- a service you switched off: not listed, but still counted for the Market panel (hear, below)
		if m and not ns.Desk.Sells(line.service) then
			R.unsold = R.unsold or {}
			R.unsold[#R.unsold + 1] = line
		elseif m then
			if m.verdict then
				local ok, state, unlock = pcall(m.verdict, line)
				line.state, line.unlock = ok and state or "unknown", ok and unlock or nil
			end
			kept = kept + 1
			req.lines[kept] = line
		end
	end
	for i = #req.lines, kept + 1, -1 do req.lines[i] = nil end
	if kept == 0 then
		req.confidence = nil
		if req.question == "can" then req.question = nil end
		if not (direct and (req.invite or req.priceQuestion or req.thanks or req.question)) then return nil end
	end
	return req
end

-- "a portal to Stormwind + water x2" and "Yes · At level 50" for a request.
function R.Summary(req)
	local wants, can = {}, {}
	for _, line in ipairs(req.lines) do
		local m = ns.modules[line.module]
		wants[#wants + 1] = (m and m.describe and m.describe(line, ns.Lang())) or line.service
		can[#can + 1] = R.StateColored(line.state, line.unlock)
	end
	if #wants == 0 then
		if req.cancel then wants[1] = L["no longer needs it"]
		elseif req.question == "sell" then wants[1] = L["asks what you sell"]
		elseif req.question == "where" then wants[1] = L["asks where you are"]
		elseif req.priceQuestion then wants[1] = L["asks the price"]
		elseif req.invite then wants[1] = L["asks for an invite"]
		elseif req.thanks then wants[1] = L["says thanks"] end
	end
	return table.concat(wants, " + "), table.concat(can, " \194\183 ")
end

-- For /bff test.
function R.Explain(text, direct)
	local req = R.Read(text, direct)
	if not req then return L["Nothing I sell in that line."] end
	local wants, can = R.Summary(req)
	return L["Read as"] .. ": " .. wants .. (can ~= "" and ("  [" .. can .. "]") or "")
		.. (req.confidence == "weak" and ("  " .. L["(not sure)"]) or "") .. "  (" .. req.lang .. ")"
end

-- The user's own trigger and ignore words (db.words), handed to the parser. Called at login and by the editor.
function R.LoadWords()
	local db = ns.db
	if type(db.words) ~= "table" then db.words = {} end
	local w = db.words
	if type(w.trigger) ~= "table" then w.trigger = {} end
	if type(w.ignore) ~= "table" then w.ignore = {} end
	for _, list in pairs({ w.trigger, w.ignore }) do
		while #list > ns.Parser.USER_WORDS_MAX do table.remove(list) end
	end
	ns.Parser.SetUserWords(w.trigger, w.ignore)
end
function R.SetWords(kind, text)
	R.LoadWords()
	ns.db.words[kind] = ns.Parser.SplitWords(text)
	R.LoadWords()
end

-- /bff audit on records a bounded sample on this character. Only the rows survive a reload.
local auditing, AUDIT_LIMIT = false, 5000
local sources = { { "trade", "Trade" }, { "general", "General" }, { "say", "Say" }, { "yell", "Yell", "say" },
	{ "lfg", "LookingForGroup", "other" }, { "other", "Other channels" } }
local function auditStarted()
	local listen, names = ns.db.listen, {}
	if listen.trade then names[#names + 1] = L["Trade"] end
	if listen.general then names[#names + 1] = L["General"] end
	if listen.say then names[#names + 1] = L["Say and Yell"] end
	if listen.other then names[#names + 1] = L["LookingForGroup and other public channels"] end
	if #names == 0 then return L["Audit on. Enable public channels in Settings > Listening to start recording."] end
	return L["Recording %s. /reload to stop and save."]:format(table.concat(names, " · "))
end
local function printCounts(counts, recording)
	local parts = {}
	for _, source in ipairs(sources) do
		local n = counts[source[1]]
		if n or (recording and ns.db.listen[source[3] or source[1]]) then
			parts[#parts + 1] = L[source[2]] .. " " .. (n or 0)
		end
	end
	if #parts > 0 then ns.Print(table.concat(parts, "  ·  ")) end
end
local function breakdown(rows)
	local counts = {}
	for _, row in ipairs(rows) do
		local key = row.channel or "other"
		counts[key] = (counts[key] or 0) + 1
	end
	printCounts(counts, auditing)
end
local function auditFull()
	local reached = auditing
	auditing = false
	local message = L["Audit complete (%d/%d). /reload to save."]:format(AUDIT_LIMIT, AUDIT_LIMIT)
	ns.Print(message)
	if reached then
		breakdown(ns.char.publicAudit)
		ns.Signal("AUDIT_NOTICE", message)
	end
end
-- Streaming is session-only. WoW owns the raw log. The external collector reads it
-- independently, so never claim that a file has been archived or turn off another logger.
local streaming, startedHere
local function streamCount()
	ns.Print(L["Stream heard %d public messages this session. Check the collector for saved counts."]:format(streaming.total))
end
local function logging()
	if type(LoggingChat) ~= "function" then return nil end
	local ok, active = pcall(LoggingChat)
	if ok then return not not active end
end
local function streamStatus()
	streamCount()
	printCounts(streaming, true)
	local active = logging()
	if active == nil then ns.Print(L["Could not verify WoW chat logging. Check /chatlog."])
	elseif not active then ns.Print(L["WoW chat logging is off."])
	elseif startedHere then ns.Print(L["WoW chat logging is on, including private chat. The local collector must run separately. /bff audit off to stop."])
	else ns.Print(L["WoW chat logging was already on. Use /chatlog to stop it."]) end
end
local function stopStream()
	if startedHere then pcall(LoggingChat, false) end
	if startedHere and logging() ~= false then
		ns.Print(L["Could not verify WoW chat logging. Check /chatlog."])
		return false
	end
	if streaming then streamStatus() end
	streaming, startedHere = nil, nil
	return true
end
ns.On("PLAYER_LOGOUT", function()
	if startedHere then pcall(LoggingChat, false) end
end)

function R.Audit(cmd)
	local rows = ns.char.publicAudit
	if cmd == "stream" then
		local active = logging()
		if active == false and pcall(LoggingChat, true) then
			active = logging()
			startedHere = active
		end
		if not active then
			ns.Print(L["Could not verify WoW chat logging. Check /chatlog."])
			return
		end
		streaming, auditing = streaming or { total = 0 }, false
		ns.Signal("AUDIT_NOTICE")
		streamStatus()
		return
	elseif streaming then
		if cmd ~= "on" and cmd ~= "off" and cmd ~= "clear" then return streamStatus() end
		if not stopStream() then return end
		if cmd == "off" then return end
	end
	if cmd == "on" then
		if rows and #rows >= AUDIT_LIMIT then return auditFull() end
		ns.char.publicAudit, auditing = rows or {}, true
		ns.Print(auditStarted())
	elseif cmd == "off" then
		auditing = false
		ns.Print(L["Public chat audit off. /reload to save."])
	elseif cmd == "clear" then
		ns.char.publicAudit, auditing = nil, false
		ns.Signal("AUDIT_NOTICE")
		ns.Print(L["Public chat audit cleared. /reload to save."])
	else
		ns.Print(L["Public chat audit %s (%d/%d). /bff audit on, off, clear"]:format(
			auditing and "on" or "off", rows and #rows or 0, AUDIT_LIMIT))
		if rows then breakdown(rows) end
	end
end

-- Only built-in public channels have a positive zone channel ID. The local chat tab number
-- and a name containing "trade" cannot tell us whether a custom channel is private.
local publicChannels = { [1] = "general", [2] = "trade", [42] = "trade", [46] = "trade", [26] = "lfg" }
local function publicSource(id)
	if ns.Secret(id) or type(id) ~= "number" or id <= 0 then return end
	return publicChannels[id] or "other"
end
local function capture(text, channel)
	if type(text) ~= "string" then return end
	-- Keep the visible item and recipe labels, never a sender field or the hidden link data.
	local visible = text:gsub("|Hplayer:.-|h.-|h", "[player]"):gsub("|H.-|h(.-)|h", "%1")
	local row = { channel = channel, text = visible:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""),
		at = time and time(), result = "none" }
	local rows = ns.char.publicAudit
	rows[#rows + 1] = row
	return row
end

-- Save what the live reader actually decided, before any invitation or queue rules.
local function verdict(row, req)
	if req and req.cancel then row.result = "cancel" return end
	if not req and not R.unsold then return end
	row.result = req and req.confidence or "unsold"
	row.matches = {}
	for i, line in ipairs(req and req.lines or R.unsold) do
		row.matches[i] = { service = line.service, item = line.item, state = line.state }
	end
end

local function hear(text, sender, source, direct, channel)
	local key = ns.KeyOf(sender)
	if ns.IsOwnKey(key) then return end
	-- Only counters survive this event. They measure the enabled radar sources,
	-- independently of the external reader and WoW's buffered log.
	if streaming and channel and type(text) == "string" and logging() then
		streaming.total = streaming.total + 1
		streaming[channel] = (streaming[channel] or 0) + 1
		if streaming.total % 500 == 0 then streamCount() end
	end
	local row = auditing and channel and capture(text, channel)
	-- Search and cart commands never go through free-text matching. The module submits an
	-- explicit checkout as one exact request, including every cast.
	if type(text) == "string" and text:find("^%s*!") then
		for _, id in ipairs(ns.moduleOrder) do
			local browse = ns.modules[id].browse
			if browse and browse(text, sender, direct and source == L["Whisper"]) then
				if row then row.result = "command" end
				return
			end
		end
	end
	local q = ns.Desk.Queue and ns.queue
	local had = q and key and q:find(key) or nil
	-- we answered "can't do" and kept quiet: now they wrote again, so their conversation window may open
	if direct and had and had.quiet then
		had.quiet = nil
		ns.Signal("CUSTOMER_REPLIED", had)
	end
	R.unsold = nil
	local req = R.Read(text, direct, direct and had ~= nil, had ~= nil and had.stage == "lead", had)
	if row then verdict(row, req) end
	if R.unsold and ns.Demand and ns.Demand.Extra then ns.Demand.Extra(key, R.unsold) end
	-- "ok" to what we offered in place of what they asked (the closest enchant we have): that is their order now
	if direct and had and had.suggest and (not req or #req.lines == 0) and ns.Parser.agrees(text) and ns.Desk.TakeSuggestion then
		if ns.Desk.TakeSuggestion(had) then return end
	end
	-- "link mats", "what mats for crusader?": the list of what their order takes is sent to them
	local askMats = direct and ns.Parser.asksMats(text) and ns.Mats ~= nil
	if askMats and had and (not req or #req.lines == 0) and ns.Mats.Asked(had) then return end
	if askMats and req and #req.lines > 0 then req.askMats = true end
	-- a customer with an order who names an amount ("can i do 30s", with or without a question mark) is bargaining
	if not req and direct and had and ns.Parser.namesAmount(text) then
		req = { lines = {}, priceQuestion = true, lang = had.lang }
	end
	-- "im here" from someone who was in another city: their request goes on
	if direct and had and (not req or #req.lines == 0) and ns.Desk.Arrived(had, text) then return end
	if not req then return end
	-- heard through the zone's own channel, or said beside us: they are where we are
	-- (not Trade: the capitals share it, which is how somebody in another city reaches us at all)
	req.near = source == L["Say"] or source == L["Yell"] or R.ChannelKind(source) == "general" or nil
	if req.cancel then
		-- served elsewhere: the lead goes, nothing is said. (An order we already took is left alone.)
		if had and had.stage == "lead" then ns.Desk.Dismiss(had, true) end
		return
	end
	-- "what do you sell", "where are you": one opt-in answer, nothing else to do with the line
	if direct and req.question and req.question ~= "can" and ns.Replies and #req.lines == 0 then
		ns.Replies.Answer(sender, req)
		if not (req.invite or req.priceQuestion) then return end
	end
	ns.Desk.Handle(sender, req, source, direct, text)
	local t = q and key and q:find(key) or nil
	if t and #req.lines > 0 then
		-- the "?" marker: a request we are not sure about, until the user takes it
		if not had then t.weak = ns.Desk.WeakOf(req)
		elseif req.confidence == "sure" then t.weak = nil end
		if askMats then ns.Mats.Asked(t) end
		if direct and ns.Replies then ns.Replies.After(t, req) end
	end
end
local function addLead(...)
	ns.heard = debugprofilestop and debugprofilestop() or nil -- how long until the invitation: in the log (/bff log)
	hear(...)
	ns.heard = nil
	if auditing and #ns.char.publicAudit >= AUDIT_LIMIT then auditFull() end
end
R.AddLead = addLead

-- Are we inside a dungeon, raid, battleground or arena?
function R.InInstance()
	if not IsInInstance then return false end
	local ok, inside, kind = pcall(IsInInstance)
	if not ok or (issecretvalue and (issecretvalue(inside) or issecretvalue(kind))) then return false end
	return inside and kind ~= "none" and kind ~= nil and true or false
end

local channelKind
function R.ChannelKind(name) return channelKind(name) end
function channelKind(name)
	name = tostring(name or ""):lower()
	if name:find("trade", 1, true) or name:find("commerce", 1, true) then return "trade" end
	if name:find("general", 1, true) or name:find("général", 1, true) then return "general" end
	return "other"
end

ns.Listen("READY", function()
	R.LoadWords()
	local listen = ns.db.listen
	ns.On("CHAT_MSG_CHANNEL", function(text, sender, _, channelName, _, _, zoneChannelID, _, baseName)
		if ns.Secret(channelName) or ns.Secret(baseName) then return end
		local name = (baseName and baseName ~= "") and baseName or channelName
		local kind = channelKind(name)
		if not listen[kind] then return end
		addLead(text, sender, tostring(name), false, (auditing or streaming) and publicSource(zoneChannelID))
	end)
	-- Inside a dungeon, raid or battleground the group is not a queue of customers: "sw" there is a boss or a plan.
	-- What is said nearby or in the group makes no new request; only someone already on the Desk is still heard.
	local function known(sender)
		local key = ns.KeyOf(sender)
		return ns.queue ~= nil and key ~= nil and ns.queue:find(key) ~= nil
	end
	local function near(text, sender, source, channel)
		if not listen.say or (R.InInstance() and not known(sender)) then return end
		addLead(text, sender, source, false, channel)
	end
	ns.On("CHAT_MSG_SAY", function(text, sender) near(text, sender, L["Say"], "say") end)
	ns.On("CHAT_MSG_YELL", function(text, sender) near(text, sender, L["Yell"], "yell") end)
	ns.On("CHAT_MSG_WHISPER", function(text, sender) if listen.whisper then addLead(text, sender, L["Whisper"], true) end end)
	local function group(text, sender)
		if listen.group and not (R.InInstance() and not known(sender)) then addLead(text, sender, L["Group"], true) end
	end
	R.Group = group
	ns.On("CHAT_MSG_PARTY", group)
	ns.On("CHAT_MSG_PARTY_LEADER", group)
	ns.On("CHAT_MSG_RAID", group)
	ns.On("CHAT_MSG_RAID_LEADER", group)
end)
