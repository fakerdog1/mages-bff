-- The action log: what the addon did, newest first. BFF.Log(kind, text) from anywhere. Kept for the session
-- (300 lines); with the option "keep the log" the last 100 are also saved between reloads.
local ADDON, ns = ...
local L = ns.L
local Lg = { KINDS = { "invite", "whisper", "party", "trade", "cast", "blocked", "error" }, MAX = 300, KEEP = 100 }
ns.LogBook = Lg
local isKind = {}
for _, k in ipairs(Lg.KINDS) do isKind[k] = true end
local ring = {} -- newest first

local function saveList()
	local db = ns.db
	if not db then return nil end
	if not db.logKeep then db.log = nil return nil end
	if type(db.log) ~= "table" then db.log = {} end
	return db.log
end

-- "13:44:07.512". The game's clock counts whole seconds; its stopwatch (debugprofilestop) counts far finer. The two
-- are set against each other once, so the time between two lines is right to the millisecond, and the time of day
-- to within a second.
local base
local function stamp()
	if not date then return "" end
	if not (debugprofilestop and time) then return date("%H:%M:%S") end
	local run = debugprofilestop() / 1000
	base = base or (time() - run)
	local now = base + run
	return date("%H:%M:%S", math.floor(now)) .. (".%03d"):format(math.floor((now % 1) * 1000))
end
function ns.Log(kind, text)
	if type(text) ~= "string" or text == "" then return end
	kind = isKind[kind] and kind or "error"
	local e = { at = (time and time()) or 0, clock = stamp(), kind = kind, text = text:sub(1, 200) }
	table.insert(ring, 1, e)
	while #ring > Lg.MAX do table.remove(ring) end
	local kept = saveList()
	if kept then
		table.insert(kept, 1, { at = e.at, clock = e.clock, kind = e.kind, text = e.text })
		while #kept > Lg.KEEP do table.remove(kept) end
	end
	ns.Signal("LOG_CHANGED")
end

