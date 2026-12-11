-- Crafter's BFF: plugs every profession (but Enchanting) into the BFF core through one module.
local ADDON, X = ...
local BFF = BFF
local L = BFF.L
local call = X.call
local Pr = BFF.Pricing

BFF.AddStrings("frFR", {
	["Professions"] = "Métiers", ["Craft?"] = "Fabrication ?",
	["Open trade with %s"] = "Ouvrir un échange avec %s", ["Give %s to %s"] = "Donner %s à %s",
	["Craft %d x %s for %s"] = "Fabriquer %d x %s pour %s", ["they bring: %s"] = "le client apporte : %s",
	["Trade with %s: %s"] = "Échange avec %s : %s", ["Trade open with %s"] = "Échange ouvert avec %s",
	["Open one of your profession windows once so BFF can read your recipes."] = "Ouvrez une fois une fenêtre de métier pour que BFF puisse lire vos recettes.",
	["%d recipes read from %d professions."] = "%d recettes lues dans %d métiers.",
	["ready"] = "prêt",
})

local ICON_TRADE = "Interface\\Icons\\INV_Misc_Coin_02"

local function verdict(line)
	if line.module ~= X.MODULE then return "unknown" end
	if not line.item then return (X.has and X.has[line.service]) and "ready" or "unknown" end
	local e = X.recipe(line.item)
	if not e or X.db().off[line.item] then return "unknown" end
	local need = X.left(line)
	local have = (e.item and X.count(e.item)) or 0
	local how = X.how(line)
	if how == "theirs" then
		have = math.min(have, line.made or 0)
		if have < need and X.cooldownLeft(e.key) then return "cooldown" end
		return "ready"
	end
	if have >= need then return "ready" end
	if X.cooldownLeft(e.key) then return "cooldown" end
	local can = X.canMake(e)
	if can == nil then return "ready" end -- reagents not read yet: the book knows the recipe, that is all we can say
	return can >= math.ceil((need - have) / e.makes) and "ready" or "materials"
end
X.verdict = verdict

-- The price of one piece of this line, when it is not simply the profession's price mode.
local function priceOf(line)
	local e = line.item and X.recipe(line.item)
	if not e then return nil end
	local d, svc, how = X.db(), X.price(line.service), X.how(line)
	if how == "theirs" then
		local fee = d.fee[e.key]
		if fee and fee > 0 then return { mode = "mats_fee", amount = fee } end
		if svc.mode == "mats_tip" or svc.mode == "mats_fee" or svc.mode == "free" then return nil end
		return { mode = "mats_tip" }
	end
	if how == "stock" then
		local p = (e.item and d.shelf[e.item] and d.shelf[e.item].price) or d.price[e.key]
		if p and p > 0 then return { mode = "fixed", amount = p } end
		if svc.mode == "fixed" or svc.mode == "fixed_tip" then return nil end
	end
	local own = d.price[e.key]
	if own and own > 0 then return { mode = "fixed", amount = own } end
	if svc.mode == "free" or svc.mode == "tips" then return nil end
	-- my materials without a typed price: the material cost of one piece plus the profession's fee
	local cost = X.matCost(e)
	local fee = svc.mode == "own_mats" and (svc.amount or 0) or 0
	if cost then return { mode = "fixed", amount = math.ceil(cost / e.makes) + fee } end
	return { mode = "own_mats", amount = fee }
end
X.priceOf = priceOf

local function nameOf(line)
	local e = line.item and X.entry(line.item)
	return (e and e.name) or line.label
end
function X.describe(line, lang)
	local name = nameOf(line)
	if not name then
		local pid = X.has and X.has[line.service]
		return (pid and X.profTitle(pid, nil, lang) or line.service):lower()
	end
	return ((line.qty or 1) > 1 and (line.qty .. " x ") or "") .. name
end
local function short(line, lang)
	local e = line.item and X.entry(line.item)
	if not line.item then
		local pid = X.has and X.has[line.service]
		return X.profInfo(pid).icon, (pid and X.profTitle(pid) or "") .. " ?"
	end
	local label = X.describe(line, lang)
	if e and e.id and BFF.GivesSkill and BFF.GivesSkill(e.id) then label = label .. " " .. BFF.SKILL_UP end
	return X.icon(e or { prof = tonumber((line.item:match("^(%d+):"))) }), line.guess and (label .. " ?") or label
end

