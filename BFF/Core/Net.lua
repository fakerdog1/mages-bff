-- Sellers helping sellers. Copies of the addon talk to each other through hidden addon messages on a chat channel
-- of their own ("BFFnet"); nothing of it shows in anyone's chat. Two things are done with it:
--   * Referrals. Someone whispers you for a thing you cannot do: your addon asks the others "who has this, here,
--     now?" and hands the request to the first who does. It lands on that seller's Desk like a request heard in
--     public chat, and their addon invites or whispers by their own settings. The customer is not sent anywhere
--     by us. Nobody owes anybody: it is a favour.
--   * Shared demand. Every five minutes each addon says what was asked for around it, as counts. The Market
--     panel shows what is wanted where you are not.
-- Never sent: customer names (except the one customer you refer, to the one seller you refer them to), prices,
-- earnings, conversations. Off with one tick in Settings > Automation.
--
-- Messages, fields cut by "^":   1^H^zone            I am here
--                                1^Q^id^service^item^zone   who can do this in this zone?
--                                1^A^id              I can
--                                1^R^seller^customer^service^item   I sent you this customer
--                                1^D^zone^key=n,key=n       asked for around me in the last five minutes
local ADDON, ns = ...
local L = ns.L
local N = { PREFIX = "BFF", CHANNEL = "BFFnet", V = "1", WAIT = 2.5, PEER_LIFE = 900, POOL_LIFE = 3600 }
ns.Net = N
N.peers, N.pool, N.pending, N.asked, N.recent = {}, {}, {}, {}, {}

ns.AddStrings("frFR", {
	["Referred by %s"] = "Envoyé par %s",
	["%s whispered for %s, which you cannot do. Passed on to %s."] = "%s a chuchoté pour %s, que vous ne pouvez pas faire. Demande passée à %s.",
	["%s passed %s on to you, for %s."] = "%s vous a passé %s, pour %s.",
})

local function now() return (GetTime and GetTime()) or 0 end
local function clean(s) return (tostring(s or ""):gsub("[%^%c|]", "")) end
function N.Enabled() return ns.db ~= nil and ns.db.net ~= false end