-- Entries newest first; kind = nil for all of them.
function Lg.List(kind)
	if not kind then return ring end
	local out = {}
	for _, e in ipairs(ring) do
		if e.kind == kind then out[#out + 1] = e end
	end
	return out
end
function Lg.Count() return #ring end
-- The log as plain text, newest first, one line each: "13:44:07  invite  Invited Anna  (0.1 ms after their message)".
-- Colour codes and links are reduced to their text, so it can be pasted anywhere.
function Lg.Text(kind)
	local out = {}
	for i, e in ipairs(Lg.List(kind)) do
		local text = tostring(e.text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|", "/")
		out[i] = ("%s  %s  %s"):format(tostring(e.clock or ""), tostring(e.kind or ""), text)
	end
	return table.concat(out, "\n")
end
function Lg.Clear()
	ring = {}
	if ns.db then ns.db.log = ns.db.logKeep and {} or nil end
	ns.Signal("LOG_CHANGED")
end
-- The option: keep the last 100 lines across reloads.
function Lg.SetKeep(on)
	ns.db.logKeep = on and true or nil
	if on then
		ns.db.log = {}
		for i = 1, math.min(#ring, Lg.KEEP) do ns.db.log[i] = ring[i] end
	else
		ns.db.log = nil
	end
end

local function wants(t)
	local parts = {}
	for _, l in ipairs((t and t.lines) or {}) do
		local m = ns.modules[l.module or ""]
		local ok, text = pcall(function() return m and m.describe and m.describe(l, ns.Lang()) end)
		parts[#parts + 1] = (ok and text) or tostring(l.service or "?")
	end
	return table.concat(parts, ", ")
end

ns.Listen("READY", function()
	local db = ns.db
	if db.logKeep and type(db.log) == "table" then
		for i = 1, math.min(#db.log, Lg.KEEP) do
			local e = db.log[i]
			if type(e) == "table" and type(e.text) == "string" then ring[#ring + 1] = e end
		end
	else
		db.log = nil
	end
	-- our own sending functions, wrapped: the originals still do the work
	local whisper, say = ns.Whisper, ns.GroupSay
	if whisper then
		ns.Whisper = function(name, text, ...)
			if type(text) == "string" and text ~= "" then ns.Log("whisper", L["To %s: %s"]:format(tostring(name), text)) end
			return whisper(name, text, ...)
		end
	end
	if say then
		ns.GroupSay = function(text, ...)
			local grouped = (IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid())
			if type(text) == "string" and text ~= "" and grouped then ns.Log("party", text) end
			return say(text, ...)
		end
	end
	local G, C = ns.Group, ns.Customers
	if G and G.Invite then
		local invite = G.Invite
		G.Invite = function(name, ...)
			local ok, why = invite(name, ...)
			local at = ns.heard and debugprofilestop and debugprofilestop() - ns.heard
			ns.heard = nil
			if ok then
				local line = L["Invited %s"]:format(tostring(name))
				if at and at >= 0 and at < 1000 then line = line .. "  (" .. L["%.1f ms after their message"]:format(at) .. ")" end
				if ns.Desk and ns.Desk.rush then Lg.rushed = line else ns.Log("invite", line) end
			else ns.Log("invite", L["Could not invite %s (%s)"]:format(tostring(name), tostring(why or "?"))) end
			return ok, why
		end
	end
	if C and C.Block then
		local block = C.Block
		C.Block = function(key, name, on, ...)
			ns.Log("blocked", (on and L["Blocked %s"] or L["Unblocked %s"]):format(tostring(name or key)))
			return block(key, name, on, ...)
		end
	end
	ns.Listen("NEW_REQUEST", function(t)
		if t and t.name then
			local why = ns.Desk.WhyNot and ns.Desk.WhyNot(t)
			ns.Log("invite", L["New request from %s: %s"]:format(t.name, wants(t)) .. (why and ("  (" .. why .. ")") or ""))
		end
		if Lg.rushed then ns.Log("invite", Lg.rushed) Lg.rushed = nil end
	end)
	ns.Listen("CUSTOMER_ACCEPTED", function(t)
		if t and t.name then ns.Log("invite", L["Took %s on: %s"]:format(t.name, wants(t))) end
	end)
	local lastPay = db.ledger[1]
	ns.Listen("LEDGER_CHANGED", function()
		local e = ns.db.ledger[1]
		if e and e ~= lastPay then
			ns.Log("trade", L["%s paid %s (%s)"]:format(tostring(e.name or e.key), ns.Coins(e.copper or 0), tostring(e.what or "")))
		end
		lastPay = e
	end)
	-- game events with a frame of our own, so a missing event in this client cannot stop the addon
	local f = CreateFrame("Frame")
	for _, ev in ipairs({ "TRADE_SHOW", "UNIT_SPELLCAST_SUCCEEDED", "UI_ERROR_MESSAGE" }) do pcall(f.RegisterEvent, f, ev) end
	f:SetScript("OnEvent", function(_, ev, a, b, c)
		if ev == "TRADE_SHOW" then
			local ok, who = pcall(UnitName, "NPC")
			ns.Log("trade", L["Trade opened with %s"]:format(ok and who or "?"))
		elseif ev == "UNIT_SPELLCAST_SUCCEEDED" then
			if a ~= "player" or not ns.Desk or #ns.Desk.Queue() == 0 then return end
			local ok, spell = pcall(GetSpellInfo, c)
			if ok and type(spell) == "string" then ns.Log("cast", spell) end
		elseif ev == "UI_ERROR_MESSAGE" then
			-- only while serving: "out of range", "not enough mana"... explain a key press that did nothing
			if type(b) == "string" and ns.Desk and #ns.Desk.Queue() > 0 then ns.Log("error", b) end
		end
	end)
end)

ns.AddStrings("frFR", {
	["To %s: %s"] = "À %s : %s",
	["Invited %s"] = "%s invité", ["%.1f ms after their message"] = "%.1f ms après son message",
	["Could not invite %s (%s)"] = "Impossible d'inviter %s (%s)",
	["%s is already in a group"] = "%s est déjà dans un groupe",
	["Blocked %s"] = "%s bloqué",
	["Unblocked %s"] = "%s débloqué",
	["New request from %s: %s"] = "Nouvelle demande de %s : %s",
	["Took %s on: %s"] = "%s pris en charge : %s",
	["%s paid %s (%s)"] = "%s a payé %s (%s)",
	["Trade opened with %s"] = "Échange ouvert avec %s",
})