-- The next step for this ticket:
--   hand over what is made / in stock (a trade), else craft (our own "craft" action: its click starts the craft),
--   else, for a their-materials order, open a trade so they can put the materials in.
local function step(t)
	local l = X.linesOf(t)[1]
	if not l then return nil end
	local e = X.recipe(l.item)
	if not e then return nil end
	local icon, how, need = X.icon(e), X.how(l), X.left(l)
	if TradeFrame and TradeFrame.IsShown and TradeFrame:IsShown() then
		local check = X.tradeCheck(t)
		return { kind = "idle", icon = icon, text = L["Trade with %s: %s"]:format(t.short, check.any and X.checkText(check) or X.describe(l, BFF.Lang())) }
	end
	local have = (e.item and X.count(e.item)) or 0
	if how == "theirs" then have = math.min(have, l.made or 0) end
	if have >= need then
		return { kind = "trade", icon = icon, service = l.service, text = L["Give %s to %s"]:format(need .. " x " .. e.name, t.short) }
	end
	local crafts = math.ceil((need - have) / e.makes)
	local c = X.check(e, crafts)
	if c.ok then
		return { kind = "craft", icon = icon, service = l.service, recipe = e.key, count = crafts,
			text = L["Craft %d x %s for %s"]:format(crafts, e.name, t.short), click = function() return X.Craft(e, crafts) end }
	end
	if how == "theirs" and not c.cooldown then
		local check = X.tradeCheck(t, {})
		return { kind = "trade", icon = ICON_TRADE, service = l.service,
			text = L["Open trade with %s"]:format(t.short) .. "  -  " .. L["they bring: %s"]:format(X.names(check.missing)) }
	end
	return nil
end

-- The trade completed: what we handed over closes lines. What they handed over is kept by the core (Mats.lua).
local function onTradeGiven(t, given)
	local left = {}
	for id, n in pairs(given or {}) do left[id] = n end
	for _, l in ipairs(t.lines) do
		local e = l.module == X.MODULE and not l.done and l.item and X.recipe(l.item)
		local n = e and e.item and left[e.item]
		if n and n > 0 then
			local take = math.min(n, X.left(l))
			left[e.item] = n - take
			l.given = (l.given or 0) + take
			l.made = math.max(0, (l.made or 0) - take)
			X.db().done[e.key] = (X.db().done[e.key] or 0) + take
			local s = X.db().shelf[e.item]
			if s then s.sold = (s.sold or 0) + take end
			if l.given >= (l.qty or 1) then l.done = true end
		end
	end
	X.tradeIn = {}
end

-- "transmute: arcanite ready": this character's tracked cooldowns that are off, for {cooldowns} in the advert.
function X.cooldownToken(lang)
	local names = {}
	for _, c in ipairs(X.cooldowns()) do
		if c.mine and c.left <= 0 and #names < 3 then names[#names + 1] = c.name end
	end
	if #names == 0 then return "" end
	return table.concat(names, ", ") .. (lang == "fr" and " prêt" or " ready")
end

