-- The desk: every customer is a ticket that moves through stages, from a line in chat to served and paid. This
-- file decides what happens next; the modules say how their services are carried out.
local ADDON, ns = ...
-- Where.lua came with an update, and the game may read a new file only when it starts: until then nobody is checked.
ns.Where = ns.Where or setmetatable({ MayInvite = function() return true end }, { __index = function() return function() end end })
local L = ns.L
local Pr, G = ns.Pricing, ns.Group
local D = {}
ns.Desk = D

local q -- the queue (ns.queue)
local LEAD_LIFE, DONE_LIFE, INVITE_COOLDOWN, KICK_DELAY = 600, 300, 120, 45

local function now() return GetTime() end
local function changed() ns.Signal("DESK_CHANGED") end

-- How much the addon may do on its own: 1 show me only, 2 reply and invite, 3 also fill trades. A closed shop
-- only shows.
-- Away from keyboard: the addon keeps listing requests but does nothing on its own until you are back.
function D.Away()
	if not UnitIsAFK then return false end
	local ok, afk = pcall(UnitIsAFK, "player")
	return ok and afk and true or false
end
function D.Auto()
	if D.Away() then return 1 end
	if not ns.db.open then return 1 end
	return tonumber(ns.db.auto) or 2
end
local FREE = { mode = "free" }
-- The price of a service, for everyone or for one ticket: a customer you tagged "free of charge" pays nothing.
function D.Price(service, t)
	if t and ns.Customers.Tag(t.key, "free") then return FREE end
	return ns.db.prices[service] or { mode = "tips" }
end
function D.Sells(service) return ns.db.sell[service] ~= false end

local function moduleOf(line) return ns.modules[line.module] end
-- The price of one line: the service's price, unless its module has its own for this very item (an enchant with
-- its own fee) or the customer is tagged free.
local function priceOf(l, t)
	if t and ns.Customers.Tag(t.key, "free") then return FREE end
	-- the price quoted when they were accepted stays theirs, whatever changes in the price list afterwards
	if t and Pr.frozen then
		local ok, cfg = pcall(Pr.frozen, t, l)
		if ok and type(cfg) == "table" then return cfg end
	end
	local cfg
	local m = ns.modules[l.module]
	if m and m.priceOf then
		local ok, own = pcall(m.priceOf, l, t)
		if ok and type(own) == "table" then cfg = own end
	end
	if not cfg and Pr.override then
		local ok, own = pcall(Pr.override, l.service, l.item)
		if ok and type(own) == "table" then cfg = own end
	end
	cfg = cfg or D.Price(l.service, t)
	-- guildmates free, regulars at a discount: rules by tag
	if t and Pr.forCustomer then
		local ok, adjusted = pcall(Pr.forCustomer, cfg, t.key)
		if ok and type(adjusted) == "table" then cfg = adjusted end
	end
	return cfg
end
D.PriceOf = priceOf
local function servable(line) return line.state == "ready" end

