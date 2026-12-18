-- Sellers helping sellers. Copies of the addon talk to each other through hidden addon messages on a chat channel
-- of their own ("BFFnet"); nothing of it shows in anyone's chat. Two things are done with it:
--   * Referrals. Someone whispers you for a thing you cannot do: your addon asks the others "who has this, here,
--     now?" and hands the request to the first who does. It lands on that seller's Desk like a request heard in
--     public chat, and their addon invites or whispers by their own settings. The customer is not sent anywhere
--     by us. Nobody owes anybody: it is a favour.
--   * Shared demand. Every five minutes each addon says what was asked for around it, as counts. The Market
--     panel shows what is wanted where you are not.
-- And around it, the Community tab (UI/Network.lua): communities of sellers (everyone who typed the same community
-- name is in it; "circle" in the code; up to three per character, the first one first for our customers), members with what they sell and who is online, invitations, the sellers we prefer
-- (favourites) and never deal with (blocked), a customer passed on by hand, thanks (sent by itself once a customer
-- we were sent has paid), and what happened lately.
-- Never sent: customer names (except the one customer you refer, to the one seller you refer them to), prices,
-- earnings, conversations. A community's name goes on the channel only while it is listed (each member's choice,
-- on unless switched off in the tab's Options), for the list of communities anyone can join; a community kept off
-- the list goes out as a fingerprint only, and an invitation whispers its name to the one seller invited. Off with
-- one tick in Settings > Automation.
--
-- Messages, fields cut by "^":   1^H^zone^sells^open^circles^class^helped^thanks^travel
--                                                     I am here, I sell these services, my shop is open (1/0), my
--                                                     communities' fingerprints ("a,b"; "" = none), my class,
--                                                     customers I passed on in the last 7 days, thanks I received,
--                                                     I teleport to customers in other cities (1/0)
--                                1^C^name,name       the communities I list, by name, right after my hello (only
--                                                    a name whose fingerprint is in my hello counts)
--                                1^Q^id^service^item^zone   who can do this in this zone?
--                                1^A^id              I can
--                                1^R^seller^customer^service^item   I sent you this customer
--                                1^D^zone^key=n,key=n       asked for around me in the last five minutes
-- Whispered to one seller:       1^R^...             the same, passed on by hand (believed from our communities and
--                                                    favourites only)
--                                1^K^customer        I took the customer you sent me
--                                1^T^customer^served thank you for sending me this customer (served = "1": they paid)
--                                1^I^community       join my community (its name, to this one seller)
local ADDON, ns = ...
local L = ns.L
local N = { PREFIX = "BFF", CHANNEL = "BFFnet", V = "1", WAIT = 2.5, PEER_LIFE = 900, POOL_LIFE = 3600 }
ns.Net = N
N.peers, N.pool, N.pending, N.asked, N.recent = {}, {}, {}, {}, {}

ns.AddStrings("frFR", {
	["Referred by %s"] = "Envoyé par %s",
	["%s whispered for %s, which you cannot do. Passed on to %s."] = "%s a chuchoté pour %s, que vous ne pouvez pas faire. Demande passée à %s.",
	["%s passed %s on to you, for %s."] = "%s vous a passé %s, pour %s.",
	["%s thanked you for sending %s."] = "%s vous remercie de lui avoir envoyé %s.",
	["%s's addon did not take %s: they may not have you in their community or favourites, or cannot do it right now."] = "L'addon de %s n'a pas pris %s : il ne vous a peut-être pas dans sa communauté ou ses favoris, ou ne peut pas le faire maintenant.",
	["%s served %s and thanked you."] = "%s a servi %s et vous remercie.",
	["Invited %s to %s. If they use a BFF addon, it asks them."] = "%s invité dans %s. Son addon BFF lui propose de vous rejoindre.",
	["%s invites you to the community %s: /bff, Community tab, to join."] = "%s vous invite dans la communauté %s : /bff, onglet Entraide, pour la rejoindre.",
	["You joined the community %s."] = "Vous avez rejoint la communauté %s.",
	["You left the community %s."] = "Vous avez quitté la communauté %s.",
	["Sent %s to %s, for %s."] = "%s envoyé à %s, pour %s.",
})

local function now() return (GetTime and GetTime()) or 0 end
local function wall() return (time and time()) or 0 end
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
	if #text > 250 then return false end
	-- a newer hello (or list of communities) replaces one still waiting: only the last word about us counts
	if kind == "H" or kind == "C" then
		local head = N.V .. "^" .. kind .. "^"
		for i = #queue, 1, -1 do
			if queue[i]:sub(1, #head) == head then table.remove(queue, i) end
		end
	end
	if #queue >= 12 then return false end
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
		done(N.Pick(p and p.answers or {}))
	end)
