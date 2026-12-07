-- The advert: built from what is true right now, sent by your click (the client sends public lines only then).
-- Several adverts can be saved (db.ads, up to 8, each with its channel); the Advertise click sends them in turn.
-- Each advert counts the requests that arrive in the three minutes after it.
local ADDON, ns = ...
local L = ns.L
local T = ns.Text
local A = {}
ns.Advert = A

A.GUARD = 30    -- seconds after an advert during which another click does nothing
A.MAX = 255     -- bytes the game takes in one chat line (a link counts with its hidden code)
A.MAX_ADS = 8
A.CREDIT = 180  -- seconds after an advert during which a new request counts as its result
A.CHANNELS = { "trade", "general", "say", "yell" }
local last
local lastAd -- { ad = saved advert or nil, channel = , at = }

-- What an advert may use: {offer} and whatever the modules give for adverts ({dests}, {featured} links, ...).
ns.fillsModuleTokens = true
-- `only` = a module id: an advert about one thing (portals, enchanting) is filled from that module alone.
function A.Tokens(lang, only)
	lang = lang or ns.Lang()
	local v = {}
	for _, m in ipairs(ns.ActiveModules()) do
		if m.tokens and (not only or m.id == only or (type(only) == "table" and only[m.id])) then
			local ok, more = pcall(m.tokens, lang)
			if ok and type(more) == "table" then
				for k, x in pairs(more) do v[k] = x end
			end
		end
	end
	v.offer = ns.Desk.Offer(lang, only)
	return v