-- "alchemy (your mats, tips welcome)"
local function offer(lang)
	local parts = {}
	for _, s in ipairs(X.services) do
		if BFF.Desk.Sells(s.id) then
			parts[#parts + 1] = X.profTitle(s.prof, nil, lang):lower() .. " (" .. Pr.phrase(X.price(s.id), lang) .. ")"
		end
	end
	return table.concat(parts, ", ")
end

local function pageStatus()
	local n = X.total()
	if n == 0 then return L["Open one of your profession windows once so BFF can read your recipes."] end
	return L["%d recipes read from %d professions."]:format(n, #X.myProfs())
end

local MODULE = {
	id = X.MODULE,
	title = L["Professions"],
	pageOrder = 60,
	usable = function() return X.total() > 0 end,
	services = X.services,
	-- every profession, for a community's "what we cover"; cooking, first aid and smelting are not missed when nobody has them
	catalogue = function()
		local out = {}
		for _, pid in ipairs({ 171, 164, 202, 165, 197, 185, 129, 186 }) do
			local p = X.PROFS[pid]
			out[#out + 1] = { id = p.service, title = X.profTitle(pid), icon = p.icon, gap = not (pid == 185 or pid == 129 or pid == 186) }
		end
		return out
	end,
	parseOpts = function() return { profBook = X.book(), profServices = X.has or {} } end,
	verdict = verdict,
	priceOf = priceOf,
	needsAnswer = function(line) return line.module == X.MODULE and line.item == nil and "whatCraft" or false end,
	-- "Share my setup": per recipe what is offered, the fee, the price and whose materials; shelf prices, typed
	-- costs and the switches. Not the recipe books, the orders or the counts.
	exportSettings = function()
		local d, out = X.db(), {}
		for _, k in ipairs({ "off", "fee", "price", "way", "cost", "opt" }) do out[k] = d[k] end
		out.shelf = {}
		for id, s in pairs(d.shelf) do
			if type(s) == "table" and s.price then out.shelf[id] = { price = s.price } end
		end
		return out
	end,
	importSettings = function(t)
		local d = X.db()
		for _, k in ipairs({ "off", "fee", "price", "way", "cost", "opt" }) do
			if type(t[k]) == "table" then d[k] = t[k] end
		end
		for id, s in pairs(type(t.shelf) == "table" and t.shelf or {}) do
			if type(s) == "table" and tonumber(s.price) then
				d.shelf[id] = type(d.shelf[id]) == "table" and d.shelf[id] or {}
				d.shelf[id].price = tonumber(s.price)
			end
		end
		if X.forget then X.forget() end
	end,
	effort = function(line)
		local e = line.item and X.recipe(line.item)
		return e and (20 + 3 * math.ceil((line.qty or 1) / e.makes)) or 30
	end,
	describe = X.describe,
	short = short,
	step = step,
	tradeItems = X.tradeItems,
	onTradeGiven = onTradeGiven,
	offer = offer,
	tokens = function(lang, t)
		local l = t and X.linesOf(t)[1]
		return { cooldowns = X.cooldownToken(lang), craft = l and X.describe(l, lang) or nil }
	end,
	-- for the advert builder: every recipe of every profession, to put one item in an advert as a link
	adItems = function()
		local out = {}
		for _, pid in ipairs(X.myProfs()) do
			local g = { title = X.profTitle(pid), items = {} }
			for _, e in ipairs(X.own(pid)) do g.items[#g.items + 1] = { name = e.name, link = function() return X.link(e) end } end
			table.sort(g.items, function(a, b) return tostring(a.name) < tostring(b.name) end)
			if #g.items > 0 then out[#out + 1] = g end
		end
		return out
	end,
	pageMinH = 440,
	pageStatus = pageStatus,
	Craft = X.Craft, Queue = X.queue, Shelf = X.shelf, Cooldowns = X.cooldowns, TradeCheck = X.tradeCheck, Ranked = X.ranked,
	AddOrder = X.AddOrder, Scan = X.Scan, MSG_ROWS = X.MSG_ROWS,
}
X.module = MODULE
X.step, X.onTradeGiven = step, onTradeGiven
X.refreshServices()

-- Two things the core does not do yet (see the report: "Core changes needed"). Both are wrapped here so the
-- module works today; each wrap steps aside once the core does it itself.
-- 1. An action with a click function (our "craft") is run by the one-key button's click.
if BFF.Desk and BFF.Desk.ClickAction and not BFF.Desk.runsActionClick then
	local orig = BFF.Desk.ClickAction
	BFF.Desk.ClickAction = function(a, ...)
		if a and a.kind == "craft" and type(a.click) == "function" then pcall(a.click, a) end
		return orig(a, ...)
	end
end
-- 2. {cooldowns} in any message template (the advert is filled with {offer} only).
if BFF.Fill and not BFF.fillsModuleTokens then
	local fill = BFF.Fill
	BFF.Fill = function(template, vars, ...)
		if type(template) == "string" and template:find("{cooldowns}", 1, true) and not (vars and vars.cooldowns) then
			local v = {}
			for k, x in pairs(vars or {}) do v[k] = x end
			v.cooldowns = X.cooldownToken(BFF.Lang())
			vars = v
		end
		return fill(template, vars, ...)
	end
end

BFF.Listen("NEW_REQUEST", function(t) pcall(X.countRequest, t) end)

-- Our own event frame: registering an event the client does not have throws, so each is tried on its own.
if CreateFrame then
	local frame = CreateFrame("Frame")
	local function bags()
		X.notices()
		if BFF.UI and BFF.UI.Refresh then pcall(BFF.UI.Refresh) end
	end
	local function login()
		X.forget()
		local _, c = X.acct()
		c.seen = X.now()
		X.checkCooldowns()
		if C_Timer and C_Timer.NewTicker then
			C_Timer.NewTicker(30, function() pcall(X.checkCooldowns) pcall(X.notices) end)
		end
	end
	local handlers = {
		TRADE_SKILL_SHOW = X.scanSoon, TRADE_SKILL_LIST_UPDATE = X.scanSoon, TRADE_SKILL_DATA_SOURCE_CHANGED = X.scanSoon,
		TRADE_SKILL_UPDATE = X.scanSoon, NEW_RECIPE_LEARNED = X.Learned,
		UNIT_SPELLCAST_SUCCEEDED = X.onCast, BAG_UPDATE_DELAYED = bags, PLAYER_LOGIN = login,
		TRADE_SHOW = X.onTradeShow, TRADE_TARGET_ITEM_CHANGED = X.onTradeItems, TRADE_PLAYER_ITEM_CHANGED = X.onTradeItems,
		TRADE_ACCEPT_UPDATE = X.onTradeItems,
		UI_INFO_MESSAGE = function(a, b)
			local msg = type(b) == "string" and b or a
			if msg == (ERR_TRADE_COMPLETE or "Trade complete.") then
				X.readTrade()
				local given = {}
				for id, n in pairs(X.tradeOut) do given[id] = n end
				if X.tradePartner then X.onTradeDone(X.tradePartner, given) end
			end
		end,
	}
	for event in pairs(handlers) do pcall(frame.RegisterEvent, frame, event) end
	frame:SetScript("OnEvent", function(_, event, ...)
		if BFF.off then return end -- switched off on this character
		local ok, err = pcall(handlers[event], ...)
		if not ok and geterrorhandler then geterrorhandler()(err) end
	end)
end