end
local function remember(dir, seller, customer, what)
	local db = ns.db
	if type(db.referrals) ~= "table" then db.referrals = {} end
	local e = { dir = dir, seller = seller, customer = customer, what = what, at = wall() }
	table.insert(db.referrals, 1, e)
	while #db.referrals > 100 do table.remove(db.referrals) end
	local s = N.Seller(seller, true)
	if s then
		if dir == "out" then s.sent = (s.sent or 0) + 1 else s.got = (s.got or 0) + 1 end
	end
	ns.Signal("LEDGER_CHANGED")
	return e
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
	if not id or not service or zone ~= N.Zone() or N.Blocked(sender) then return end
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
	if not seller or not customer or not ns.IsMe(seller) or N.Blocked(sender) then return end
	local key = ns.KeyOf(sender)
	local a = N.asked[key]
	if not a or now() - a.at > 60 or a.service ~= service or a.item ~= (item or "") then
		-- not asked: passed on by hand, believed only from our communities and our favourites, one a half minute
		if not N.Preferred(N.Seller(sender)) then return end
		if N.direct[key] and now() - N.direct[key] < 30 then return end
		N.direct[key] = now()
	else
		N.asked[key] = nil
	end
	if #customer > 48 or not customer:match("^[%a\128-\255][%a\128-\255' ]*%-?[%a\128-\255' ]*$") or ns.IsMe(customer) then return end
	if not N.CanDo(service, item) then return end
	local line, m = lineFor(service, item)
	line.state = "ready"
	local short = ns.ShortName(sender) or sender
	remember("in", sender, customer, describe(service, item))
	N.Whisper(sender, "K", customer)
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
	N.Hello()
	if #parts > 0 then N.Send("D", N.Zone(), table.concat(parts, ",")) end
end
function handlers.D(sender, zone, counts)
	if not zone or type(counts) ~= "string" then return end
	local key, n = ns.KeyOf(sender), 0
	for k, v in counts:gmatch("([^=,]+)=(%d+)") do
		n = n + 1
		if n > 8 then break end
		N.pool[#N.pool + 1] = { from = key, zone = zone, key = k, n = math.min(50, tonumber(v) or 0), at = now() }
		-- kept in the background for the Market panel (not our own zone: that chat we hear ourselves)
		if ns.Demand and ns.Demand.Far and zone ~= N.Zone() then ns.Demand.Far(key, zone, k, math.min(50, tonumber(v) or 0)) end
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
	return list, N.OnlineCount()
end
function N.OnlineCount()
	local n, t = 0, now()
	for _, p in pairs(N.peers) do
		if t - p.at <= N.PEER_LIFE then n = n + 1 end
	end
	return n
end

-- ---------------------------------------------------------------------------------------------
-- The sellers we know (the whole account): ns.db.sellers[key] = { name, seen (time()), zone (map number), sells
-- ("portal,enchant"), open, tags (their communities' fingerprints, "a,b"), since ({ [fingerprint] = time() we saw
-- them in it }), lists (the communities they list, "Name,Name"), class, helped, kudos, statsAt (their last figures),
-- travel (they teleport to customers in other cities),
-- fav, block, sent, got (customers each way), thanksIn
-- (they thanked us), thanksOut (we thanked them) }. Kept: the 150 seen last, and every favourite, blocked seller and
-- seller we passed customers with.
N.direct, N.MAX_SELLERS = {}, 150
local function sellerList()
	if type(ns.db.sellers) ~= "table" then ns.db.sellers = {} end
	return ns.db.sellers
end
local function keep(s) return s.fav or s.block or (s.sent or 0) > 0 or (s.got or 0) > 0 end
local function prune()
	local all, n = sellerList(), 0
	for _ in pairs(all) do n = n + 1 end
	while n > N.MAX_SELLERS do
		local oldKey, oldAt
		for k, s in pairs(all) do
			if not keep(s) and (not oldAt or (s.seen or 0) < oldAt) then oldKey, oldAt = k, s.seen or 0 end
		end
		if not oldKey then return end
		all[oldKey], n = nil, n - 1
	end
end
-- The record of a seller (made when `make`), and its key.
function N.Seller(name, make)
	local key = ns.KeyOf(name)
	if not key or not ns.db then return nil end
	local all = sellerList()
	if not all[key] and make then
		all[key] = { name = ns.ShortName(name) or name }
		prune()
	end
	return all[key], key
end
function N.Sellers() return sellerList() end
function N.Online(s, key)
	local p = N.peers[key or ns.KeyOf(s and s.name) or ""]
	return p ~= nil and now() - p.at <= N.PEER_LIFE
