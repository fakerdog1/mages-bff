-- Chat radar: listens to chat, asks the parser what a line wants, asks the modules whether we can do it, and
-- hands every request to the desk.
local ADDON, ns = ...
local L = ns.L
ns.AddStrings("frFR", {
	["no longer needs it"] = "n'en a plus besoin",
	["asks what you sell"] = "demande ce que vous vendez",
	["asks where you are"] = "demande où vous êtes",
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
	local active = {}
	for _, m in ipairs(mods) do active[m.id] = m end
	local kept = {}
	R.unsold = nil
	for _, line in ipairs(req.lines) do
		local m = active[line.module]
		-- a service you switched off: not listed, but still counted for the Market panel (hear, below)
		if m and not ns.Desk.Sells(line.service) then
			R.unsold = R.unsold or {}
			R.unsold[#R.unsold + 1] = line
		end
		if m and ns.Desk.Sells(line.service) then
			if m.verdict then
				local ok, state, unlock = pcall(m.verdict, line)
				line.state, line.unlock = ok and state or "unknown", ok and unlock or nil
			end
			kept[#kept + 1] = line
		end
	end
	req.lines = kept
	if #kept == 0 then req.confidence = nil end
	if req.question == "can" and #kept == 0 then req.question = nil end
	if #kept == 0 and not (direct and (req.invite or req.priceQuestion or req.thanks or req.question)) then return nil end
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

local function hear(text, sender, source, direct)
	if ns.IsMe(sender) then return end
	-- Browse commands are questions even when replies are off or throttled. Keep them out of
	-- order matching, demand counts and follow-ups to an existing ticket.
	if type(text) == "string" and text:find("^%s*!") then
		for _, id in ipairs(ns.moduleOrder) do
			local browse = ns.modules[id].browse
			if browse and browse(text, sender, direct and source == L["Whisper"]) then return end
		end
	end
	local key = ns.KeyOf(sender)
	local q = ns.Desk.Queue and ns.queue
	local had = q and key and q:find(key) or nil
	-- we answered "can't do" and kept quiet: now they wrote again, so their conversation window may open
	if direct and had and had.quiet then
		had.quiet = nil
		ns.Signal("CUSTOMER_REPLIED", had)
	end
	R.unsold = nil
	local req = R.Read(text, direct, direct and had ~= nil, had ~= nil and had.stage == "lead", had)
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
	if name:find("general", 1, true) then return "general" end
	return "other"
end

ns.Listen("READY", function()
	R.LoadWords()
	local listen = ns.db.listen
	ns.On("CHAT_MSG_CHANNEL", function(text, sender, _, channelName, _, _, _, _, baseName)
		local name = (baseName and baseName ~= "") and baseName or channelName
		local kind = channelKind(name)
		if listen[kind] then addLead(text, sender, tostring(name), false) end
	end)
	-- Inside a dungeon, raid or battleground the group is not a queue of customers: "sw" there is a boss or a plan.
	-- What is said nearby or in the group makes no new request; only someone already on the Desk is still heard.
	local function known(sender)
		local key = ns.KeyOf(sender)
		return ns.queue ~= nil and key ~= nil and ns.queue:find(key) ~= nil
	end
	local function near(text, sender, source)
		if listen.say and not (R.InInstance() and not known(sender)) then addLead(text, sender, source, false) end
	end
	ns.On("CHAT_MSG_SAY", function(text, sender) near(text, sender, L["Say"]) end)
	ns.On("CHAT_MSG_YELL", function(text, sender) near(text, sender, L["Yell"]) end)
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