end
-- What an advert can be about: everything, or one of the modules in use. { { id or false, title }, ... }
function A.Scopes()
	local out = { { false, L["Everything I sell"] } }
	for _, m in ipairs(ns.ActiveModules()) do
		if m.offer then out[#out + 1] = { m.id, ns.Tr and ns.Tr(tostring(m.title or m.id)) or tostring(m.title or m.id) } end
	end
	return out
end
function A.ScopeTitle(id)
	for _, s in ipairs(A.Scopes()) do
		if s[1] == (id or false) then return s[2] end
	end
	return tostring(id)
end
-- An advert goes out when it is switched on and what it is about is on sale right now. So with a portal advert
-- and an enchanting advert saved, selling only portals today sends only the portal one.
function A.Usable(ad)
	if not ad or ad.off then return false end
	return ns.Desk.Offer(ns.Lang(), ad.module) ~= ""
end
function A.SetScope(i, id)
	local ad = A.List()[i]
	if ad and ad.module ~= (id or nil) then ad.module, ad.sent, ad.leads = id or nil, 0, 0 end
end
function A.SetOn(i, on)
	local ad = A.List()[i]
	if ad then ad.off = (not on) or nil end
end

-- The offer as its items: cut at "," and ";" that are not inside brackets or a link.
function A.OfferItems(offer)
	local items, depth, start, i, n = {}, 0, 1, 1, #offer
	while i <= n do
		local c = offer:sub(i, i)
		if c == "|" and offer:sub(i + 1, i + 1) == "H" then
			local _, e = offer:find("|h.-|h", i + 2)
			i = e or i
		elseif c == "(" or c == "[" then depth = depth + 1
		elseif c == ")" or c == "]" then depth = math.max(0, depth - 1)
		elseif (c == "," or c == ";") and depth == 0 then
			items[#items + 1] = { text = offer:sub(start, i - 1) }
			start = i + 1
		end
		i = i + 1
	end
	items[#items + 1] = { text = offer:sub(start) }
	return items
end

-- Fills `template` so that it fits in one chat line. When it is too long the last items of the offer are dropped
-- one by one, then the last links of the link tokens; a link is never cut. Returns the text and how many pieces
-- were left out. Text that still does not fit (a long advert of your own words) is returned whole: A.Send sends
-- it as several lines.
function A.Fit(template, vars, max)
	max = max or A.MAX
	local v = {}
	for k, x in pairs(vars or {}) do v[k] = x end
	local text = ns.Fill(template, v)
	local dropped = 0
	if #text <= max then return text, dropped end
	local offer = tostring(v.offer or "")
	while #text > max do
		local at
		local items = A.OfferItems(offer)
		if #items <= 1 then break end
		at = #offer - #items[#items].text - 1 -- the separator before the last item
		offer = offer:sub(1, at):gsub("%s+$", "")
		v.offer = offer
		dropped = dropped + 1
		text = ns.Fill(template, v)
	end
	local keys = {}
	for k, x in pairs(v) do
		if k ~= "offer" and type(x) == "string" and x:find("|H", 1, true) then keys[#keys + 1] = k end
	end
	table.sort(keys)
	local again = true
	while #text > max and again do
		again = false
		for _, k in ipairs(keys) do
			local atoms = T.atoms(v[k])
			if #atoms > 1 and #text > max then
				local parts = {}
				for i = 1, #atoms - 1 do parts[i] = atoms[i].text end
				v[k] = table.concat(parts, " ")
				dropped = dropped + 1
				again = true
				text = ns.Fill(template, v)
			end
		end
	end
	return text, dropped
end

-- The saved adverts, cleaned: at most 8, each { text = , channel = , sent = , leads = }.
function A.List()
	local db = ns.db
	if type(db.ads) ~= "table" then db.ads = {} end
	for i = #db.ads, 1, -1 do
		local ad = db.ads[i]
		if type(ad) ~= "table" or type(ad.text) ~= "string" or ad.text:gsub("%s", "") == "" then table.remove(db.ads, i) end
	end
	while #db.ads > A.MAX_ADS do table.remove(db.ads) end
	return db.ads
end
function A.Add(text, channel)
	local list = A.List()
	if #list >= A.MAX_ADS or type(text) ~= "string" or text:gsub("%s", "") == "" then return nil end
	list[#list + 1] = { text = text, channel = channel or ns.db.ad.channel or "trade", sent = 0, leads = 0 }
	return list[#list]
end
function A.Remove(i)
	local list = A.List()
	if list[i] then table.remove(list, i) end
	if (ns.db.ad.turn or 1) > #list then ns.db.ad.turn = 1 end
end
-- Changing the words starts its count again: the numbers belong to a text.
function A.SetText(i, text)
	local ad = A.List()[i]
	if not ad then return end
	if type(text) ~= "string" or text:gsub("%s", "") == "" then return A.Remove(i) end
	if ad.text ~= text then ad.text, ad.sent, ad.leads = text, 0, 0 end
end
function A.SetChannel(i, channel)
	local ad = A.List()[i]
	if ad and ad.channel ~= channel then ad.channel, ad.sent, ad.leads = channel, 0, 0 end
end

-- The advert whose turn it is: index and entry, or nil when none is saved (the "ad" message is used then).
-- Two ways to advertise (the Adverts tab):
--   "simple" (the default): one text, the things to include ticked, one channel; optionally one advert per thing,
--            sent in turn. Nothing to save or manage.
--   "own":   the saved adverts above, each with its own words, channel and subject.
function A.Mode()
	return #A.List() > 0 and "own" or "simple" -- the saved adverts; with none, the standard text
end
function A.SetMode(m) ns.db.ad.mode = (m == "own") and "own" or "simple" ns.db.ad.turn = 1 end
function A.Simple()
	local ad = ns.db.ad
	if type(ad.simple) ~= "table" then ad.simple = {} end
	if type(ad.simple.include) ~= "table" then ad.simple.include = {} end
	return ad.simple
end
-- The adverts of the simple way, made on the spot: { text = , module = id | set of ids | nil, channel = , made = true }.
function A.SimpleAds(lang)
	lang = lang or ns.Lang()
	local s, out = A.Simple(), {}
	local text = ns.Msg(ns.db.ad.key or "ad", lang)
	local channel = tostring(ns.db.ad.channel or "trade"):lower()
	local set, all, any = {}, true, false
	for _, sc in ipairs(A.Scopes()) do
		if sc[1] then
			if s.include[sc[1]] == false then all = false
			elseif ns.Desk.Offer(lang, sc[1]) ~= "" then
				set[sc[1]], any = true, true
				if s.split then out[#out + 1] = { text = text, module = sc[1], channel = channel, made = true } end
			end
		end
	end
	if not s.split and any then out[1] = { text = text, module = (not all) and set or nil, channel = channel, made = true } end
	return out
end
-- The adverts that can go out now, in order: saved ones that apply, or the simple ones.
function A.Ready()
	if A.Mode() == "simple" then return A.SimpleAds() end
	local out = {}
	for _, ad in ipairs(A.List()) do
		if A.Usable(ad) then out[#out + 1] = ad end
	end
	return out
end
-- The advert whose turn it is: its place among those that can go out, and the advert. Nil when none applies.
function A.Next()
	local list = A.Ready()
	if #list == 0 then return nil end
	local i = tonumber(ns.db.ad.turn) or 1
	if i < 1 or i > #list then i = 1 end
	return i, list[i]
end

-- The text that would be sent now. `template` = a text to try (the editor's preview); otherwise the saved advert
-- whose turn it is, or the "ad" message. Returns nil when there is nothing to sell; else text, dropped pieces.
function A.Text(lang, template, only)
	lang = lang or ns.Lang()
	if not template then
		local _, ad = A.Next()
		if not ad then return nil end -- nothing that applies now
		template, only = ad.text, ad.module
	end
	local v = A.Tokens(lang, only)
	if v.offer == "" then return nil end
	local text, dropped = A.Fit(template, v, A.MAX)
	return (text:gsub("[\r\n]+", " ")), dropped
end
-- The length of a text as it would go out, for the live count: bytes, and how many pieces had to be dropped.
function A.Measure(template, lang, only)
	local v = A.Tokens(lang or ns.Lang(), only)
	local text, dropped = A.Fit(template or "", v, A.MAX)
	return #text, dropped, text
end

-- The number of the channel whose name contains `word`, or nil.
local function channelId(word)
	if not GetChannelList then return nil end
	local list = { GetChannelList() }
	for i = 1, #list, 3 do
		local id, name = list[i], list[i + 1]
		if type(name) == "string" and name:lower():find(word, 1, true) then return id end
	end
	return nil
end

function A.SinceLast()
	return last and (GetTime() - last) or nil
end

-- Results. Saved adverts keep their own numbers; the plain "ad" message keeps them per channel in db.ad.results.
local function resultsOf(channel)
	local ad = ns.db.ad
	if type(ad.results) ~= "table" then ad.results = {} end
	if not ad.results[channel] then
		local n = 0
		for _ in pairs(ad.results) do n = n + 1 end
		if n >= 6 then ad.results = {} end
		ad.results[channel] = { sent = 0, leads = 0 }
	end
	return ad.results[channel]
end
-- sent, leads for saved advert i, or for the plain advert in `channel` (the current one by default).
function A.Results(i, channel)
	local r = i and A.List()[i] or resultsOf(channel or tostring(ns.db.ad.channel or "trade"):lower())
	if not r then return 0, 0 end
	return r.sent or 0, r.leads or 0
end
-- A new request: it belongs to the advert sent in the last three minutes, if any.
function A.Credit(now)
	now = now or GetTime()
	if not lastAd or now - lastAd.at > A.CREDIT then return false end
	local r = lastAd.ad or resultsOf(lastAd.channel)
	r.leads = (r.leads or 0) + 1
	return true
end

-- Sends the advert whose turn it is; A.Send(i) sends saved advert i now, whatever the turn (its turn is not used up).
function A.Send(i)
	local index, ad = A.Next()
	local text
	if i then
		index, ad = nil, A.List()[i]
		text = ad and A.Text(nil, ad.text, ad.module) or nil
	else
		text = A.Text()
	end
	if not text then ns.Print(L["Nothing to advertise: no service is ready."]) return false end
	if last and GetTime() - last < A.GUARD then return false end
	local where = tostring((ad and ad.channel) or ns.db.ad.channel or "trade"):lower()
	local pieces = T.split(text, A.MAX)
	local kind, id
	if where == "say" or where == "yell" then
		kind = where:upper()
	else
		kind, id = "CHANNEL", channelId(where) or channelId("commerce")
		if not id then
			ns.Print(L["You are not in a channel named '%s'. The advert was not sent."]:format(where))
			return false
		end
	end
	for _, piece in ipairs(pieces) do SendChatMessage(piece, kind, nil, id) end
	last = GetTime()
	local saved = ad and not ad.made and ad or nil
	local r = saved or resultsOf(where)
	r.sent = (r.sent or 0) + 1
	lastAd = { ad = saved, channel = where, at = last }
	if index then ns.db.ad.turn = index % math.max(1, #A.Ready()) + 1 end
	ns.Signal("DESK_CHANGED")
	return true
end

ns.Listen("READY", function()
	A.List()
	ns.Listen("NEW_REQUEST", function() A.Credit() end)
end)