end
function N.Blocked(name)
	local s = N.Seller(name)
	return s ~= nil and s.block == true
end
function N.SetFavourite(name, on)
	local s = N.Seller(name, true)
	if not s then return end
	s.fav = on and true or nil
	if on then s.block = nil end
	ns.Signal("LEDGER_CHANGED")
end
function N.SetBlocked(name, on)
	local s = N.Seller(name, true)
	if not s then return end
	s.block = on and true or nil
	if on then s.fav = nil end
	ns.Signal("LEDGER_CHANGED")
end
function N.Forget(name)
	local _, key = N.Seller(name)
	if key then sellerList()[key] = nil ns.Signal("LEDGER_CHANGED") end
end

-- Communities ("circles"): sellers who typed the same name find each other. The hello carries a fingerprint of the
-- name; the name itself goes out only for the list of communities, while listed (hidden = kept off it: only who
-- knows the name can join). Up to N.MAX_CIRCLES per character, in our order of preference: the first one gets our
-- customers first. ns.char.circles = { { name, since, hidden } }.
N.MAX_CIRCLES = 3
local function fingerprint(name)
	local h = 5381
	for i = 1, #name do h = (h * 33 + name:byte(i)) % 4294967296 end
	return ("%08x"):format(h)
end
local function circleKey(name)
	name = tostring(name or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
	return name
end
local tagOf = {}
function N.TagOf(name)
	local key = circleKey(name)
	tagOf[key] = tagOf[key] or fingerprint("bff circle:" .. key)
	return tagOf[key]
end
local function circleList()
	local c = ns.char
	if not c then return {} end
	if type(c.circles) ~= "table" then
		c.circles = {}
		if type(c.circle) == "string" and c.circle ~= "" then c.circles[1] = { name = c.circle, since = c.circleSince } end -- one, before
	end
	c.circle, c.circleSince = nil, nil
	return c.circles
end
local function findCircle(name)
	local key = circleKey(name)
	for i, e in ipairs(circleList()) do
		if circleKey(e.name) == key then return i, e end
	end
end
local function cleanName(name) return (tostring(name or ""):gsub("[%^|%c,]", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 32)) end
-- Ours, in order: { { name, tag, since, rank } }.
function N.Circles()
	local out = {}
	for i, e in ipairs(circleList()) do out[i] = { name = e.name, tag = N.TagOf(e.name), since = e.since, rank = i, listed = not e.hidden } end
	return out
end
-- In the list of communities, or kept off it (only who knows the name can join).
function N.SetListed(name, on)
	local _, e = findCircle(name)
	if not e then return end
	e.hidden = (not on) or nil
	N.Hello(true)
	ns.Signal("LEDGER_CHANGED")
end
-- What we list: "Name,Name".
function N.Listed()
	local names = {}
	for _, e in ipairs(circleList()) do
		if not e.hidden then names[#names + 1] = e.name end
	end
	return table.concat(names, ",")
end
-- The first of ours (nil: in none).
function N.Circle()
	local e = circleList()[1]
	return e and e.name or nil
end
function N.HasCircle(name) return findCircle(name) ~= nil end
-- What our hello says: the fingerprints, "a,b".
function N.Tag()
	local tags = {}
	for i, e in ipairs(circleList()) do tags[i] = N.TagOf(e.name) end
	return table.concat(tags, ",")
end
local function hasTag(tags, tag) return type(tags) == "string" and tags ~= "" and ("," .. tags .. ","):find("," .. tag .. ",", 1, true) ~= nil end
local function tagsOf(s) return type(s) == "table" and (s.tags or s.tag) or nil end -- s.tag: one, before
-- Join a community (nil, "already" or "full" when not).
function N.JoinCircle(name)
	name = cleanName(name)
	if name == "" then return false end
	if findCircle(name) then return false, "already" end
	local list = circleList()
	if #list >= N.MAX_CIRCLES then return false, "full" end
	list[#list + 1] = { name = name, since = wall() }
	for key, inv in pairs(N.invites) do
		if circleKey(inv.name) == circleKey(name) then N.invites[key] = nil end
	end
	N.Note("joined", { community = name, me = true })
	ns.Print(L["You joined the community %s."]:format(name))
	N.Hello(true)
	ns.Signal("LEDGER_CHANGED")
	return true
end
function N.LeaveCircle(name)
	local i = findCircle(name)
	if not i then return false end
	local e = table.remove(circleList(), i)
	local tag = N.TagOf(e.name)
	for _, s in pairs(sellerList()) do
		if type(s.since) == "table" then s.since[tag] = nil end
	end
	N.Note("left", { community = e.name, me = true })
	ns.Print(L["You left the community %s."]:format(e.name))
	N.Hello(true)
	ns.Signal("LEDGER_CHANGED")
	return true
end
-- This community first for our customers.
function N.FirstChoice(name)
	local i = findCircle(name)
	if not i or i == 1 then return end
	table.insert(circleList(), 1, table.remove(circleList(), i))
	N.Hello(true)
	ns.Signal("LEDGER_CHANGED")
end
-- The best of our communities a seller is in: its place in our order and its name (nil: none).
function N.CircleRank(s)
	local tags = tagsOf(s)
	if not tags or tags == "" then return nil end
	for i, e in ipairs(circleList()) do
		if hasTag(tags, N.TagOf(e.name)) then return i, e.name end
	end
end
-- In any of our communities; in this one of ours.
function N.InCircle(s) return N.CircleRank(s) ~= nil end
function N.IsMember(s, name) return findCircle(name) ~= nil and hasTag(tagsOf(s), N.TagOf(name)) end
-- Ours to send customers to first: in one of our communities, or a favourite, and not blocked.
function N.Preferred(s)
	return type(s) == "table" and not s.block and (s.fav == true or N.InCircle(s))
end
-- Which of the sellers who answered gets the customer: our communities first (in our order), then a favourite,
-- then the first to answer; never a blocked one. With "only members and favourites" ticked, nobody else.
local function prefRank(s)
	local r = N.CircleRank(s)
	if r then return r end
	return (s and s.fav) and N.MAX_CIRCLES + 1 or N.MAX_CIRCLES + 2
end
N.PrefRank = prefRank
function N.Pick(answers)
	local best, rank
	for _, name in ipairs(answers or {}) do
		local s = N.Seller(name)
		if not (s and s.block) then
			local r = prefRank(s)
			if not (r == N.MAX_CIRCLES + 2 and ns.db.netMine) and (not best or r < rank) then best, rank = name, r end
		end
	end
	return best
end

-- What we sell, for the others' list of sellers: the services of the modules in use that are not switched off.
function N.Sells()
	local out, len = {}, 0
	for _, m in ipairs(ns.ActiveModules()) do
		local ok, usable = pcall(m.usable or function() return true end)
		if ok and usable ~= false then
			for _, sv in ipairs(m.services or {}) do
				local id = clean(sv.id):gsub(",", "")
				if ns.db.sell[sv.id] ~= false and id ~= "" and len + #id < 120 then
					out[#out + 1], len = id, len + #id + 1
				end
			end
		end
	end
	return table.concat(out, ",")
end
local function myClass()
	local ok, _, class = pcall(UnitClass, "player")
	return ok and type(class) == "string" and class or ""
end
-- Customers we passed on to other sellers in the last `days` (7), and thanks we were sent, all told.
function N.Helped(days)
	local n, from = 0, wall() - (days or 7) * 86400
	for _, e in ipairs(N.Referrals()) do
		if (e.at or 0) < from then break end
		if e.dir == "out" and not e.lost then n = n + 1 end
	end
	return n
end
function N.Kudos()
	local n = 0
	for _, s in pairs(sellerList()) do n = n + (tonumber(s.thanksIn) or 0) end
	return n
end
-- Teleporting to customers in other cities: a mage can, most sellers cannot, so it is each seller's own word, shown
-- to the others. Offered to mages for now (ns.char.travel, per character).
function N.CanTravel() return ns.modules.mage ~= nil and myClass() == "MAGE" end
function N.Travels() return ns.char ~= nil and ns.char.travel == true and N.CanTravel() end
function N.SetTravels(on)
	if not ns.char then return end
	ns.char.travel = on and true or nil
	N.Hello(true)
	ns.Signal("LEDGER_CHANGED")
end
local helloAt = -100
function N.Hello(force)
	if not force and now() - helloAt < 30 then return end
	helloAt = now()
	N.Send("H", N.Zone(), N.Sells(), ns.db.open and "1" or "0", N.Tag(), myClass(), N.Helped(), N.Kudos(), N.Travels() and "1" or "0")
	-- in a community: the ones we list, by name (empty: none, or all kept off the list)
	if N.Tag() ~= "" then N.Send("C", N.Listed()) end
end
-- The shop opened or closed: the others' lists say so (at most twice a minute).
function N.ShopChanged() if channelId() then N.Hello() end end
function handlers.H(sender, zone, sells, open, tag, class, helped, kudos, travel)
	local s = N.Seller(sender, true)
	if not s then return end
	s.zone = zone or s.zone
	if sells ~= nil then -- an older addon says only where it is
		local known, was = s.sells ~= nil or N.invited[ns.KeyOf(sender)] ~= nil, tagsOf(s)
		local tags = {}
		for t in tostring(tag or ""):gmatch("%x%x%x%x%x%x%x%x") do
			if #tags < 8 then tags[#tags + 1] = t end
		end
		s.sells, s.open, s.tags, s.tag = sells, open == "1", #tags > 0 and table.concat(tags, ",") or nil, nil
		if type(s.since) ~= "table" then s.since = {} end
		for _, e in ipairs(circleList()) do
			local t = N.TagOf(e.name)
			local before, inIt = hasTag(was, t), hasTag(s.tags, t)
			if inIt and not before then
				s.since[t] = wall()
				-- a seller we knew outside, now one of us (the first word from someone already in it is no news)
				if known and not s.block then N.Note("joined", { who = sender, community = e.name }) end
			elseif before and not inIt then
				s.since[t] = nil
				N.Note("left", { who = sender, community = e.name })
			elseif inIt and not s.since[t] then
				s.since[t] = wall()
			end
		end
	end
	if class ~= nil then
		s.class = class ~= "" and class or nil
		s.helped, s.kudos, s.statsAt = tonumber(helped) or 0, tonumber(kudos) or 0, wall()
	end
	if travel ~= nil then s.travel = travel == "1" or nil end -- older addons do not say
	ns.Signal("LEDGER_CHANGED")
end
-- The communities a seller lists, for the list of communities: a name counts only when its fingerprint is in their
-- hello (nobody lists a community they are not in).
function handlers.C(sender, names)
	local s = N.Seller(sender, true)
	if not s then return end
	local out = {}
	for name in tostring(names or ""):gmatch("[^,]+") do
		name = cleanName(name)
		if name ~= "" and #out < N.MAX_CIRCLES and hasTag(tagsOf(s), N.TagOf(name)) then out[#out + 1] = name end
	end
	s.lists = #out > 0 and table.concat(out, ",") or nil
	ns.Signal("LEDGER_CHANGED")
end
function N.SellsService(s, service)
	return type(s) == "table" and type(s.sells) == "string" and ("," .. s.sells .. ","):find("," .. service .. ",", 1, true) ~= nil
end

-- One message to one seller (an addon whisper: works from any zone).
function N.Whisper(target, kind, ...)
	if not N.Enabled() or type(target) ~= "string" then return false end
	local parts = { N.V, kind }
	for i = 1, select("#", ...) do parts[#parts + 1] = clean((select(i, ...))) end
	local text = table.concat(parts, "^")
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
	if #text > 250 or not send then return false end
	return pcall(send, N.PREFIX, text, "WHISPER", target) and true or false
end

-- Whispers for things we cannot do, in the last hour: the Network tab offers to pass each on by hand.
-- { customer, service, item, what, at, to = seller it went to }
N.MISSED_FOR = 3600
function N.Missed()
	local list = type(ns.db.missed) == "table" and ns.db.missed or {}
	ns.db.missed = list
	for i = #list, 1, -1 do
		if wall() - (list[i].at or 0) > N.MISSED_FOR then table.remove(list, i) end
	end
	return list
end
function N.NoteMissed(customer, service, item)
	if not (customer and service) then return nil end
	local list = N.Missed()
	local key = ns.KeyOf(customer)
	for i = #list, 1, -1 do
		if ns.KeyOf(list[i].customer) == key and list[i].service == service and list[i].item == item then table.remove(list, i) end
	end
	local m = { customer = customer, service = service, item = item, what = describe(service, item), at = wall() }
	table.insert(list, 1, m)
	while #list > 12 do table.remove(list) end
	ns.Signal("LEDGER_CHANGED")
	return m
end
-- Sellers to pass this on to by hand: heard from in the last 15 minutes, selling this service, not blocked; our
-- communities (in our order) and favourites first, then those in our zone. circle = the name of the best one they
-- share with us.
function N.Candidates(service)
	local out, here = {}, N.Zone()
	for key, s in pairs(sellerList()) do
		if not s.block and N.Online(s, key) and N.SellsService(s, service) then
			local _, circle = N.CircleRank(s)
			out[#out + 1] = { name = (N.peers[key] and N.peers[key].name) or s.name, s = s, circle = circle, fav = s.fav == true,
				here = s.zone == here, open = s.open, rank = prefRank(s) }
		end
	end
	table.sort(out, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		if a.here ~= b.here then return a.here end
		return tostring(a.name) < tostring(b.name)
	end)
	return out
end
-- Pass a customer we could not serve on to one seller, by hand. Their addon takes it only from its own circle and
-- favourites, and says so (K); without that word in a few seconds, we say it was not taken.
function N.ReferTo(seller, m)
	if not (seller and m and m.customer) then return false end
	if not N.Whisper(seller, "R", seller, m.customer, m.service, m.item or "") then return false end
	local e = remember("out", seller, m.customer, m.what)
	e.direct, m.to = true, seller
	ns.Print(L["Sent %s to %s, for %s."]:format(ns.ShortName(m.customer) or m.customer, ns.ShortName(seller) or seller, m.what))
	if C_Timer and C_Timer.After then
		C_Timer.After(8, function()
			if not e.taken then
				e.lost = true
				ns.Print(L["%s's addon did not take %s: they may not have you in their community or favourites, or cannot do it right now."]
					:format(ns.ShortName(seller) or seller, ns.ShortName(m.customer) or m.customer))
				ns.Signal("LEDGER_CHANGED")
			end
		end)
	end
	return true
end
local function ourReferral(dir, seller, customer, within)
	local sk, ck = ns.KeyOf(seller), ns.KeyOf(customer)
	for _, e in ipairs(N.Referrals()) do
		if wall() - (e.at or 0) > within then break end
		if e.dir == dir and ns.KeyOf(e.seller) == sk and ns.KeyOf(e.customer) == ck then return e end
	end
end
function handlers.K(sender, customer)
	local e = customer and ourReferral("out", sender, customer, 300)
	if e then e.taken, e.lost = true, nil ns.Signal("LEDGER_CHANGED") end
end
-- Thanks for a customer they sent us: once per referral.
function N.Thank(e)
	if not (e and e.dir == "in" and not e.thanked and e.seller and e.customer) then return false end
	local sent
	if e.served then sent = N.Whisper(e.seller, "T", e.customer, "1") else sent = N.Whisper(e.seller, "T", e.customer) end
	if not sent then return false end
	e.thanked = true
	local s = N.Seller(e.seller, true)
	if s then s.thanksOut = (s.thanksOut or 0) + 1 end
	ns.Signal("LEDGER_CHANGED")
	return true
end
function handlers.T(sender, customer, served)
	local e = customer and ourReferral("out", sender, customer, 2 * 86400)
	if not e or e.thankedBack then return end
	e.thankedBack, e.taken, e.lost = true, true, nil
	if served == "1" then e.served = true end
	local s = N.Seller(sender, true)
	if s then s.thanksIn = (s.thanksIn or 0) + 1 end
	N.Note("thanks", { who = sender, customer = customer, what = e.what, served = e.served })
	ns.Print(L[e.served and "%s served %s and thanked you." or "%s thanked you for sending %s."]
		:format(ns.ShortName(sender) or sender, ns.ShortName(customer) or customer))
end
-- A customer paid us. If a seller sent them, that customer was served, and the seller is thanked (unless that is
-- turned off on the Community tab); a thank-you already sent by hand is not sent again.
function N.Paid(key)
	if not key then return nil end
	for _, e in ipairs(N.Referrals()) do
		if wall() - (e.at or 0) > 6 * 3600 then break end
		if e.dir == "in" and ns.KeyOf(e.customer) == key then
			if e.served then return e end
			e.served = true
			if ns.db.netThank ~= false and not e.thanked then N.Thank(e) end
			ns.Signal("LEDGER_CHANGED")
			return e
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- What happened lately, for the Community tab: members joining and leaving, invitations, thanks. Customers passed
-- each way are the referrals themselves. ns.db.netFeed = { { kind, who, community, customer, what, served, me, at } }
N.FEED_MAX, N.FEED_FOR = 60, 14 * 86400
function N.Feed()
	local list = type(ns.db.netFeed) == "table" and ns.db.netFeed or {}
	ns.db.netFeed = list
	for i = #list, 1, -1 do
		if wall() - (list[i].at or 0) > N.FEED_FOR then table.remove(list, i) end
	end
	return list
end
function N.Note(kind, e)
	e = e or {}
	e.kind, e.at = kind, wall()
	local list = N.Feed()
	-- the same news twice in ten minutes (their word and their hello) is told once
	for _, o in ipairs(list) do
		if e.at - (o.at or 0) > 600 then break end
		if o.kind == kind and ns.KeyOf(o.who or "") == ns.KeyOf(e.who or "") and o.me == e.me and o.community == e.community
			and o.customer == e.customer then return o end
	end
	table.insert(list, 1, e)
	while #list > N.FEED_MAX do table.remove(list) end
	ns.Signal("LEDGER_CHANGED")
	return e
end
-- Both together, newest first: { kind = "out" | "in" | a feed kind, e = the entry, at }.
function N.Activity(max)
	local out = {}
	for _, e in ipairs(N.Referrals()) do out[#out + 1] = { kind = e.dir, e = e, at = e.at or 0 } end
	for _, e in ipairs(N.Feed()) do out[#out + 1] = { kind = e.kind, e = e, at = e.at or 0 } end
	table.sort(out, function(a, b) return a.at > b.at end)
	for i = #out, (max or 20) + 1, -1 do out[i] = nil end
	return out
end

-- ---------------------------------------------------------------------------------------------
-- Invitations. The community's name goes, in an addon whisper, to the one seller invited; their addon asks them.
-- Only kept for this session, half an hour; a blocked seller's are not heard.
N.invites, N.invited = {}, {}
-- Invite a seller to one of our communities (the first when not said).
function N.Invite(name, community)
	local i, e = findCircle(community or N.Circle() or "")
	name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if not i or name == "" or ns.IsMe(name) then return false end
	local key = ns.KeyOf(name)
	local sent = key and key .. "|" .. circleKey(e.name)
	if not key or (N.invited[sent] and now() - N.invited[sent] < 60) then return false end
	if not N.Whisper(name, "I", e.name) then return false end
	N.invited[sent], N.invited[key] = now(), now()
	N.Note("invited", { who = name, community = e.name })
	ns.Print(L["Invited %s to %s. If they use a BFF addon, it asks them."]:format(ns.ShortName(name) or name, e.name))
	return true
end
function handlers.I(sender, name)
	name = tostring(name or ""):gsub("[%^|%c]", ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 32)
	if name == "" or N.Blocked(sender) or findCircle(name) then return end
	local key = ns.KeyOf(sender)
	local old = N.invites[key]
	if old and now() - old.got < 120 then return end
	local inv = { from = sender, name = name, at = wall(), got = now() }
	N.invites[key] = inv
	N.Note("invite", { who = sender, community = name })
	ns.Print(L["%s invites you to the community %s: /bff, Community tab, to join."]:format(ns.ShortName(sender) or sender, name))
	ns.Signal("NET_INVITE", inv)
end
function N.Invites()
	local out = {}
	for key, inv in pairs(N.invites) do
		if wall() - inv.at > 1800 then N.invites[key] = nil else out[#out + 1] = inv end
	end
	table.sort(out, function(a, b) return a.at > b.at end)
	return out
end
-- The invitation still open for this community from this seller, if any.
function N.InviteFrom(who, community)
	local inv = N.invites[ns.KeyOf(who or "") or ""]
	if inv and wall() - inv.at <= 1800 and (not community or circleKey(inv.name) == circleKey(community)) then return inv end
end
-- Join the community of an invitation; with all our places taken, `leave` names the one to leave for it.
-- Returns true, or false and why ("full").
function N.AcceptInvite(inv, leave)
	if not (inv and inv.name) then return false end
	if findCircle(inv.name) then N.invites[ns.KeyOf(inv.from) or ""] = nil return true end
	if #circleList() >= N.MAX_CIRCLES then
		if not (leave and findCircle(leave)) then return false, "full" end
		N.LeaveCircle(leave)
	end
	N.invites[ns.KeyOf(inv.from) or ""] = nil
	return N.JoinCircle(inv.name)
end
function N.DeclineInvite(inv)
	if not inv then return end
	N.invites[ns.KeyOf(inv.from) or ""] = nil
	ns.Signal("LEDGER_CHANGED")
end

-- ---------------------------------------------------------------------------------------------
-- A community as the Community tab shows it.
-- Ourselves, as the others see us in their list.
function N.Me()
	return { name = UnitName and UnitName("player") or "?", me = true, class = myClass(), sells = N.Sells(), open = ns.db.open and true or false,
		zone = N.Zone(), helped = N.Helped(), kudos = N.Kudos(), tags = N.Tag(), statsAt = wall(), travel = N.Travels() or nil }
end
-- The members of one of our communities (the first when not said): ourselves first, then everyone whose addon said
-- its fingerprint (blocked ones aside). { { s = record, key, online, me } }
function N.Members(community)
	local out = {}
	local i, e = findCircle(community or N.Circle() or "")
	if not i then return out end
	out[1] = { s = N.Me(), online = true, me = true }
	for key, s in pairs(sellerList()) do
		if N.IsMember(s, e.name) and not s.block and not ns.IsMe(s.name) then out[#out + 1] = { key = key, s = s, online = N.Online(s, key) } end
	end
	return out
end
-- The list of communities: every one a seller heard from in the last N.LIST_DAYS lists, and ours. { { name, tag,
-- members, online, open (online with the shop open), services = { [id] = true }, who = { { s, online } }, rank
-- (ours: our place for it), listed (ours: in the list), travel (members who teleport to other cities) } }, the ones
-- we are not in first, the busiest first.
N.LIST_DAYS = 7
function N.Directory()
	local by, list = {}, {}
	local function add(name)
		local tag = N.TagOf(name)
		if not by[tag] then
			by[tag] = { name = name, tag = tag, members = 0, online = 0, open = 0, travel = 0, services = {}, who = {} }
			list[#list + 1] = by[tag]
		end
		return by[tag]
	end
	local since = wall() - N.LIST_DAYS * 86400
	for _, s in pairs(sellerList()) do
		if not s.block and type(s.lists) == "string" and (s.seen or 0) >= since and not ns.IsMe(s.name or "") then
			for name in s.lists:gmatch("[^,]+") do
				if hasTag(tagsOf(s), N.TagOf(name)) then add(name) end
			end
		end
	end
	for i, e in ipairs(circleList()) do
		local d = add(e.name)
		d.name, d.rank, d.listed = e.name, i, not e.hidden
	end
	local function member(d, s, online)
		d.members = d.members + 1
		if s.travel then d.travel = d.travel + 1 end
		if online then
			d.online = d.online + 1
			if s.open then d.open = d.open + 1 end
		end
		for id in tostring(s.sells or ""):gmatch("[^,]+") do d.services[id] = true end
		d.who[#d.who + 1] = { s = s, online = online }
	end
	for key, s in pairs(sellerList()) do
		local tags = tagsOf(s)
		if tags and not s.block and not ns.IsMe(s.name or "") then
			for tag in tags:gmatch("%x+") do
				if by[tag] then member(by[tag], s, N.Online(s, key)) end
			end
		end
	end
	for _, d in ipairs(list) do
		if d.rank then member(d, N.Me(), true) end
	end
	table.sort(list, function(a, b)
		if (a.rank ~= nil) ~= (b.rank ~= nil) then return b.rank ~= nil end
		if a.rank and b.rank then return a.rank < b.rank end
		if a.online ~= b.online then return a.online > b.online end
		if a.members ~= b.members then return a.members > b.members end
		return a.name:lower() < b.name:lower()
	end)
	return list
end
-- Customers a member passed on this week, by their last word (nothing heard for a week: none).
function N.HelpedBy(s)
	if type(s) ~= "table" then return 0 end
	if s.me then return s.helped or 0 end
	return (s.statsAt and wall() - s.statsAt < 7 * 86400) and (tonumber(s.helped) or 0) or 0
end
-- Community can describe other sellers' services even when this package cannot sell them.
-- Only registered modules participate in Sells, CanDo and the local shop.
function N.Catalogue()
	local list, by = {}, {}
	local function add(sv)
		if type(sv) == "table" and sv.id and not by[sv.id] then
			by[sv.id] = { id = sv.id, title = sv.title or sv.id, icon = sv.icon, gap = sv.gap ~= false }
			list[#list + 1] = by[sv.id]
		end
	end
	for _, id in ipairs(ns.moduleOrder or {}) do
		local m = ns.modules[id]
		local cat = m and m.catalogue
		if type(cat) == "function" then
			local ok, got = pcall(cat)
			cat = ok and got or nil
		end
		for _, sv in ipairs(type(cat) == "table" and cat or (m and m.services) or {}) do
			add(sv)
		end
	end
	if not ns.modules.mage then
		add({ id = "portal", title = L["Portals"], icon = "Interface\\Icons\\Spell_Arcane_PortalStormwind" })
		add({ id = "water", title = L["Water"], icon = "Interface\\Icons\\INV_Drink_18" })
		add({ id = "food", title = L["Food"], icon = "Interface\\Icons\\INV_Misc_Food_14" })
	end
	if not ns.modules.enchanting then
		add({ id = "enchant", title = L["Enchanting"], icon = "Interface\\Icons\\Trade_Engraving" })
	end
	if not ns.modules.professions then
		for _, sv in ipairs(ns.ProfessionCatalogue()) do add(sv) end
	end
	return list, by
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
	local s = N.Seller(sender, true)
	if s then s.name, s.seen = sender, wall() end
	pcall(handlers[parts[2]], sender, unpack(parts, 3))
end

ns.Listen("READY", function()
	local reg = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
	if reg then pcall(reg, N.PREFIX) end
	-- CHAT_MSG_ADDON goes through the common gate: an unreadable (secret) message never reaches us
	ns.On("CHAT_MSG_ADDON", N.Receive)
	ns.Listen("NEW_REQUEST", N.Heard)
	if C_Timer and C_Timer.After then
		-- after the game's own channels took their numbers: a channel joined too early becomes number 1
		C_Timer.After(20, function() N.Join() N.Hello() end)
		if C_Timer.NewTicker then C_Timer.NewTicker(300, function() N.Join() N.Tell() end) end
	end
end)