-- Where we stand, the same on every client whatever its language: the map's number.
function N.Zone()
	local ok, id = pcall(function() return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") end)
	if ok and type(id) == "number" then return tostring(id) end
	return clean(GetRealZoneText and GetRealZoneText() or "?")
end

-- ---------------------------------------------------------------------------------------------
-- The channel
local function channelId()
	local id = GetChannelName and GetChannelName(N.CHANNEL)
	return type(id) == "number" and id > 0 and id or nil
end
N.ChannelId = channelId
function N.Join()
	if not N.Enabled() or channelId() then return end
	local join = JoinTemporaryChannel or JoinChannelByName
	if not join then return end
	pcall(join, N.CHANNEL)
	-- it is not a channel to read: taken out of every chat window
	for i = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
		local frame = _G["ChatFrame" .. i]
		if frame and ChatFrame_RemoveChannel then pcall(ChatFrame_RemoveChannel, frame, N.CHANNEL) end
	end
end
function N.Leave()
	if channelId() and LeaveChannelByName then pcall(LeaveChannelByName, N.CHANNEL) end
end

-- One message at a time, a good second apart: the game drops what is sent faster on a channel.
local queue, lastSent = {}, -10
local function pump()
	if #queue == 0 then return end
	local wait = 1.3 - (now() - lastSent)
	if wait > 0 then
		if C_Timer and C_Timer.After then C_Timer.After(wait + 0.05, pump) end
		return
	end
	local text = table.remove(queue, 1)
	local id = channelId()
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
	if id and send and N.Enabled() then
		lastSent = now()
		pcall(send, N.PREFIX, text, "CHANNEL", id)
	end
	if #queue > 0 and C_Timer and C_Timer.After then C_Timer.After(1.35, pump) end
end
function N.Send(kind, ...)
	if not N.Enabled() then return false end
	local parts = { N.V, kind }
	for i = 1, select("#", ...) do parts[#parts + 1] = clean((select(i, ...))) end
	local text = table.concat(parts, "^")
	if #text > 250 or #queue >= 12 then return false end
	queue[#queue + 1] = text
	pump()
	return true
end

-- ---------------------------------------------------------------------------------------------
-- Can we do this, here, now? A line of our own, judged by the module that sells the service.
local function lineFor(service, item)
	for _, m in ipairs(ns.ActiveModules()) do
		for _, s in ipairs(m.services or {}) do
			if s.id == service then return { service = service, item = (item ~= "" and item) or nil, module = m.id }, m end
		end
	end
end
function N.CanDo(service, item)
	local db = ns.db
	if not db.open or db.sell[service] == false then return false end
	local line, m = lineFor(service, item)
	if not line or not m.verdict or not line.item then return false end
	local ok, state = pcall(m.verdict, line)
	return ok and state == "ready"
end
local function describe(service, item)
	local line, m = lineFor(service, item)
	if line and m.describe then
		local ok, text = pcall(m.describe, line, ns.Lang())
		if ok and type(text) == "string" and text ~= "" then return text end
	end
	return tostring(service) .. ((item and item ~= "") and (" " .. tostring(item)) or "")
end

-- ---------------------------------------------------------------------------------------------
-- Referrals
-- Asks the other sellers who can do this where we stand. done(seller) is called once, after the wait, with the
-- name of one who answered (the first), or nil.
local counter = 0
function N.Ask(service, item, done)
	if not N.Enabled() or not channelId() or not (C_Timer and C_Timer.After) then done(nil) return end
	counter = counter + 1
	local id = tostring(math.random(1000, 9999)) .. counter
	N.pending[id] = { answers = {} }
	if not N.Send("Q", id, service, item or "", N.Zone()) then N.pending[id] = nil done(nil) return end
	C_Timer.After(N.WAIT + 1.4, function()
		local p = N.pending[id]
		N.pending[id] = nil
		done(p and p.answers[1] or nil)
	end)
end
local function remember(dir, seller, customer, what)
	local db = ns.db
	if type(db.referrals) ~= "table" then db.referrals = {} end
	table.insert(db.referrals, 1, { dir = dir, seller = seller, customer = customer, what = what, at = time and time() or 0 })
	while #db.referrals > 100 do table.remove(db.referrals) end
	ns.Signal("LEDGER_CHANGED")
end
-- We sent `customer` to `seller` for this: their addon is told, and it is noted.
function N.Refer(seller, customer, service, item)
	N.Send("R", seller, customer, service, item or "")
	remember("out", seller, customer, describe(service, item))
end
-- The lists the Earnings tab shows.
function N.Referrals() return (ns.db and type(ns.db.referrals) == "table" and ns.db.referrals) or {} end

local handlers = {}
function handlers.H(sender, zone) end
function handlers.Q(sender, id, service, item, zone)
	if not id or not service or zone ~= N.Zone() then return end
	if not N.CanDo(service, item) then return end
	local key = ns.KeyOf(sender)
	N.asked[key] = { service = service, item = item or "", at = now(), id = id, heard = 0 }
	-- not everyone at once: a moment of our own, and no word when three have already answered
	local function answer()
		local a = N.asked[key]
		if a and a.id == id and a.heard < 3 then N.Send("A", id) end
	end
	if C_Timer and C_Timer.After then C_Timer.After(0.2 + math.random() * 1.2, answer) else answer() end
end
function handlers.A(sender, id)
	local p = N.pending[id]
	if p then p.answers[#p.answers + 1] = sender end
	for _, a in pairs(N.asked) do
		if a.id == id then a.heard = a.heard + 1 end
	end
end
-- Someone sent us a customer. Believed only from a seller whose question we answered a moment ago, for that
-- very thing, and once: nobody can make this addon invite people at will.
function handlers.R(sender, seller, customer, service, item)
	-- names on this realm have two words ("Mara Stone"): both are carried, and "me" is told by either spelling
	if not seller or not customer or not ns.IsMe(seller) then return end
	local key = ns.KeyOf(sender)
	local a = N.asked[key]
	if not a or now() - a.at > 60 or a.service ~= service or a.item ~= (item or "") then return end
	N.asked[key] = nil
	if #customer > 48 or not customer:match("^[%a\128-\255][%a\128-\255' ]*%-?[%a\128-\255' ]*$") or ns.IsMe(customer) then return end
	if not N.CanDo(service, item) then return end
	local line, m = lineFor(service, item)
	line.state = "ready"
	local short = ns.ShortName(sender) or sender
	remember("in", sender, customer, describe(service, item))
	ns.Print(L["%s passed %s on to you, for %s."]:format(short, ns.ShortName(customer) or customer, describe(service, item)))
	-- like a request heard in public chat: this seller's own "on a request" choices decide what happens
	ns.Desk.Handle(customer, { lines = { line }, lang = ns.Lang(), referredBy = ns.FirstName(sender) }, L["Referred by %s"]:format(short), false, "")
end

-- ---------------------------------------------------------------------------------------------
-- Shared demand
-- What was asked for around us since the last word, at most eight things.
function N.Heard(ticket)
	for _, l in ipairs(type(ticket) == "table" and ticket.lines or {}) do
		if l.service then
			local key = clean(l.service .. (l.item and (":" .. tostring(l.item)) or "")):gsub("[=,]", "")
			N.recent[key] = (N.recent[key] or 0) + 1
		end
	end
end
function N.Tell()
	local list = {}
	for key, n in pairs(N.recent) do list[#list + 1] = { key = key, n = n } end
	N.recent = {}
	table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.key < b.key end)
	local parts, len = {}, 0
	for i = 1, math.min(8, #list) do
		local part = list[i].key .. "=" .. list[i].n
		if len + #part > 190 then break end
		parts[#parts + 1], len = part, len + #part + 1
	end
	if #parts > 0 then N.Send("D", N.Zone(), table.concat(parts, ",")) else N.Send("H", N.Zone()) end
end
function handlers.D(sender, zone, counts)
	if not zone or type(counts) ~= "string" then return end
	local key, n = ns.KeyOf(sender), 0
	for k, v in counts:gmatch("([^=,]+)=(%d+)") do
		n = n + 1
		if n > 8 then break end
		N.pool[#N.pool + 1] = { from = key, zone = zone, key = k, n = math.min(50, tonumber(v) or 0), at = now() }
	end
	while #N.pool > 400 do table.remove(N.pool, 1) end
	ns.Signal("DEMAND_CHANGED")
end
-- What other sellers heard in the last hour where we are not: { { key, service, item, count }, ... } (at most
-- `max`), and how many sellers are around. Sellers in one zone hear the same chat: the highest count of a zone is
-- taken, not their sum; zones are added up.
function N.Pooled(max)
	local t, here = now(), N.Zone()
	local per = {} -- zone -> key -> sender -> n
	for _, e in ipairs(N.pool) do
		if t - e.at <= N.POOL_LIFE and e.zone ~= here then
			per[e.zone] = per[e.zone] or {}
			per[e.zone][e.key] = per[e.zone][e.key] or {}
			per[e.zone][e.key][e.from] = (per[e.zone][e.key][e.from] or 0) + e.n
		end
	end
	local sum = {}
	for _, keys in pairs(per) do
		for key, senders in pairs(keys) do
			local best = 0
			for _, n in pairs(senders) do if n > best then best = n end end
			sum[key] = (sum[key] or 0) + best
		end
	end
	local list = {}
	for key, n in pairs(sum) do
		list[#list + 1] = { key = key, service = key:match("^([^:]+)"), item = key:match(":(.+)$"), count = n }
	end
	table.sort(list, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.key < b.key end)
	while #list > (max or 6) do table.remove(list) end
	return list, N.Online()
end
function N.Online()
	local n, t = 0, now()
	for _, p in pairs(N.peers) do
		if t - p.at <= N.PEER_LIFE then n = n + 1 end
	end
	return n
end

-- ---------------------------------------------------------------------------------------------
function N.Receive(prefix, text, _, sender)
	if prefix ~= N.PREFIX or type(text) ~= "string" or type(sender) ~= "string" or not N.Enabled() then return end
	if ns.IsMe(sender) then return end
	local parts = {}
	for part in (text .. "^"):gmatch("(.-)%^") do parts[#parts + 1] = part end
	if parts[1] ~= N.V or not handlers[parts[2] or ""] then return end
	local key = ns.KeyOf(sender)
	if not key then return end
	N.peers[key] = { name = sender, at = now() }
	pcall(handlers[parts[2]], sender, parts[3], parts[4], parts[5], parts[6])
end

ns.Listen("READY", function()
	local reg = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
	if reg then pcall(reg, N.PREFIX) end
	-- CHAT_MSG_ADDON goes through the common gate: an unreadable (secret) message never reaches us
	ns.On("CHAT_MSG_ADDON", N.Receive)
	ns.Listen("NEW_REQUEST", N.Heard)
	if C_Timer and C_Timer.After then
		-- after the game's own channels took their numbers: a channel joined too early becomes number 1
		C_Timer.After(20, function() N.Join() N.Send("H", N.Zone()) end)
		if C_Timer.NewTicker then C_Timer.NewTicker(300, function() N.Join() N.Tell() end) end
	end
end)