-- Lines we can serve / those still to do.
function D.Open(t)
	local out = {}
	for _, l in ipairs(t.lines) do
		if servable(l) and not l.done then out[#out + 1] = l end
	end
	return out
end
local function blockedLines(t)
	local out = {}
	for _, l in ipairs(t.lines) do
		if not servable(l) and not l.done then out[#out + 1] = l end
	end
	return out
end

-- What must be paid for the ticket (never tips), and what is still open.
function D.Required(t)
	local total = 0
	for _, l in ipairs(t.lines) do
		if servable(l) or l.done then total = total + Pr.required(priceOf(l, t), l.qty or 1) end
	end
	return total + (t.extra or 0) -- extra: a second cast after they missed the first, when you charge for that
end
function D.Owes(t) return math.max(0, D.Required(t) - (t.paid or 0)) end

local function describeLines(lines, lang)
	local parts = {}
	for _, l in ipairs(lines) do
		local m = moduleOf(l)
		parts[#parts + 1] = (m and m.describe and m.describe(l, lang)) or l.service
	end
	return table.concat(parts, lang == "fr" and " et " or " and ")
end
D.Describe = describeLines
-- The same for a message to the customer: a module may say it another way there (describeChat: the enchant as a
-- chat link they can click, where our own windows show plain words).
local function describeChat(lines, lang)
	local parts = {}
	for _, l in ipairs(lines) do
		local m = moduleOf(l)
		local ok, text = pcall(function() return m and m.describeChat and m.describeChat(l, lang) end)
		parts[#parts + 1] = (ok and type(text) == "string" and text ~= "" and text) or describeLines({ l }, lang)
	end
	return table.concat(parts, lang == "fr" and " et " or " and ")
end
D.DescribeChat = describeChat

-- The price of the ticket as we say it: one phrase for one kind of service, a short list otherwise.
function D.Quote(t, lang, lines)
	lines = lines or D.Open(t)
	local items, seen, phrases = {}, {}, {}
	for _, l in ipairs(lines) do
		local cfg = priceOf(l, t)
		local phrase = Pr.phrase(cfg, lang, l.qty or 1, nil, l.service)
		if not seen[phrase] then
			seen[phrase] = true
			phrases[#phrases + 1] = phrase
		end
		items[#items + 1] = { cfg = cfg, qty = l.qty or 1, label = describeLines({ l }, lang) }
	end
	if #phrases <= 1 then return phrases[1] or "" end
	local _, text = Pr.quote(items, lang)
	return text
end

-- Everything on sale with prices, for the advert and the price answer: asked from the modules.
-- `only` = a module id: the offer of that module alone (an advert about portals only).
function D.Offer(lang, only)
	local parts = {}
	for _, m in ipairs(ns.ActiveModules()) do
		if m.offer and (not only or m.id == only or (type(only) == "table" and only[m.id])) then
			local ok, s = pcall(m.offer, lang)
			if ok and s and s ~= "" then parts[#parts + 1] = s end
		end
	end
	return table.concat(parts, "; ")
end

-- What we promise them: what they surely asked for. Our guesses stay on the order with a "?", and are not named.
local function surely(t)
	local open, out = D.Open(t), {}
	for _, l in ipairs(open) do if l.item ~= nil and not l.guess then out[#out + 1] = l end end
	return #out > 0 and out or open, #out > 0
end
local function tokens(t, lang, extra)
	local lines = surely(t)
	local v = { name = t.short, service = describeChat(lines, lang), price = D.Quote(t, lang, lines) }
	for _, m in ipairs(ns.ActiveModules()) do
		if m.tokens then
			local ok, more = pcall(m.tokens, lang, t)
			if ok and type(more) == "table" then
				for k, x in pairs(more) do v[k] = x end
			end
		end
	end
	for k, x in pairs(extra or {}) do v[k] = x end
	return v
end

-- Whispers a template to the ticket's player, once per key unless `again`. Nothing is sent when the addon may
-- only show (level 1), unless `forced` (the user clicked a button).
-- Being quiet is the rule. A customer gets ONE whisper from us per visit (the invite, or the one answer that
-- replaces it). Everything after that is said in party chat, where it reads like a person talking, and only when
-- they are in the group: otherwise it is not said at all.
-- How many other customers (with an order) are in the group besides t.
local function customersInGroup(t)
	local n = 0
	for _, x in ipairs(q.tickets) do
		if x ~= t and x.key ~= t.key and x.stage ~= "lead" and G.UnitFor(x.key) then n = n + 1 end
	end
	return n
end
D.CustomersInGroup = customersInGroup
-- The invitation, with how to get the list of materials at its end when they are to bring them (Mats.lua, M.Hint).
-- Left out when the line would no longer fit in one message: two whispers for it is one too many.
local function withHint(t, key, text)
	if key ~= "invite" and key ~= "invitePartial" then return text end
	local ok, hint = pcall(function() return ns.Mats and ns.Mats.Hint and ns.Mats.Hint(t, t.lang) end)
	if not ok or not hint or text == "" then return text end
	local long = text .. " - " .. hint
	return #long <= 255 and long or text
end
local IN_PARTY = { wrongCity = true, thanks = true, payFirst = true, whereTo = true, invite = true, whatEnchant = true, whatPiece = true, invitePartial = true, whatCraft = true, whatGuess = true }
-- Said in answer to what they just whispered us ("which enchant do you need?" - "demonslaying"): that is no second
-- approach, so the one whisper per visit does not hold it back. One answer to one message of theirs.
local REPLY = { whatPiece = true, whatGuess = true, cannot = true, cannotClosest = true, cannotClosestMany = true }
local SILENT = { trade = true, pay = true } -- the trade window opening says it already
local lastParty = {}
function D.Tell(t, key, extra, forced, again)
	if not forced and D.Auto() < 2 then return end
	if SILENT[key] then return end
	t.told = t.told or {}
	if t.told[key] and not again then return end
	-- a returning customer who always wants the same thing may be greeted with it ("Anna, Stormwind again?"), if
	-- you switched that on
	local say = key
	-- passed on by another seller (Core/Net.lua): they did not ask us, so the whisper says who told us
	if key == "invite" and t.referredBy then
		say = "inviteReferred"
		extra = extra or {}
		extra.seller = t.referredBy
	elseif key == "invite" and ns.db.msgOn.inviteUsual and ns.Customers.UsualFor then
		local ok, usual = pcall(ns.Customers.UsualFor, t, t.lang)
		if ok and usual then
			say = "inviteUsual"
			extra = extra or {}
			extra.usual = usual
		end
	end
	-- someone already in the group (they invited us, or never left) is answered in party chat, never whispered
	local inGroup = G.UnitFor(t.key) ~= nil
	if inGroup and IN_PARTY[key] then
		if ns.db.msgOff[key .. "Party"] then return end
		-- never the same line twice in a row to one customer. Another customer gets theirs all the same, with
		-- their name in front ("Bob: thank you!") when someone else is in the group or just heard the same words:
		-- they know it is for them, and the conversation windows file it under them.
		local last = lastParty[key]
		if last and last.who == t.key and now() - last.at < 20 then return end
		local named = (last ~= nil and last.who ~= t.key and now() - last.at < 20) or customersInGroup(t) > 0
		lastParty[key] = { who = t.key, at = now() }
		t.told[key] = true
		local text = ns.Fill(ns.Msg(say .. "Party", t.lang), tokens(t, t.lang, extra))
		local short = t.short or ns.FirstName(t.name) or ""
		if named and short ~= "" and not text:lower():find(short:lower(), 1, true) then text = short .. ": " .. text end
		text = withHint(t, key, text)
		if key == "thanks" then text = ns.Sign("thanksParty", text, t, t.lang) end
		if key == "thanks" and C_Timer and C_Timer.After then
			-- a person takes a moment to type it: an instant "thank you!" reads like a machine
			C_Timer.After(1.3 + math.random() * 0.6, function() ns.GroupSay(text, t.name) end)
		else
			ns.GroupSay(text, t.name)
		end
		return
	end
	if key == "thanks" or key == "payFirst" or key == "wrongCity" then return end
	if inGroup or ns.db.msgOff[key] then return end
	if t.whispered and not forced and not (REPLY[key] and t.wrote) then return end
	t.whispered, t.wrote = true, nil
	t.told[key] = true
	if not forced and key ~= "farAway" then
		-- remembered past this order: someone we whispered who never came is not whispered again at once
		D.contacted = D.contacted or {}
		D.contacted[t.key], t.contactAt = now(), now()
	end
	ns.Whisper(t.name, ns.Sign(say, withHint(t, key, ns.Fill(ns.Msg(say, t.lang), tokens(t, t.lang, extra))), t, t.lang))
end

-- ---------------------------------------------------------------------------------------------
-- Stages

-- Judges every line again (a rune was used, a spell was learned, they named a city).
local function rejudge(t)
	for _, l in ipairs(t.lines) do
		local m = moduleOf(l)
		if m and m.verdict and not l.done then
			local ok, state, unlock = pcall(m.verdict, l)
			l.state, l.unlock = ok and state or "unknown", ok and unlock or nil
		end
	end
end

-- A line that still needs something from the customer before it can be served (a portal with no city).
local function needsAnswer(t)
	for _, l in ipairs(D.Open(t)) do
		local m = moduleOf(l)
		local ask = m and m.needsAnswer and m.needsAnswer(l)
		if ask then return l, type(ask) == "string" and ask or "whereTo" end
	end
	return nil
end

-- Must they pay before they are served?
local function payFirst(t)
	if D.Owes(t) <= 0 then return false end
	if ns.Customers.Tag(t.key, "payFirst") then return true end
	for _, l in ipairs(D.Open(t)) do
		if D.Price(l.service).first then return true end
	end
	return false
end

local function effortOf(t)
	local total = 0
	for _, l in ipairs(D.Open(t)) do
		local m = moduleOf(l)
		total = total + ((m and m.effort and m.effort(l)) or 30)
	end
	return total
end

local function countVisit(t)
	if t.counted then return end
	local services, any = {}, false
	for _, l in ipairs(t.lines) do
		if l.done then
			services[l.service] = (services[l.service] or 0) + (l.qty or 1)
			any = true
		end
	end
	if not any then return end
	t.counted = true
	ns.Customers.Visit(t.key, t.short, services)
end

local function finish(t)
	if t.stage == "done" then return end
	countVisit(t)
	q:setStage(t, "done", now())
	t.doneAt = now()
	if t.unit then t.kickAt = now() end -- served while in the group: may be removed once the delay has passed
end

-- Sets the stage a ticket should be in from what we know now.
-- Something cast once that stays up for a while and serves whoever walks in (a portal: one minute).
--   D.standing = { service = , item = , until_ = time it closes }
-- A customer who joins while it is still open is covered by it: no second cast is asked for. When it closes, anyone
-- it covered who is still standing next to us did not take it: their line opens again (they are not charged twice,
-- what they paid stays on their order) and the bar asks for the cast again.
local function standing()
	local s = D.standing
	if s and now() < s.until_ then return s end
	return nil
end
local function cover(t)
	local s = standing()
	if not s or not t.unit then return end
	for _, l in ipairs(t.lines) do
		if not l.done and l.state == "ready" and l.service == s.service and l.item == s.item then
			l.done, l.openUntil = true, s.until_
		end
	end
end
local function stillHere(t)
	local unit = G.UnitFor(t.key)
	if not unit then return false end -- left the group: gone
	if UnitIsVisible then
		local ok, visible = pcall(UnitIsVisible, unit)
		if ok then return visible and true or false end
	end
	return false -- cannot tell: assume they took it, never nag
end
-- Called from the sweep: reopens the lines of those who missed what just closed. Returns true when any did.
function D.CheckStanding()
	local n, any = now(), false
	for _, t in ipairs(q.tickets) do
		local missed
		for _, l in ipairs(t.lines) do
			if l.openUntil and n >= l.openUntil then
				l.openUntil = nil
				if l.done and stillHere(t) then
					l.done, l.missed = nil, true
					missed = l
				end
			end
		end
		if missed then
			any = true
			local m = moduleOf(missed)
			local what = (m and m.describe and m.describe(missed, ns.Lang())) or missed.service
			if ns.db.missCharge then
				local again = Pr.required(priceOf(missed, t), 1)
				t.extra = (t.extra or 0) + again
				ns.Print(L["%s did not take %s before it closed: it is back on your list, and %s was added to what they owe."]:format(t.short, what, ns.Coins(again)))
			else
				ns.Print(L["%s did not take %s before it closed: it is back on your list. They are not charged again."]:format(t.short, what))
			end
			if ns.Log then ns.Log("cast", t.short .. ": missed " .. what) end
			t.kickAt, t.doneAt = nil, nil
			if t.stage == "done" then q:setStage(t, "ready", n) end
			D.Restage(t)
		end
	end
	if D.standing and n >= D.standing.until_ then D.standing = nil end
	return any
end

function D.Restage(t)
	t.tags = ns.Customers.Tags(t.key)
	if t.stage == "lead" or t.stage == "done" then return end
	-- materials they gave us before we knew what for: whatever is on the order now may take them (Mats.lua)
	if t.matsLoose and ns.Mats then pcall(ns.Mats.Claim, t) end
	rejudge(t)
	t.unit = G.UnitFor(t.key)
	cover(t)
	t.effort = effortOf(t)
	-- opt-in: tell someone who joined behind others where they stand, once
	if t.unit and not t.posSaid and ns.db.msgOn.positionParty and D.Auto() >= 2 then
		t.posSaid = true
		local pos = q:position(t, now())
		if pos and pos > 1 then ns.GroupSay(ns.Fill(ns.Msg("positionParty", t.lang), { name = t.short, pos = pos }), t.name) end
	end
	local open = D.Open(t)
	if #open == 0 then
		if #blockedLines(t) == 0 and #t.lines > 0 then
			if D.Owes(t) > 0 and t.unit then q:setStage(t, "payment", now()) else finish(t) end
		elseif t.unit then
			q:setStage(t, "waiting", now()) -- in the group with nothing we can do yet: they still have to say what
		else
			q:setStage(t, "coming", now())
		end
		return
	end
	if not t.unit then
		q:setStage(t, "coming", now())
		return
	end
	-- in the group, but in another city (Where.lua): nothing can be done for them before they are here
	if t.far then
		q:setStage(t, "waiting", now())
		t.waitingFor = "place"
		return
	end
	-- invited without a whisper: now that they are here, the price is said once in party chat
	if t.accepted and not t.whispered and not needsAnswer(t) then D.Tell(t, "invite") end
	if needsAnswer(t) then
		q:setStage(t, "waiting", now())
		t.waitingFor = "answer"
		D.Tell(t, select(2, needsAnswer(t)))
	elseif payFirst(t) then
		q:setStage(t, "waiting", now())
		t.waitingFor = "payment"
		D.Tell(t, "payFirst")
	else
		t.waitingFor = nil
		q:setStage(t, "ready", now())
	end
end

-- Called when something about a ticket was carried out: moves it on.
function D.Advance(t)
	if t.stage == "lead" then return end
	D.Restage(t)
	changed()
end

-- ---------------------------------------------------------------------------------------------
-- From chat to ticket

-- A follow-up message updates the open line: the new item and amount, and whatever else the module put on it
-- ("my mats", the slot, a guess mark that no longer holds).
local function take(old, new)
	old.item = new.item or old.item
	old.qty = new.qty or old.qty
	if new.item then
		old.guess, old.slot, old.amount, old.vague, old.linked, old.wish = new.guess, new.slot, new.amount, new.vague,
			new.linked, new.wish
		old.half, old.unread, old.called = nil, nil, new.called
	elseif old.item == nil and new.half then
		old.half, old.unread = new.half, nil -- "LF enchanter", then "superior stamina": only the piece is missing now
	end
	old.mats = new.mats or old.mats
end

local serviceDef -- defined with the approach rules below
-- "superior stamina" (which piece?), then "and crusader": a second order, not the answer.
local function another(old, new)
	local m = old.half and new.item and moduleOf(old)
	return m and m.answersHalf ~= nil and not m.answersHalf(old.half, new) or false
end
local function merge(t, req)
	-- "sw" and then "actually IF": one new wish for a service replaces the one still open, it is not a second order.
	-- Not so for a service people order several of (many = true: enchants, crafted items): "crusader" and then
	-- "boots speed too" are two orders. There a new wish replaces only our guess for the same slot.
	local asked, openOld = {}, {}
	-- A cart can contain several casts of the same enchant. Match each existing line at most once.
	local used = req.cart and {}
	for _, new in ipairs(req.lines) do asked[new.service] = (asked[new.service] or 0) + 1 end
	for _, old in ipairs(t.lines) do
		if not old.done then openOld[old.service] = (openOld[old.service] or 0) + 1 end
	end
	for _, new in ipairs(req.lines) do
		local found
		if asked[new.service] == 1 and openOld[new.service] == 1 then
			for _, old in ipairs(t.lines) do
				if old.service == new.service and not old.done then found = old break end
			end
			local def = found and serviceDef(found)
			-- the module may know the new wish is the old one said better ("+65 sp", then "+65 sp on 2h")
			local m = found and moduleOf(found)
			local ok, refines = false, false
			if m and m.refines then ok, refines = pcall(m.refines, found, new) end
			if def and def.many and found.item and new.item and found.item ~= new.item
				and not (ok and refines) and not (found.guess and found.slot ~= nil and found.slot == new.slot) then
				found = nil
			end
			if found and another(found, new) then found = nil end
		end
		if found then
			take(found, new)
			found = true
		end
		if not found then
		for _, old in ipairs(t.lines) do
			if old.service == new.service and not old.done and not (used and used[old]) then
				if (old.item == nil or old.item == new.item or new.item == nil) and not another(old, new) then found = old break end
			end
		end
		if found and found ~= true then
			take(found, new)
			if used then used[found] = true end
		elseif not found then
			t.lines[#t.lines + 1] = new
			if used then used[new] = true end
		end
		end
	end
	t.level = req.level or t.level
	t.lang = req.lang == "fr" and "fr" or t.lang
	rejudge(t)
end

local function invite(t, forced)
	if t.unit then return true end
	if t.invitedAt and now() - t.invitedAt < INVITE_COOLDOWN and not forced then return true end
	-- in a group someone else leads, the invite goes to the leader as a suggestion: by a click, and on our own unless
	-- that is switched off (db.suggest)
	local ok, why = G.Invite(t.name, forced or "auto")
	if ok then
		t.invitedAt, t.wantInvite, t.otherGroup = now(), nil, nil
		t.suggested = why == "suggested" or nil
		-- for the Market panel: what becomes of our invitations (ns.Demand.Invited / Answered)
		if why ~= "suggested" and ns.Demand and ns.Demand.Invited then
			t.invSent = { instant = not forced and now() - (t.seen or 0) < 1 }
			ns.Demand.Invited(t.invSent.instant)
		end
		if why == "suggested" then ns.Print(L["Asked the group leader to invite %s."]:format(t.short or t.name)) end
		return true
	end
	if why == "full" then
		t.wantInvite = true
		D.Tell(t, "full", nil, forced)
	end
	return false
end

-- "sorry, can't do it": when a module has something near what they asked ("the closest I have is +8 int"), that
-- is offered in the same one whisper, and a yes from them turns it into their order (D.TakeSuggestion).
-- Answered "can't do" on our own: no conversation window for it (t.quiet) until they write again (Radar).
local SUGGEST_FOR = 900 -- seconds a "yes" still answers the offer
-- lines: everything they asked for that we cannot do (several linked enchants: all of them are named).
local function sayCannot(t, lines, forced)
	if type(lines) == "table" and lines.service then lines = { lines } end
	if type(lines) ~= "table" or #lines == 0 then return end
	if not forced then
		-- each thing is refused once; three refusals are enough for one visit
		t.refused = t.refused or { n = 0 }
		local new = {}
		for _, b in ipairs(lines) do
			local what = tostring(b.service) .. ":" .. tostring(b.item)
			if not t.refused[what] then t.refused[what] = true new[#new + 1] = b end
		end
		if #new == 0 or t.refused.n >= 3 then return end
		t.refused.n = t.refused.n + 1
		lines = new
		t.quiet = true
	end
	local service = describeLines(lines, t.lang)
	local offers, texts = {}, {}
	for _, b in ipairs(lines) do
		local m = b.module and ns.modules[b.module]
		if m and m.closest and b.state == "unknown" then
			local ok, near = pcall(m.closest, b, t.lang)
			if ok and type(near) == "table" and near.key then
				offers[#offers + 1] = { line = b, key = near.key }
				texts[#texts + 1] = near.text
			end
		end
	end
	local key = #offers > 1 and "cannotClosestMany" or "cannotClosest"
	if #offers > 0 and not ns.db.msgOff[key] then
		t.suggest = { list = offers, at = now() }
		D.Tell(t, key, { service = service, other = table.concat(texts, ", ") }, forced, true)
		return
	end
	D.Tell(t, "cannot", { service = service, reason = ns.Reason(lines[1].state, lines[1].unlock, t.lang) }, forced, true)
end

-- Take the customer on: invite them and say what they get and what it costs. forced = the user clicked.
function D.Accept(t, forced)
	local how = D.Approach(t) -- read before they count as accepted
	t.accepted = true
	t.unit = G.UnitFor(t.key)
	local open = D.Open(t)
	-- the invitation before everything else: whoever invites first has the customer
	if not t.unit and (#t.lines == 0 or #open > 0 or forced) then invite(t, forced) end
	ns.Signal("CUSTOMER_ACCEPTED", t)
	if Pr.freeze then pcall(Pr.freeze, t) end
	ns.Customers.Contact(t.key, t.short)
	t.acceptedAt = t.acceptedAt or now()
	if t.stage == "lead" then q:setStage(t, "coming", now()) end
	if t.unit then t.joined = t.joined or now() end -- already with us: they invited us, or never left
	if t.unit and D.contacted then D.contacted[t.key] = nil end
	if #t.lines == 0 then
		D.Tell(t, "what", { offer = D.Offer(t.lang) }, forced)
	elseif #open == 0 then
		sayCannot(t, blockedLines(t), forced)
	elseif needsAnswer(t) then
		-- "invite only": no whisper; once they are in the group the question is asked there
		if forced or how ~= "invite" then D.Tell(t, select(2, needsAnswer(t)), nil, forced) end
	elseif not forced and D.GuessHow(t) then
		D.AskGuess(t, not t.unit)
	elseif (how == "invite" or t.suggested) and not forced then
		-- (the same when the leader was asked: "inviting you" is not ours to promise)
		-- invited without a whisper: the price is said in party chat once they join (Restage)
	else
		-- several things asked, only some possible: the one whisper says which ("I can do the bracer, not the cloak")
		local extra
		for _, m in ipairs(ns.ActiveModules()) do
			if m.partial then
				local ok, text = pcall(m.partial, t, t.lang)
				if ok and text then extra = { partial = text } end
			end
		end
		D.Tell(t, extra and "invitePartial" or "invite", extra, forced)
	end
	D.Restage(t)
	changed()
end

-- A customer we took who is not in our group and has no invitation waiting: they were in another group when we
-- invited, the invitation ran out, or they left. The Desk row and their window then offer "Invite" in place of
-- "Serve next". (An invitation sent a moment ago is still waiting: no button for it.)
function D.NotInGroup(t)
	if t == nil or t.stage == "lead" or t.stage == "done" or G.UnitFor(t.key) ~= nil then return false end
	return t.otherGroup ~= nil or now() - (t.invitedAt or -100000) >= INVITE_COOLDOWN
end
-- Invited again by a click. Nothing is whispered: they already had their one whisper.
function D.Reinvite(t)
	if not D.NotInGroup(t) then return false end
	t.otherGroup = nil
	local ok = invite(t, true)
	if ok and ns.Log then ns.Log("invite", L["Invited %s again"]:format(t.short or t.name)) end
	changed()
	return ok
end
-- "Anna is already in a group.": the order stays, marked, until they come or are invited again.
function D.InOtherGroup(name)
	local t = q:find(ns.KeyOf(name))
	if not t or t.stage == "done" or G.UnitFor(t.key) then return end
	if t.invSent and ns.Demand and ns.Demand.Answered then ns.Demand.Answered("other", t.invSent.instant) end
	if ns.Log then ns.Log("invite", L["%s is already in a group"]:format(t.short or name)) end
	t.invSent = nil
	t.otherGroup, t.invitedAt = now(), nil -- that invitation never reached them: the next one is no repeat
	changed()
end

-- Add a line to a player's order by hand (the enchant picker in the conversation window). Makes the order if
-- they have none; never invites or whispers on its own.
function D.AddLine(name, line)
	local key = ns.KeyOf(name)
	local t = q:find(key)
	if t and t.stage == "done" then q:remove(t) t = nil end
	if not t then
		t = q:add({ key = key, name = name, short = ns.FirstName(name), lines = {}, lang = ns.Lang(), source = "manual",
			text = "", at = date and date("%H:%M") or "", seen = now(), paid = 0 }, now())
		ns.Customers.Contact(key, t.short)
	end
	-- an "enchant, not said which" line is what the pick answers
	local filled
	for _, old in ipairs(t.lines) do
		if not old.done and old.service == line.service and old.item == nil then
			for k, v in pairs(line) do old[k] = v end
			filled = true
			break
		end
	end
	if not filled then t.lines[#t.lines + 1] = line end
	rejudge(t)
	if t.stage ~= "lead" then D.Restage(t) end
	changed()
	return t
end
function D.RemoveLine(t, line)
	for i, l in ipairs(t.lines) do
		if l == line then table.remove(t.lines, i) break end
	end
	if ns.Mats then pcall(ns.Mats.Release, t) end
	rejudge(t)
	if t.stage ~= "lead" then D.Restage(t) end
	changed()
end


-- Someone standing in our group is taken on without a word: no invitation to send, and they know us already.
local function takeHere(t)
	if G.UnitFor(t.key) == nil then return end
	if t.stage == "lead" then
		t.accepted, t.whispered, t.weak = true, true, nil
		t.told = t.told or {}
		t.told.invite = true
		if Pr.freeze then pcall(Pr.freeze, t) end
		t.acceptedAt = t.acceptedAt or now()
		q:setStage(t, "coming", now())
		ns.Signal("CUSTOMER_ACCEPTED", t)
	end
	t.unit = G.UnitFor(t.key)
	t.joined = t.joined or now()
	if t.invSent and ns.Demand and ns.Demand.Answered then ns.Demand.Answered("joined", t.invSent.instant) end
	t.invSent = nil
end
-- What the seller puts on an order by hand ("+ Enchant" in the conversation window), or what the materials a customer
-- handed over are for (Mats.lua): on the order and, when the customer is in the group, among the things to do next.
-- later = true: the caller moves the ticket on itself (a trade that is still being booked).
function D.Pick(name, line, later)
	local t = D.AddLine(name, line)
	takeHere(t)
	if not later and t.stage ~= "lead" then D.Restage(t) end
	changed()
	return t
end
-- An order with nothing on it yet, for a customer in the group who is here for something we still have to ask.
function D.Reopen(name)
	local key = ns.KeyOf(name)
	local t = key and q:find(key)
	if not t and key then
		t = q:add({ key = key, name = name, short = ns.FirstName(name), lines = {}, lang = ns.Lang(), source = "manual",
			text = "", at = date and date("%H:%M") or "", seen = now(), paid = 0 }, now())
	end
	if t then
		takeHere(t)
		if t.stage ~= "lead" then D.Restage(t) end
		changed()
	end
	return t
end
-- The addon's guess at what they mean ("Fiery weapon ?"): yes, that is it / no, it is not.
function D.ApproveLine(t, line)
	if not (t and line) then return end
	line.guess = nil
	local sure = true
	for _, l in ipairs(t.lines) do if l.guess and not l.done then sure = false end end
	if sure then t.weak = nil end
	takeHere(t) -- asking from inside the group: approved is taken on
	rejudge(t)
	if t.stage ~= "lead" then D.Restage(t) end
	changed()
end
function D.RejectLine(t, line)
	if not (t and line) then return end
	D.RemoveLine(t, line)
	-- they were only asking, and this was all we had understood: nothing is left of the request
	if t.stage == "lead" and #t.lines == 0 then D.Dismiss(t) end
end

-- said: they took it back themselves ("nvm, got one"): their window stays a moment, so you can read that
function D.Dismiss(t, said)
	if ns.Log and t and t.short then ns.Log("invite", L["Dismissed %s"]:format(t.short)) end
	q:remove(t)
	if t and not said then ns.Signal("CUSTOMER_DISMISSED", t) end
	changed()
end

function D.Ignore(t)
	ns.Customers.Block(t.key, t.short, true)
	D.Dismiss(t)
end

function D.ServeNext(t)
	if t.stage == "lead" then D.Accept(t, true) end
	q:pin(t)
	changed()
end
function D.Hold(t)
	if ns.Log and t and t.short then ns.Log("invite", (t.held and L["Resumed %s"] or L["Put %s on hold"]):format(t.short)) end
	q:hold(t, not t.held)
	changed()
end
-- dir -1 up, 1 down in the serving order.
function D.Move(t, dir)
	local list = q:ordered(now())
	for i, x in ipairs(list) do
		if x == t then q:move(t, i + dir, now()) break end
	end
	t.posSaid = nil -- their place changed: the optional "you're number N" line may be said again
	D.Restage(t)
	changed()
end
-- Drag and drop: t takes the place of `other` in the serving order.
function D.MoveTo(t, other)
	if t == other then return end
	for i, x in ipairs(q:ordered(now())) do
		if x == other then q:move(t, i, now()) break end
	end
	t.posSaid = nil
	D.Restage(t)
	changed()
end

-- May the addon invite and whisper on its own for this order? Not for a weak reading of the message, and not
-- for lines their module marked as "list it, do not act" (an enchant wanted in another town, a non-starred enchant
-- when only starred ones are invited).
-- What we do on our own for a request heard in public chat is the user's choice, one per service (Settings,
-- What I sell): "both" (invite and whisper, the default), "whisper", "invite" or "nothing" (only list it).
--   * A service asked for without saying which one ("LF enchanter", "LF mage for a portal", "any alchemist?";
--     the service says unclear = true): the choice is for those requests only. One that names what they want
--     is invited and whispered as always. "whisper" asks which one, and naming it gets them invited.
--   * A service that is always clear (water, food): the choice is for every public request for it. There is no
--     "whisper": nothing would be left to answer.
-- Never for a whisper to us, nor for a customer we already took on.
D.APPROACH = { "both", "whisper", "invite", "nothing" }
function D.ApproachOf(id) return (ns.db.approach and ns.db.approach[id]) or "both" end
function D.SetApproach(id, how)
	ns.db.approach = ns.db.approach or {}
	ns.db.approach[id] = how ~= "both" and how or nil
	changed()
end
function serviceDef(l)
	local m = moduleOf(l)
	for _, s in ipairs(m and m.services or {}) do
		if s.id == l.service then return s, m end
	end
	return nil, m
end
-- Our guess at which one they mean is all there is ("+6 stats chest", the nearest we have is +4): the user's choice
-- as well, per service. "whisper" (the default) asks "is that the one you need?", and a yes gets them invited
-- (D.TakeSuggestion); "both" invites and asks; "nothing" only lists it.
function D.GuessOf(id) return (ns.db.guess and ns.db.guess[id]) or "whisper" end
function D.SetGuess(id, how)
	ns.db.guess = ns.db.guess or {}
	ns.db.guess[id] = how ~= "whisper" and how or nil
	changed()
end
-- The "?" of a request: true for a line we may have misread, "guess" when only which one is in doubt.
function D.WeakOf(req)
	if req.confidence ~= "weak" then return nil end
	return req.guessOnly and "guess" or true
end
-- What to do about a request that rests on a guess alone; nil when it does not.
function D.GuessHow(t, open)
	if t.weak and t.weak ~= "guess" then return nil end
	local guess
	for _, l in ipairs(open or D.Open(t)) do
		if l.item ~= nil then
			if not l.guess then return nil end
			guess = guess or l
		end
	end
	if guess then
		if guess.doubt and not t.direct then return "nothing" end
		return D.GuessOf(guess.service)
	end
	return nil
end
-- "is that the one you need?" Once per thing, twice a visit at most. A yes turns it into their order.
function D.AskGuess(t, inviting)
	t.asked = t.asked or { n = 0 }
	local list, new = {}, false
	for _, l in ipairs(D.Open(t)) do
		if l.guess and l.item ~= nil then
			list[#list + 1] = { line = l, key = l.item }
			new = new or not t.asked[l.item]
		end
	end
	if not new or t.asked.n >= 2 then return end
	for _, o in ipairs(list) do t.asked[o.key] = true end
	t.asked.n = t.asked.n + 1
	t.suggest = { list = list, at = now() }
	D.Tell(t, inviting and "inviteGuess" or "whatGuess", nil, nil, true)
end
local RANK = { nothing = 3, whisper = 2, invite = 1 }
local function approachFor(t, open, guessed)
	if t.accepted then return nil end
	local worst
	-- they named a thing we could not read ("LF enchanter mongoose") and nothing else we have: it may be one we do not
	-- have, so they are asked, not invited. Also when they whisper us.
	local unread = #open > 0
	for _, l in ipairs(open) do 
		-- (the same for "superior stamina" when we have it for some pieces only)
		unread = unread and l.item == nil and (l.unread ~= nil or (l.half ~= nil and not l.half.all))
	end
	if unread and D.ApproachOf(open[1].service) ~= "nothing" then return "whisper" end
	if guessed then return guessed ~= "both" and guessed or nil end
	if t.direct or not ns.db.approach then return nil end
	-- one thing they named that we have is enough to invite: what they did not say is asked in the group
	local named = {}
	for _, l in ipairs(open) do if l.item ~= nil and not l.guess then named[l.service] = true end end
	for _, l in ipairs(open) do
		local how = D.ApproachOf(l.service)
		if how ~= "both" then
			local s, m = serviceDef(l)
			local applies = true
			if s and s.unclear then
				local ok, ask = pcall(function() return m.needsAnswer and m.needsAnswer(l) end)
				applies = ok and ask and not named[l.service] and true or false
			elseif how == "whisper" then
				applies = false
			end
			if applies and (not worst or RANK[how] > RANK[worst]) then worst = how end
		end
	end
	return worst
end
local function approach(t)
	local open = D.Open(t)
	return approachFor(t, open, D.GuessHow(t, open))
end
D.Approach = approach
-- They declined our invitation, or we whispered them and they never came: we do nothing on our own for them
-- for a while (two minutes unless the user set another time; 0 = no pause), unless they whisper us.
--   ns.db.declineQuiet: seconds after a declined invitation
--   ns.db.whisperQuiet: seconds after our whisper, for a NEW request of theirs (their order of the moment is
--   never held back by its own whisper, and someone who joined the group is a customer, not a stranger)
function D.DeclineQuiet() return tonumber(ns.db.declineQuiet) or 120 end
function D.WhisperQuiet() return tonumber(ns.db.whisperQuiet) or 120 end
D.declined, D.contacted = {}, D.contacted or {}
function D.Declined(name)
	local key = ns.KeyOf(name)
	if not key then return end
	D.declined[key] = now()
	local t = q:find(key)
	if t and t.invSent and ns.Demand and ns.Demand.Answered then ns.Demand.Answered("declined", t.invSent.instant) end
	if t then t.invitedAt, t.invSent = nil, nil end -- answered: the next one is no repeat
	if t and not G.UnitFor(key) and (t.stage == "coming" or t.stage == "lead") then
		-- back to a request that is only listed; you can still invite them yourself
		t.accepted, t.wantInvite = nil, nil
		q:setStage(t, "lead", now())
		if ns.Log then ns.Log("invite", L["%s declined the invitation"]:format(t.short or name)) end
		changed()
	end
end

-- Somebody who was in our group and left is left alone: no invitation and no whisper for what they had already asked
-- for, whether we could not do it or they changed their mind. Asking for something else, or whispering us, is a new
-- request. What they wanted is kept on their card (left = { [want] = { at = } }), so a /reload does not forget it.
--   ns.db.leftQuiet: for how many seconds after they left (0 = not at all)
function D.LeftQuiet() return tonumber(ns.db.leftQuiet) or 300 end
local heard, inside = {}, {} -- what each player asked for lately; who is in the group with us
local function clock() return time and time() or now() end
local function wantOf(l) return tostring(l.service) .. "|" .. tostring(l.item or "") end
local function hear(key, lines, known)
	if #(lines or {}) == 0 then return end
	-- nobody we were dealing with: what they asked for another time is not part of this visit
	local h = (known or inside[key]) and heard[key] or { wants = {} }
	heard[key], h.at = h, now()
	for _, l in ipairs(lines) do h.wants[wantOf(l)] = tostring(l.service) end
end
local function noteLeft(key)
	local wants, named, name = {}, {}, nil
	for _, t in ipairs(q.tickets) do
		if t.key == key then
			name = t.short
			for _, l in ipairs(t.lines) do
				local w = wantOf(l)
				named[tostring(l.service)] = true
				wants[w] = true
			end
		end
	end
	-- also what was taken off their order, or the whole request dismissed, while they were with us
	for w, service in pairs(heard[key] and heard[key].wants or {}) do
		if not (w == service .. "|" and named[service]) then wants[w] = true end
	end
	heard[key] = nil
	if next(wants) == nil then return end
	local c = ns.Customers.Card(key, name or ns.FirstName(key), true)
	c.left = c.left or {}
	for w in pairs(wants) do c.left[w] = { at = clock() } end
end
-- Did they leave our group with this already asked for, all of it?
function D.LeftUs(t)
	local c = t and ns.db.customers[t.key]
	if not (c and type(c.left) == "table") or G.UnitFor(t.key) then return false end
	local at, any = clock(), false
	for w, r in pairs(c.left) do
		if at - (type(r) == "table" and tonumber(r.at) or 0) >= D.LeftQuiet() then c.left[w] = nil else any = true end
	end
	if not any then c.left = nil return false end
	local open = D.Open(t)
	for _, l in ipairs(#open > 0 and open or t.lines) do
		local service, known = tostring(l.service) .. "|", false
		if l.item == nil then -- "an enchant", not said which: nothing new in it when they had asked for one
			for w in pairs(c.left) do known = known or w:sub(1, #service) == service end
		else
			known = c.left[wantOf(l)] ~= nil or c.left[service] ~= nil
		end
		if not known then return false end
	end
	return true
end
-- Who of the people we know of came into the group, and who left it.
local function watchGroup()
	local keys = {}
	for key in pairs(heard) do keys[key] = true end
	for key in pairs(inside) do keys[key] = true end
	for _, t in ipairs(q.tickets) do keys[t.key] = true end
	for key in pairs(keys) do
		if G.UnitFor(key) then inside[key] = true
		elseif inside[key] then
			inside[key] = nil
			noteLeft(key)
		end
	end
end

-- Somebody else leads our group and is not to be asked: "inviting you" would not be true.
local function noWayIn(t, open)
	return #(open or D.Open(t)) > 0 and not G.CanInvite() and not G.MayAsk() and G.UnitFor(t.key) == nil
end
-- Reuse one snapshot of open lines for this decision only. A later event
-- must still recheck the ticket, stock and the seller's preferences.
local function mayAct(t, open)
	open = open or D.Open(t)
	local guessed = D.GuessHow(t, open)
	if (t.weak and not guessed) or noWayIn(t, open) then return false end
	if not t.direct then
		if D.LeftUs(t) then return false end
		if now() - (D.declined[t.key] or -100000) < D.DeclineQuiet() then return false end
		local c = D.contacted[t.key]
		if c and c ~= t.contactAt and now() - c < D.WhisperQuiet() then return false end
	end
	local how = approachFor(t, open, guessed)
	if how == "nothing" then return false end
	if not ns.Where.MayInvite(t) then return false end
	-- our guess at what they meant (the nearest we have, one of several pieces) is never invited for on our own, even
	-- once a later message of theirs reads sure ("+65 sp" then "on 2h": not the necklace +6 we guessed). But one thing
	-- they surely want and we have is enough, with a guess beside it ("8 stam on chest and something on boots").
	-- A guess alone is asked about, unless the user wants it otherwise (D.GuessOf).
	if guessed and t.accepted and guessed ~= "both" then return false end
	for _, l in ipairs(open) do
		if l.noAuto then return false end
		local m = moduleOf(l)
		if m and m.autoInvite and m.autoInvite(l) == false then return false end
	end
	return true, how
end
function D.MayAct(t) return (mayAct(t)) end
-- Why a request is left to the seller instead of being invited or answered by the addon: one short line for the
-- pop-up and the log. nil = the addon is dealing with it.
function D.WhyNot(t)
	if not ns.db.open then return L["Shop closed: you decide."] end
	if D.Away() then return L["You are away (AFK): you decide."] end
	if (tonumber(ns.db.auto) or 2) < 2 then return L["Automation is off: you decide."] end
	if mayAct(t) then return nil end
	local guessed = D.GuessHow(t)
	if t.weak and not guessed then return L["Not sure this is a request: you decide."] end
	if noWayIn(t) then return L["Someone else leads your group and cannot be asked to invite them: you decide."] end
	if guessed == "nothing" then return L["Not sure which one they mean: you decide."] end
	if approach(t) == "nothing" then return L["Your setting for this service is to do nothing."] end
	local where = ns.Where.Why(t)
	if where then return where end
	if not t.direct then
		if D.LeftUs(t) then return L["They were in your group and left: left alone, unless they ask for something else or whisper you."] end
		if now() - (D.declined[t.key] or -100000) < D.DeclineQuiet() then return L["They declined a moment ago: left alone for now."] end
		local c = D.contacted[t.key]
		if c and c ~= t.contactAt and now() - c < D.WhisperQuiet() then return L["Whispered a moment ago: left alone for now."] end
	end
	return L["Not invited automatically for this kind of request."]
end

-- Acts on a request on our own: the usual invite and whisper, or only the question when the module says so.
local function act(t)
	if approach(t) == "whisper" then
		ns.Customers.Contact(t.key, t.short)
		local _, ask = needsAnswer(t)
		if D.GuessHow(t) then return D.AskGuess(t) end
		D.Tell(t, ask or "invite") -- they stay a listed request; naming what they want gets them invited
	else
		D.Accept(t)
	end
end

-- Someone who whispered us from another city: one line says where we are, and they are invited when they say they are
-- here. Nothing for a portal to the city we stand in: they asked because they are not in it.
local function tellFar(t)
	if not (t.direct and t.away and t.away.how ~= "dest") or #D.Open(t) == 0 or not ns.Where.On() then return end
	local here, zone = ns.Where.Here()
	D.Tell(t, "farAway", { here = ns.Where.Name(here, t.lang, zone) })
end
-- "im here": the request of someone who was in another city goes on. True when that was it.
function D.Arrived(t, text)
	if not (t and t.stage == "lead" and t.away) then return false end
	ns.Where.Read(t, text, nil)
	if t.away then return false end
	t.seen, t.whispered, t.accepted = now(), nil, nil -- they asked again: this may be answered
	if D.Auto() >= 2 and #D.Open(t) > 0 and mayAct(t) then act(t) end
	changed()
	return true
end
-- "Invite", clicked: the click lets the game look up where they are (/who), and someone in another city is not
-- invited before a second click. Known already, or no answer in time: invited as always.
function D.InviteClick(t)
	if not t then return end
	local Wh = ns.Where
	if t.stage ~= "lead" or not Wh.On() or t.away or t.here or G.UnitFor(t.key) then return D.Accept(t, true) end
	if t.looking then return end
	t.looking = true
	changed()
	Wh.LookUp(t.name, function(place, zone)
		t.looking = nil
		if t.stage ~= "lead" or q:find(t.key) ~= t then return end
		local here = Wh.Here()
		if place and here and place ~= here then
			t.away = { place = place, name = zone, how = "who" }
			ns.Print(L["%s is in %s, not here. Not invited: click Invite again to invite them anyway."]:format(t.short or t.name, Wh.Name(place, nil, zone)))
			changed()
			return
		end
		if place then t.here = true end
		D.Accept(t, true)
	end)
end

-- A new request we are sure about and may act on: the invitation goes out here, before a sound, a window, the log or
-- the other sellers hear of it. What follows (D.Accept) finds it sent. Nothing is whispered from here.
local function inviteFirst(t)
	if D.Auto() < 2 then return end
	local open = D.Open(t)
	if #open == 0 or G.UnitFor(t.key) or G.Room() <= 0 then return end
	local allowed, how = mayAct(t, open)
	if not allowed or how == "whisper" then return end
	D.rush = true -- the log writes it under the request it belongs to
	invite(t)
	D.rush = nil
end

-- Takes one parsed request from chat.
-- They whispered us for something we cannot do. Another seller with the addon, in this zone, who can? Their addon is
-- handed the request and deals with the customer by its own settings. We say nothing more to the customer. Once per
-- customer and thing. Nobody takes them: noted for the Community tab, where it can still be passed on by hand.
-- listOnly: only noted. So it is when they answered our "which enchant do you need?": they are talking to us and may
-- take the closest one we offered, so they are not given away by themselves (the user's decision).
local function passOn(t, listOnly)
	if not (ns.Net and ns.Net.Enabled()) then return end
	local b
	for _, l in ipairs(blockedLines(t)) do if l.item then b = l break end end
	if not b then return end
	t.passed = t.passed or {}
	local what = b.service .. ":" .. tostring(b.item)
	if t.passed[what] then return end
	t.passed[what] = true
	local missed = ns.Net.NoteMissed(t.name or t.short, b.service, b.item)
	if listOnly then return end
	ns.Net.Ask(b.service, b.item, function(seller)
		-- (meanwhile they named something we do have, or joined us: they are our customer)
		if not seller or t.accepted or #D.Open(t) > 0 then return end
		if missed then missed.to = seller end
		ns.Net.Refer(seller, t.name or t.short, b.service, b.item)
		ns.Print(L["%s whispered for %s, which you cannot do. Passed on to %s."]:format(t.name or t.short, describeLines({ b }, ns.Lang()), ns.ShortName(seller) or seller))
	end)
end

function D.Handle(sender, req, source, direct, text)
	local key = ns.KeyOf(sender)
	if not key or ns.IsOwnKey(key) or ns.db.ignore[key] then return end
	local t = q:find(key)
	local lang = req.lang == "fr" and "fr" or "en"

	-- "thx, got one" from someone only asking: their request is closed without a word
	if req.cancel then
		if t and t.stage == "lead" then q:remove(t) changed() end
		return
	end

	if #req.lines == 0 then
		D.answered = D.answered or {}
		local mine = t and #D.Open(t) > 0 -- we already know what they want
		if req.priceQuestion and mine then
			-- Someone with an order never gets the general offer again. A named amount ("can i do 30s") is a
			-- counter-offer: nothing is sent, the seller is told. A bare "how much?" gets the price of their own order.
			if ns.Parser.namesAmount(text or "") then
				if now() - (t.haggleAt or -1000) > 20 then
					t.haggleAt, t.haggle = now(), text
					ns.Print(ns.L["%s asks about the price: \"%s\". Nothing was answered: that one is yours."]:format(t.short or ns.FirstName(sender), tostring(text or "")))
					ns.Chime()
				end
				changed()
			elseif D.Auto() >= 2 and not ns.db.msgOff.priceAnswer and now() - (D.answered[key] or -1000) > 120 then
				D.answered[key] = now()
				ns.Whisper(sender, ns.Fill(ns.Msg("inviteParty", t.lang or lang), { name = t.short or ns.FirstName(sender),
					service = describeChat(D.Open(t), t.lang or lang), price = D.Quote(t, t.lang or lang) }))
			end
		elseif req.priceQuestion and D.Auto() >= 2 and not ns.db.msgOff.priceAnswer and now() - (D.answered[key] or -1000) > 120 then
			D.answered[key] = now()
			ns.Whisper(sender, ns.Fill(ns.Msg("priceAnswer", lang), { name = ns.FirstName(sender), offer = D.Offer(lang) }))
		elseif req.invite then
			if not t then
				t = q:add({ key = key, name = sender, short = ns.FirstName(sender), lines = {}, lang = lang, source = source,
					text = text, at = date and date("%H:%M") or "", seen = now(), paid = 0 }, now())
			end
			if D.Auto() >= 2 then D.Accept(t) end
			changed()
		end
		return
	end

	hear(key, req.lines, t ~= nil)
	if t then
		if req.cart then t.cart = true end
		merge(t, req)
		ns.Where.Read(t, text, req.lines, req.near)
		ns.Where.Glance(t)
		t.text, t.seen = text, now()
		t.heard, t.heardAt = (not direct) and source or nil, time and time() or nil
		if req.confidence ~= "weak" then t.weak = nil end
		if direct then t.direct, t.wrote = true, true end
		if req.askMats then t.matsAsked = true end
		if t.stage == "lead" then
			if D.Auto() >= 2 and mayAct(t) then
				if #D.Open(t) > 0 then act(t)
				-- they said better what they want, and it is something we cannot do: the same one answer as at first
				-- ("which enchant do you need?" - "demonslaying")
				elseif direct and #blockedLines(t) > 0 then
					sayCannot(t, blockedLines(t))
					passOn(t, true)
				end
			elseif D.Auto() >= 2 then tellFar(t) end
		else
			-- we took them, but they are not here and no invitation is waiting for them (it ran out, they were in another
			-- group or declined): they whisper what they need, so they are invited again
			if direct and D.Auto() >= 2 and #D.Open(t) > 0 and D.NotInGroup(t) and mayAct(t) then invite(t) end
			D.Restage(t)
		end
	else
		t = q:add({ key = key, name = sender, short = ns.FirstName(sender), lines = req.lines, lang = lang, level = req.level,
			source = source, direct = direct, text = text, at = date and date("%H:%M") or "", seen = now(), paid = 0,
			weak = D.WeakOf(req), referredBy = req.referredBy, matsAsked = req.askMats, cart = req.cart,
			heard = (not direct) and source or nil, heardAt = time and time() or nil }, now())
		ns.Where.Read(t, text, req.lines, req.near)
		ns.Where.Glance(t)
		inviteFirst(t)
		local alert = (direct or (#D.Open(t) > 0 and not D.LeftUs(t))) and (ns.db.open or ns.db.ui.closedAlerts == true)
		ns.Signal("NEW_REQUEST", t)
		if D.Auto() >= 2 and mayAct(t) then
			-- mid-order and they whispered: the optional "finishing an order, two minutes" is their one whisper
			if direct and ns.Replies and ns.Replies.Busy then pcall(ns.Replies.Busy, t) end
			if #D.Open(t) > 0 then
				act(t)
			elseif direct then
				ns.Customers.Contact(t.key, t.short)
				-- they asked us in a whisper for something we cannot do: one short answer, no invite
				sayCannot(t, blockedLines(t))
				passOn(t)
			end
		elseif D.Auto() >= 2 then
			tellFar(t)
		end
		-- Wait for sayCannot: an automatic refusal or alternative needs no attention.
		-- If the reply was switched off, the seller still needs to hear the request.
		if alert and not (t.quiet and t.whispered) then ns.Chime() end
	end
	-- asked in a channel and ours by now: their conversation shows the message it started from
	if t.heard and ns.Chats and ns.Chats.Asked then ns.Chats.Asked(t) end
	changed()
end

-- They answered "ok" to what we offered in place of what they asked: it becomes their order, and the usual invite
-- follows (the rest is said in party chat: they already had their one whisper). False when there was no offer, it
-- is too old, or the line it replaced is gone.
function D.TakeSuggestion(t)
	local s = t and t.suggest
	if not s then return false end
	t.suggest = nil
	if now() - (s.at or 0) > SUGGEST_FOR then return false end
	local took = false
	for _, o in ipairs(s.list or { { line = s.line, key = s.key } }) do
		local here = false
		for _, l in ipairs(t.lines) do here = here or l == o.line end
		if here and o.line and not o.line.done and o.key then
			o.line.item, o.line.guess, o.line.vague, o.line.amount, o.line.doubt = o.key, nil, nil, nil, nil
			took = true
		end
	end
	if not took then return false end
	t.seen, t.weak = now(), nil
	rejudge(t)
	if t.stage == "lead" then
		if D.Auto() >= 2 and #D.Open(t) > 0 and mayAct(t) then act(t) end
	else
		D.Restage(t)
	end
	changed()
	return true
end

-- ---------------------------------------------------------------------------------------------
-- The group changed: who arrived, who left.
function D.OnRoster()
	local n = now()
	watchGroup()
	for _, t in ipairs(q.tickets) do
		if t.stage ~= "lead" then
			local unit = G.UnitFor(t.key)
			if unit and not t.joined then
				t.joined, t.unit, t.otherGroup = n, unit, nil
				if D.contacted then D.contacted[t.key] = nil end
				if t.stage ~= "done" then D.Restage(t) end
			elseif not unit and t.joined then
				-- they left the group
				t.joined, t.unit, t.kickAt = nil, nil, nil
				if t.stage ~= "done" then
					local owes = D.Owes(t)
					local served = false
					for _, l in ipairs(t.lines) do served = served or l.done end
					if served and owes > 0 then
						ns.Customers.Owes(t.key, t.short, owes)
						ns.Print(L["%s left owing %s."]:format(t.short, ns.Coins(owes)))
					end
					finish(t)
				end
			elseif t.stage ~= "done" and t.wantInvite and G.Room() > 0 then
				invite(t)
			end
		end
	end
	changed()
end

-- ---------------------------------------------------------------------------------------------
-- Things that were carried out

-- A spell of ours succeeded. Modules say what it served: { service = "portal", item = "SW" }.
function D.OnSpell(spellID)
	for _, m in ipairs(ns.ActiveModules()) do
		if m.onSpell then
			local ok, served = pcall(m.onSpell, spellID)
			if ok and served then
				local lasts = tonumber(served.lasts)
				if lasts and lasts > 0 then D.standing = { service = served.service, item = served.item, until_ = now() + lasts } end
				local hit = {}
				for _, t in ipairs(q.tickets) do
					if t.unit and (t.stage == "ready" or t.stage == "waiting" or t.stage == "working") then
						for _, l in ipairs(t.lines) do
							if not l.done and l.service == served.service and (l.item == served.item or l.item == nil) then
								l.done, l.item, l.state = true, served.item, "ready"
								l.openUntil, l.missed = lasts and (now() + lasts) or nil, nil
								hit[#hit + 1] = t
							end
						end
					end
				end
				if served.announce and (#hit > 0 or G.InGroup()) then
					ns.GroupSay(ns.Fill(ns.Msg(served.announce, ns.Lang()), served.vars), "*")
				end
				local day = ns.Customers.Day()
				day[served.service] = (day[served.service] or 0) + 1
				for _, t in ipairs(hit) do D.Advance(t) end
			end
		end
	end
	changed()
end

-- The newest ticket of a player, done ones included (a tip can come after the portal).
function D.FindAny(key)
	local best
	for _, t in ipairs(q.tickets) do
		if t.key == key and (not best or t.id > best.id) then best = t end
	end
	return best
end
-- The ticket of the player a trade window is open with (trade names can be "Anna" where chat said "Anna-Market").
function D.FindByUnitName(name)
	local key = ns.KeyOf(name)
	if not key then return nil end
	local first = key:match("^[^ %-]+") or key
	local best
	for _, t in ipairs(q.tickets) do
		local tf = t.key:match("^[^ %-]+") or t.key
		if (t.key == key or tf == first) and (not best or t.id > best.id) then best = t end
	end
	return best
end

-- A trade completed. money = copper we received, given = { [itemID] = count } we handed over.
function D.OnTrade(name, money, given)
	local t = D.FindByUnitName(name)
	local key, short = ns.KeyOf(name), ns.FirstName(name)
	if t then
		key, short = t.key, t.short
		local dueBefore = D.Owes(t)
		t.paid = (t.paid or 0) + money
		t.tradeOffered = true
		-- the materials they handed over count for their order (Mats.lua), before anything is closed
		if ns.Mats then pcall(ns.Mats.Received, t) end
		for _, m in ipairs(ns.ActiveModules()) do
			if m.onTradeGiven then pcall(m.onTradeGiven, t, given) end
		end
		local tip = math.max(0, money - dueBefore)
		if money > 0 then
			ns.Customers.Payment(key, short, money, tip, describeLines(t.lines, ns.Lang()))
			D.Tell(t, "thanks", { gold = Pr.money(money, t.lang) }, false, true)
			-- sent to us by another seller: they hear it went well (Net.lua)
			if t.referredBy and ns.Net then pcall(ns.Net.Paid, key) end
		end
		if t.stage == "done" then countVisit(t) else D.Advance(t) end
	elseif money > 0 and key then
		ns.Customers.Payment(key, short, money, money, nil)
	end
	if money > 0 then ns.Print(L["%s paid %s."]:format(tostring(short), ns.Coins(money))) end
	changed()
end

-- ---------------------------------------------------------------------------------------------
-- The next thing to do, for the one-key button:
--   { kind = "spell", spell = "Portal: Stormwind", icon = , text = , ticket = }
--   { kind = "trade", ticket = , text = }    open a trade with the ticket's player
--   { kind = "kick", text = }                 remove served customers from the group
--   { kind = "idle", text = }
local ICON_TRADE, ICON_KICK = "Interface\\Icons\\INV_Misc_Coin_02", "Interface\\Icons\\Ability_Vanish"

function D.KickDue()
	local out, n = {}, now()
	if not ns.db.autoKick or not G.CanInvite() then return out end
	for _, t in ipairs(q.tickets) do
		-- (someone served who ordered again since is not done with)
		if t.stage == "done" and t.kickAt and t.kickAt + (tonumber(ns.db.kickDelay) or KICK_DELAY) <= n and G.UnitFor(t.key)
			and not q:find(t.key) then out[#out + 1] = t end
	end
	return out
end
-- When someone else leads the group we cannot remove anyone. Once everybody we served has had their time and
-- nobody in the group is still waiting for something, the thing to do is leave.
function D.LeaveDue()
	if not ns.db.autoKick or not G.InGroup() or G.CanInvite() then return false end
	local n, served = now(), false
	for _, t in ipairs(q.tickets) do
		if G.UnitFor(t.key) then
			if t.stage == "done" then
				if not t.kickAt or t.kickAt + (tonumber(ns.db.kickDelay) or KICK_DELAY) > n then return false end
				served = true
			elseif t.stage ~= "lead" then
				return false
			end
		end
	end
	return served
end

-- Collect before a shared cast. When two or more customers in the group wait for the same thing (one portal for
-- three people) and it has a fixed price, the one-key button first opens a trade with each of them in turn and
-- only offers the cast when all have paid. D.OpenAnyway(item) lifts that for a minute.
local RETRY, skipCollect, toldCollect = 12, {}, {}
function D.Sharers(service, item)
	local out = {}
	for _, t in ipairs(q:ordered(now())) do
		if G.UnitFor(t.key) and not t.held and t.stage ~= "lead" and t.stage ~= "done" then
			for _, l in ipairs(D.Open(t)) do
				if l.service == service and l.item == item then out[#out + 1] = t break end
			end
		end
	end
	return out
end
function D.OpenAnyway(item)
	skipCollect[item] = now() + 60
	changed()
end
-- What collecting for one shared cast looks like right now: the trades still to open, who we are waiting for.
local function collectState(action, n)
	if ns.db.collectFirst ~= true or not action.item then return nil end
	if (skipCollect[action.item] or 0) > n then return nil end
	local sharers = D.Sharers(action.service, action.item)
	if #sharers < 2 then return nil end
	local unpaid = {}
	for _, t in ipairs(sharers) do
		if D.Owes(t) > 0 then unpaid[#unpaid + 1] = t end
	end
	if #unpaid == 0 then return nil end
	local paid, name = #sharers - #unpaid, action.shareName or action.item
	if D.Auto() >= 2 and (toldCollect[action.item] or -1000) < n - 120 and not ns.db.msgOff.collectParty then
		toldCollect[action.item] = n
		ns.GroupSay(ns.Fill(ns.Msg("collectParty", ns.Lang()), { gold = Pr.money(D.Owes(unpaid[1]), ns.Lang()), dest = name }), "*")
	end
	local count = "  |cff999999" .. L["%s: %d of %d paid"]:format(name, paid, #sharers) .. "|r"
	local trades, waiting = {}, {}
	for _, t in ipairs(unpaid) do
		if (t.collectAt or -1000) < n - RETRY then
			trades[#trades + 1] = { kind = "trade", ticket = t, collect = true, item = action.item, icon = ICON_TRADE,
				text = L["Collect %s from %s"]:format(ns.Coins(D.Owes(t)), t.short) .. count }
		else
			waiting[#waiting + 1] = t.short
		end
	end
	local wait = #waiting > 0 and { kind = "idle", collect = true, item = action.item, icon = action.icon, blocked = true,
		text = L["Waiting for payment: %s"]:format(table.concat(waiting, ", ")) .. count } or nil
	return trades, wait
end

-- Everything there is to do, most useful first. The first entry is what the one-key button does; the bar shows
-- the next ones too, and each can be clicked out of turn.
--   1. what can be done right now (a portal whose travellers have all paid, a conjure, a hand-over)
--   2. collecting money for a shared portal, and other payments
--   3. portals still waiting for someone's payment (shown, with "Open anyway")
--   4. housekeeping: removing served customers, keeping stock
function D.NextActions(max)
	local n = now()
	local tr = ns.Trade.Current()
	if tr and tr.ticket then
		-- a module may have something to do inside the open trade (unlock the box they put in)
		for _, m in ipairs(ns.ActiveModules()) do
			if m.tradeStep then
				local ok, a = pcall(m.tradeStep, tr.ticket)
				if ok and type(a) == "table" then
					a.ticket = tr.ticket
					return { a }
				end
			end
		end
		if not tr.filled and D.Auto() < 3 then
			local has = false
			for _, m in ipairs(ns.ActiveModules()) do
				if m.tradeItems then
					local ok, items = pcall(m.tradeItems, tr.ticket)
					has = has or (ok and type(items) == "table" and #items > 0)
				end
			end
			if has then
				return { { kind = "fill", ticket = tr.ticket, icon = ICON_TRADE, text = L["Put %s's order in the trade window"]:format(tr.ticket.short) } }
			end
		end
		return { { kind = "idle", icon = ICON_TRADE, text = L["Trade open with %s"]:format(tr.ticket.short) } }
	end

	local direct, money, blocked, seen = {}, {}, {}, {}
	-- a seller who teleports to customers: someone of the group in another city comes first, "Go to Ironforge".
	-- A module may make it a click that takes us there (a mage's teleport); else it is the reminder.
	if ns.Where.Travels() then
		local here = ns.Where.Here()
		for _, t in ipairs(q:ordered(n)) do
			local place, name = nil, nil
			if t.unit and t.stage ~= "lead" and t.stage ~= "done" and not t.held then place, name = ns.Where.GoTo(t, here) end
			if place and not seen["go:" .. tostring(place)] then
				seen["go:" .. tostring(place)] = true
				local text = L["Go to %s"]:format(ns.Where.Name(place, nil, name)) .. "  -  " .. (t.short or "?")
				local action
				for _, m in ipairs(ns.ActiveModules()) do
					if m.travelStep and not action then
						local ok, a = pcall(m.travelStep, place, text)
						if ok and type(a) == "table" then action = a end
					end
				end
				action = action or { kind = "idle", icon = "Interface\\Icons\\Ability_Rogue_Sprint", text = text }
				action.ticket, action.travel = t, place
				direct[#direct + 1] = action
			end
		end
	end
	for _, t in ipairs(q:ordered(n)) do
		if t.stage == "ready" and not t.held and not ns.Where.GoTo(t) then
			local action
			for _, m in ipairs(ns.ActiveModules()) do
				if m.step then
					local ok, a = pcall(m.step, t)
					if ok and a then action = a break end
				end
			end
			if not action then
				D.Restage(t) -- nothing left to do for it: move it on
				if t.stage == "ready" then q:setStage(t, "waiting", n) end
			else
				action.ticket = t
				local id = action.kind .. ":" .. tostring(action.spell or t.key)
				if not seen[id] then
					seen[id] = true
					local trades, wait
					if action.kind == "spell" then trades, wait = collectState(action, n) end
					if trades then
						for _, c in ipairs(trades) do
							if not seen["pay:" .. c.ticket.key] then
								seen["pay:" .. c.ticket.key] = true
								money[#money + 1] = c
							end
						end
						if wait then blocked[#blocked + 1] = wait end
						if #trades > 0 and not wait then blocked[#blocked + 1] = { kind = "idle", collect = true, item = action.item, blocked = true,
							icon = action.icon, text = "|cff999999" .. L["after payment"] .. ":|r " .. action.text } end
					else
						direct[#direct + 1] = action
					end
				end
			end
		end
	end
	for _, t in ipairs(q:ordered(n)) do
		if t.unit and not seen["pay:" .. t.key] then
			if t.stage == "waiting" and t.waitingFor == "payment" and (t.collectAt or -1000) < n - RETRY then
				money[#money + 1] = { kind = "trade", ticket = t, collect = true, icon = ICON_TRADE,
					text = L["Collect %s from %s"]:format(ns.Coins(D.Owes(t)), t.short) }
			elseif t.stage == "payment" and not t.tradeOffered then
				money[#money + 1] = { kind = "trade", ticket = t, icon = ICON_TRADE,
					text = L["Trade with %s: %s"]:format(t.short, ns.Coins(D.Owes(t))) }
			end
		end
	end
	local list = {}
	for _, group in ipairs({ direct, money, blocked }) do
		for _, a in ipairs(group) do list[#list + 1] = a end
	end
	if #D.KickDue() > 0 then
		list[#list + 1] = { kind = "kick", icon = ICON_KICK, text = L["Remove served customers from the group"] }
	elseif D.LeaveDue() then
		list[#list + 1] = { kind = "leave", icon = ICON_KICK, text = L["Leave the group: everyone is served"] }
	end
	for _, m in ipairs(ns.ActiveModules()) do
		if m.idleStep then
			local ok, a = pcall(m.idleStep)
			if ok and a then list[#list + 1] = a end
		end
	end
	if #list == 0 then list[1] = { kind = "idle", text = ns.db.open and L["Listening for customers"] or L["Shop closed"] } end
	while max and #list > max do table.remove(list) end
	return list
end
function D.NextAction() return D.NextActions(1)[1] end
-- The next thing to do for ONE customer (their conversation window has a button for it), or nil.
function D.ActionFor(t)
	if not t then return nil end
	local list = D.NextActions()
	local tr = ns.Trade.Current()
	if tr and tr.ticket then return tr.ticket == t and list[1] or nil end
	for _, a in ipairs(list) do
		if a.ticket == t and a.kind ~= "idle" then return a end
	end
	-- one cast serves several people (a portal): the action is listed once, under the first of them
	if t.stage == "ready" and not t.held then
		for _, m in ipairs(ns.ActiveModules()) do
			if m.step then
				local ok, mine = pcall(m.step, t)
				if ok and mine then
					for _, a in ipairs(list) do
						if a.kind == mine.kind and a.spell == mine.spell and a.kind ~= "idle" then return a end
					end
					for _, a in ipairs(list) do
						if a.blocked and a.item == mine.item then return a end
					end
					break
				end
			end
		end
	end
	return nil
end
-- What a click on one line of a customer's order does: the step its module gives when that line is the only one
-- left. Lets the seller do the things of an order in any order (the portal before the water, this enchant first).
function D.ActionForLine(t, line)
	if not (t and line) or line.done or t.held then return nil end
	local m = ns.modules[line.module]
	local tr = ns.Trade.Current()
	if tr then
		-- the trade with this customer is open: a line that is cast inside it (an enchant) can be clicked
		if tr.ticket ~= t or not (m and m.lineCast) then return nil end
		local ok, a = pcall(m.lineCast, t, line)
		return ok and type(a) == "table" and a or nil
	end
	if t.stage ~= "ready" and t.stage ~= "waiting" then return nil end
	if line.state and line.state ~= "ready" then return nil end
	if not (m and m.step) then return nil end
	local all = t.lines
	t.lines = { line }
	local ok, a = pcall(m.step, t)
	t.lines = all
	if not (ok and type(a) == "table") or a.kind == "idle" then return nil end
	a.ticket, a.line = t, line
	return a
end
D.runsActionClick = true
function D.ClickAction(a)
	if not a then return end
	if a.click then pcall(a.click, a) end -- a module's own click (crafting from the open profession window)
	if a.kind == "fill" then
		local tr = ns.Trade.Current()
		if tr then
			tr.filled = true
			ns.Trade.Fill()
		end
	end
	if a.kind == "trade" and a.ticket then
		local unit = G.UnitFor(a.ticket.key)
		if unit and InitiateTrade then
			a.ticket.tradeOffered = true
			a.ticket.collectAt = now()
			pcall(InitiateTrade, unit)
			if a.ticket.stage == "payment" then D.Tell(a.ticket, "pay", { gold = Pr.money(D.Owes(a.ticket), a.ticket.lang) })
			else D.Tell(a.ticket, "trade") end
		end
	end
	if a.kind == "leave" then
		local fn = (C_PartyInfo and C_PartyInfo.LeaveParty) or LeaveParty
		if fn then pcall(fn) end
		for _, t in ipairs(q.tickets) do t.kickAt = nil end
	end
	for _, t in ipairs(D.KickDue()) do
		if not (a.ticket == t) then
			G.Remove(t.name)
			if ns.Log then ns.Log("invite", L["Removed %s from the group (served)"]:format(t.short)) end
			t.kickAt = nil
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Lists for the window
function D.Queue() -- accepted tickets in serving order
	local out = {}
	for _, t in ipairs(q:ordered(now())) do
		if t.stage ~= "lead" then out[#out + 1] = t end
	end
	return out
end
function D.Leads() -- newest first
	local out = {}
	for _, t in ipairs(q.tickets) do
		if t.stage == "lead" then out[#out + 1] = t end
	end
	table.sort(out, function(a, b) return a.id > b.id end)
	return out
end
function D.ClearLeads()
	for i = #q.tickets, 1, -1 do
		if q.tickets[i].stage == "lead" then table.remove(q.tickets, i) end
	end
	changed()
end

-- Old leads and finished tickets fade.
local function sweep()
	local n, any = now(), false
	if D.CheckStanding() then any = true end
	for key, at in pairs(D.answered or {}) do
		if n - at > 600 then D.answered[key] = nil end
	end
	for key, h in pairs(heard) do
		if n - h.at > 3600 and not inside[key] then heard[key] = nil end
	end
	local noShow = tonumber(ns.db.noShow) or 300
	for i = #q.tickets, 1, -1 do
		local t = q.tickets[i]
		-- invited and never arrived: first parked (they keep their order, others go ahead; told once if you
		-- switched that message on), then dropped after the same time again
		if t.stage == "coming" and not t.held and n - math.max(t.acceptedAt or 0, t.seen or 0) > noShow then
			q:hold(t, true)
			t.noShowAt = n
			if ns.Log then ns.Log("invite", L["%s did not show up: set aside"]:format(t.short)) end
			if ns.db.msgOn.noShow and D.Auto() >= 2 then
				ns.Whisper(t.name, ns.Fill(ns.Msg("noShow", t.lang), { name = t.short }))
			end
			any = true
		end
		if (t.stage == "lead" and n - (t.seen or 0) > LEAD_LIFE)
			or (t.noShowAt and t.stage == "coming" and n - t.noShowAt > noShow)
			or (t.stage == "done" and n - (t.doneAt or 0) > DONE_LIFE and not G.UnitFor(t.key)) then
			table.remove(q.tickets, i)
			any = true
		end
	end
	if any then changed() end
end

function D.SetOpen(on)
	ns.db.open = on and true or false
	if ns.Place and ns.Place.Remind then ns.Place.Remind() end -- closed in a city: the reminder counts from now
	if ns.Net and ns.Net.ShopChanged then pcall(ns.Net.ShopChanged) end -- the other sellers' lists say open / closed
	changed()
end

-- Where we stand. A major city is one of the six capitals, known by its map number; without the map functions the
-- game's "resting" flag stands in for it. InCity() is nil when the game does not say.
local Place = {}
ns.Place = Place
Place.CAPITALS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
function Place.InCity()
	if C_Map and C_Map.GetBestMapForUnit then
		local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
		if ok and type(map) == "number" and not (issecretvalue and issecretvalue(map)) then
			return Place.CAPITALS[map] == true
		end
	end
	if IsResting then
		local ok, r = pcall(IsResting)
		if ok and not (issecretvalue and issecretvalue(r)) then return r and true or false end
	end
	return nil
end
-- The shop never opens by itself. Closed in a city for five minutes (and the setting ticked): one quiet line in
-- chat, no sound, once per stay. Leaving the city, or opening and closing the shop again, starts the count anew.
Place.REMIND_AFTER = 300
local remindToken = 0
function Place.Remind()
	remindToken = remindToken + 1
	local mine = remindToken
	if ns.db.open or not ns.Pricing.place().openIn or Place.InCity() ~= true then return end
	if not (C_Timer and C_Timer.After) then return end
	C_Timer.After(Place.REMIND_AFTER, function()
		if mine ~= remindToken or ns.db.open or not ns.Pricing.place().openIn or Place.InCity() ~= true then return end
		Place.reminded = (Place.reminded or 0) + 1
		ns.Print(ns.L["You are in a city and the shop is closed."])
	end)
end
-- The shop closes on walking out of a city when that setting is ticked, only at the moment of the change: opening
-- it by hand outside is respected. A portal or a teleport to another city passes through a loading screen where the
-- game says "not in a city" for a moment: so leaving counts only when we are still outside a few seconds later.
Place.LEAVE_AFTER = 6
local leaveToken = 0
local function leftCity()
	if Place.InCity() ~= false or not ns.Pricing.place().closeOut or not ns.db.open then return end
	D.SetOpen(false)
	ns.Print(ns.L["You left the city: the shop is closed."])
end
function Place.Check()
	local now = Place.InCity()
	local was = Place.was
	if now == nil then return end
	Place.was = now
	if was ~= now then Place.Remind() end -- arrived (or logged in) in a city, or left it
	if was ~= nil and was ~= now then
		local pl = ns.Pricing.place()
		leaveToken = leaveToken + 1 -- back in a city: a leave still being waited on is forgotten
		if not now and pl.closeOut and ns.db.open then
			if C_Timer and C_Timer.After then
				local mine = leaveToken
				C_Timer.After(Place.LEAVE_AFTER, function() if mine == leaveToken then leftCity() end end)
			else
				leftCity()
			end
		end
		changed() -- the price level may have moved with the place
	end
end
for _, ev in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_UPDATE_RESTING" }) do
	ns.On(ev, function() if ns.db then Place.Check() end end)
end

ns.Listen("READY", function()
	ns.db.rules.priorityTags = ns.db.rules.priorityTags or { regular = true }
	q = ns.Queue.new(ns.db.rules)
	ns.queue = q
	-- every service a module offers gets its default price and an on switch the first time it is seen
	local function seed()
		for _, m in ipairs(ns.ActiveModules()) do
			for _, s in ipairs(m.services or {}) do
				if ns.db.prices[s.id] == nil then ns.db.prices[s.id] = { mode = s.price.mode, amount = s.price.amount, first = s.price.first } end
				if ns.db.sell[s.id] == nil then ns.db.sell[s.id] = true end
			end
		end
	end
	seed()
	ns.Listen("MODULES_CHANGED", seed) -- a module that becomes usable later (the profession book read for the first time)
	ns.On("GROUP_ROSTER_UPDATE", D.OnRoster)
	local lastOpening = -100
	ns.On("UNIT_SPELLCAST_START", function(unit, _, spellID)
		if unit ~= "player" or not ns.db.msgOn.openingParty or D.Auto() < 2 or now() - lastOpening < 8 then return end
		for _, m in ipairs(ns.ActiveModules()) do
			if m.onCastStart then
				local ok, vars = pcall(m.onCastStart, spellID)
				if ok and vars then
					lastOpening = now()
					ns.GroupSay(ns.Fill(ns.Msg("openingParty", ns.Lang()), vars), "*")
					return
				end
			end
		end
	end)
	ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
		if unit == "player" then D.OnSpell(spellID) end
	end)
	ns.On("BAG_UPDATE_DELAYED", changed)
	ns.On("PLAYER_REGEN_ENABLED", changed)
	D.Sweep = sweep
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(5, sweep) end
end)

-- "Anna declines your group invitation." / "Anna is already in a group."
local function nameIn(text, fmt)
	if type(fmt) ~= "string" then return nil end
	return text:match("^" .. fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$")
end
D.NameIn = nameIn
-- Back at the keyboard: who whispered us in the last three minutes while we were marked away is dealt with now, as if
-- they had just written. Public requests are not: somebody else has them by then.
local wasAway = false
function D.Back()
	for _, t in ipairs({ unpack(q.tickets) }) do
		if t.stage == "lead" and t.direct and not t.accepted and now() - (t.seen or -1000) <= 180 and #D.Open(t) > 0
			and D.Auto() >= 2 and mayAct(t) then act(t) end
	end
	changed()
end
ns.On("PLAYER_FLAGS_CHANGED", function(unit)
	if unit ~= "player" then return end
	local away = D.Away()
	if wasAway and not away then D.Back() elseif away ~= wasAway then changed() end
	wasAway = away
end)
ns.On("CHAT_MSG_SYSTEM", function(text)
	if type(text) ~= "string" then return end
	local name = nameIn(text, ERR_DECLINE_GROUP_S)
	if name then D.Declined(name) return end
	name = nameIn(text, ERR_ALREADY_IN_GROUP_S)
	if name then D.InOtherGroup(name) end
end)
