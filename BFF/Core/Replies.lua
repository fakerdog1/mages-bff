-- Small automatic answers to whispers. Every one is OFF until ticked in the Texts window (/bff texts) (db.msgOn[key]), goes to
-- a player at most once every two minutes, is only ever a whisper, and counts as that customer's one whisper.
local ADDON, ns = ...
local Rp = {}
ns.Replies = Rp

Rp.GAP = 120
local last = {} -- player key -> when we last answered them

local function now() return GetTime and GetTime() or 0 end
local function allowed(key)
	if not (ns.db and ns.db.msgOn and ns.db.msgOn[key]) then return false end
	return ns.Desk.Auto() >= 2 -- shop closed, away or "show me only": nothing automatic
end
local function free(id)
	return now() - (last[id] or -1000) >= Rp.GAP
end
local function mark(id)
	last[id] = now()
	local n = 0
	for _ in pairs(last) do n = n + 1 end
	if n > 80 then last = { [id] = now() } end
end

-- "Ironforge, The Commons" from where we stand.
function Rp.Place()
	local zone = GetRealZoneText and GetRealZoneText() or ""
	local sub = GetSubZoneText and GetSubZoneText() or ""
	if type(zone) ~= "string" then zone = "" end
	if type(sub) ~= "string" then sub = "" end
	if sub ~= "" and sub ~= zone then return zone ~= "" and (zone .. ", " .. sub) or sub end
	return zone
end

-- The text of an answer, or nil when there is nothing true to say. req.question = "sell" | "where" | "can".
function Rp.Build(req, name, lang, t)
	local q = req.question
	local short = ns.FirstName(name)
	if q == "sell" then
		local offer = ns.Desk.Offer(lang)
		if offer == "" then return nil end
		return "sellAnswer", ns.Fill(ns.Msg("sellAnswer", lang), { name = short, offer = offer })
	elseif q == "where" then
		local place = Rp.Place()
		if place == "" then return nil end
		return "whereAnswer", ns.Fill(ns.Msg("whereAnswer", lang), { name = short, zone = place })
	elseif q == "can" then
		local line = req.lines and req.lines[1]
		if not line then return nil end
		local what = ns.Desk.Describe({ line }, lang)
		if line.state == nil or line.state == "ready" or line.state == "materials" then
			-- "materials" still means yes: they bring them
			local price = t and ns.Desk.Quote(t, lang, { line }) or ns.Pricing.phrase(ns.Desk.PriceOf and ns.Desk.PriceOf(line, t)
				or ns.Desk.Price(line.service, t), lang, line.qty or 1)
			return "canYes", ns.Fill(ns.Msg("canYes", lang), { name = short, service = what, price = price })
		end
		return "canNo", ns.Fill(ns.Msg("canNo", lang), { name = short, service = what,
			reason = ns.Reason(line.state, line.unlock, lang) })
	end
	return nil
end

-- Answers a question that came with no order ("what do you sell", "where are you"). Returns true when it whispered.
function Rp.Answer(sender, req, t)
	local id = ns.KeyOf(sender)
	if not id or not req or not req.question or ns.IsMe(sender) then return false end
	if ns.db.ignore and ns.db.ignore[id] then return false end
	if ns.Customers and ns.Customers.Blocked and ns.Customers.Blocked(id) then return false end
	t = t or (ns.queue and ns.queue:find(id))
	if t and t.whispered then return false end
	-- someone with an order is never sent the general offer: we know what they want and they know the price
	if t and req.question == "sell" and ns.Desk.Open and #ns.Desk.Open(t) > 0 then return false end
	if not free(id) then return false end
	local lang = req.lang == "fr" and "fr" or "en"
	local key, text = Rp.Build(req, sender, lang, t)
	if not key or not allowed(key) or text == "" then return false end
	mark(id)
	if t then t.whispered = true end
	ns.Whisper(sender, text)
	return true
end

-- Is an order under way (someone else is being served or is next)?
function Rp.MidOrder(except)
	for _, x in ipairs(ns.queue and ns.queue.tickets or {}) do
		if x ~= except and (x.stage == "working" or x.stage == "ready") then return true end
	end
	return false
end

-- "finishing an order, two minutes": for a customer who whispered a request while we are mid-order. Once per
-- order, and it is their one whisper. The desk calls this before it invites; returns true when it whispered.
function Rp.Busy(t)
	if not t or not t.direct or t.whispered or not allowed("busy") then return false end
	t.told = t.told or {}
	if t.told.busy or not Rp.MidOrder(t) then return false end
	if ns.Group and ns.Group.UnitFor(t.key) then return false end -- in the group already: they can see it
	if not free(t.key) then return false end
	mark(t.key)
	t.whispered, t.told.busy = true, true
	ns.Whisper(t.name, ns.Sign("busy", ns.Fill(ns.Msg("busy", t.lang), { name = t.short }), t.name, t.lang))
	return true
end

-- After the desk took a whispered request: when it has not whispered them itself (a request it is not sure of, a
-- silenced invite), "can you do X" gets its yes or no, and a busy seller says so.
function Rp.After(t, req)
	if not t or t.whispered then return false end
	if req and req.question == "can" and Rp.Answer(t.name, req, t) then return true end
	return Rp.Busy(t)
end
