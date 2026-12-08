-- Prices. Not everything has a fixed price: each service has a pricing mode, and the wording, the quote and the
-- payment check follow from it. Pure Lua. Money is in copper.
local ADDON, ns = ...
local Pr = {}
ns.Pricing = Pr

-- mode        what the customer must pay            example wording
-- free        nothing                               "free"
-- tips        nothing; a tip is welcome             "tips welcome"
-- fixed       amount                                "20s"
-- fixed_tip   amount; a tip on top is welcome       "20s + tip if you like"
-- mats_tip    brings the materials; tip welcome     "your mats, tips welcome"
-- mats_fee    brings the materials, pays amount     "your mats + 50s"
-- own_mats    we supply: material cost + amount     "my mats: 4g 50s"
Pr.MODES = { "free", "tips", "fixed", "fixed_tip", "mats_tip", "mats_fee", "own_mats" }
local VALID = {}
for _, m in ipairs(Pr.MODES) do VALID[m] = true end
function Pr.isMode(m) return VALID[m] == true end

local COIN = {
	en = { "g", "s", "c" },
	fr = { "po", "pa", "pc" },
}
-- 12050 -> "1g 20s 50c" ("1po 20pa 50pc" in French). Zero parts are left out; 0 -> "0c".
function Pr.money(copper, lang)
	local c = COIN[lang] or COIN.en
	copper = math.max(0, math.floor(tonumber(copper) or 0))
	local g, s, k = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = g .. c[1] end
	if s > 0 then parts[#parts + 1] = s .. c[2] end
	if k > 0 or #parts == 0 then parts[#parts + 1] = k .. c[3] end
	return table.concat(parts, " ")
end

-- "1g 20s", "20s", "150" (copper), "1.5g", "2po 50pa" -> copper, or nil when the text is not an amount.
function Pr.parseMoney(text)
	local t = tostring(text or ""):lower():gsub(",", ".")
	if t:match("^%s*%d+%s*$") then return tonumber(t:match("%d+")) end
	local total, found = 0, false
	for num, unit in t:gmatch("(%d+%.?%d*)%s*(%a+)") do
		local mult = (unit == "g" or unit == "po" or unit == "gold") and 10000
			or (unit == "s" or unit == "pa" or unit == "silver") and 100
			or (unit == "c" or unit == "pc" or unit == "copper") and 1
		if not mult then return nil end
		total, found = total + tonumber(num) * mult, true
	end
	if not found then return nil end
	return math.floor(total + 0.5)
end

local WORDS = {
	en = { free = "free", tips = "tips welcome", tip = "tip if you like", mats = "your mats", mine = "my mats", cost = "cost" },
	fr = { free = "gratuit", tips = "pourboire bienvenu", tip = "pourboire si vous voulez", mats = "vos compos", mine = "mes compos", cost = "prix des compos" },
}
-- Own wording per language: Pr.setWords("en", { tip = "tip if you want" }).
function Pr.setWords(lang, map)
	for k, v in pairs(map) do
		if WORDS[lang] and WORDS[lang][k] and type(v) == "string" and v ~= "" then WORDS[lang][k] = v end
	end
end

-- Price levels by place. db.place = { inCity = "low"|"normal"|"high", outside = ..., low = -20, high = 25 }: in a
-- major city and outside it the amounts of every price move by the level's percentage. A price that was already
-- moved (a frozen quote, a customer's discount) carries placed = true and is left alone.
Pr.LEVELS = { "low", "normal", "high" }
Pr.LEVEL_DEFAULT = { low = -20, high = 25 }
function Pr.place()
	local db = ns.db
	if not db then return {} end
	if type(db.place) ~= "table" then db.place = {} end
	return db.place
end
function Pr.percentOf(level)
	if level ~= "low" and level ~= "high" then return 0 end
	local v = tonumber(Pr.place()[level])
	if not v then v = Pr.LEVEL_DEFAULT[level] end
	return math.max(-90, math.min(500, v))
end
-- The level in force where we stand, and its percentage.
function Pr.level()
	local pl = Pr.place()
	local inCity = ns.Place and ns.Place.InCity()
	local level = inCity and pl.inCity or (inCity == false and pl.outside) or nil
	if level ~= "low" and level ~= "high" then level = "normal" end
	return level, Pr.percentOf(level)
end
-- An amount moved by the level: whole silver above one silver, never below one copper for a price that had one.
function Pr.scale(amount)
	amount = math.max(0, tonumber(amount) or 0)
	local _, pct = Pr.level()
	if pct == 0 or amount == 0 then return amount end
	local v = amount * (100 + pct) / 100
	if v >= 100 then v = math.floor(v / 100 + 0.5) * 100 else v = math.floor(v + 0.5) end
	return math.max(1, v)
end
function Pr.amount(cfg)
	local amount = math.max(0, tonumber(cfg and cfg.amount) or 0)
	if cfg and cfg.placed then return amount end
	return Pr.scale(amount)
end

-- What the customer must pay for qty of something priced by cfg = { mode = , amount = }. cost = our material cost
-- per piece (own_mats only). Tips are never part of it.
function Pr.required(cfg, qty, cost)
	qty = math.max(1, tonumber(qty) or 1)
	local amount = Pr.amount(cfg)
	local mode = cfg and cfg.mode
	if mode == "fixed" or mode == "fixed_tip" or mode == "mats_fee" then return amount * qty end
	if mode == "own_mats" then return (amount + math.max(0, tonumber(cost) or 0)) * qty end
	return 0
end

-- Does the customer bring the materials in this mode?
function Pr.customerMats(cfg)
	return cfg ~= nil and (cfg.mode == "mats_tip" or cfg.mode == "mats_fee")
end

-- The price as we say it: "20s + tip if you like".
-- `service` (optional) is the service id: when the player typed their own wording for it (db.phrases[service] =
-- { en = , fr = }), that is what is said; "{price}" in it becomes the amount. Without the id it is found from the
-- price table itself (ns.db.prices[service] == cfg) or from cfg.service (a frozen quote).
function Pr.phrase(cfg, lang, qty, cost, service)
	local w = WORDS[lang] or WORDS.en
	local mode = cfg and cfg.mode or "tips"
	local need = Pr.required(cfg, qty, cost)
	local own = mode ~= "free" and Pr.ownPhrase(service or Pr.serviceOf(cfg), lang)
	-- a customer with a discount only hears the own wording when it takes the amount from {price}
	if own and cfg.discount and not own:find("{price}", 1, true) then own = nil end
	if own then return (own:gsub("{price}", (Pr.money(need, lang):gsub("%%", "%%%%")))) end
	if mode == "free" then return w.free end
	if mode == "tips" then return w.tips end
	if mode == "fixed" then return Pr.money(need, lang) end
	if mode == "fixed_tip" then return Pr.money(need, lang) .. " + " .. w.tip end
	if mode == "mats_tip" then return w.mats .. ", " .. w.tips end
	if mode == "mats_fee" then return w.mats .. " + " .. Pr.money(need, lang) end
	if mode == "own_mats" then
		if cost then return w.mine .. ": " .. Pr.money(need, lang) end
		return w.mine .. ": " .. w.cost .. " + " .. Pr.money(Pr.required({ mode = "fixed", amount = cfg.amount, placed = cfg.placed }, qty), lang)
	end
	return w.tips
end

-- After a trade: how does what was paid compare with what was due?
--   status "paid"    the required part is covered; tip = what came on top
--          "short"   less than required; missing = the rest. The only status that counts as unpaid.
--          "tipped"  nothing was required and something came
--          "none"    nothing was required and nothing came: fine, never chased
function Pr.check(cfg, paid, qty, cost)
	paid = math.max(0, tonumber(paid) or 0)
	local need = Pr.required(cfg, qty, cost)
	if need > 0 then
		if paid >= need then return { status = "paid", required = need, tip = paid - need, missing = 0 } end
		return { status = "short", required = need, tip = 0, missing = need - paid }
	end
	return { status = paid > 0 and "tipped" or "none", required = 0, tip = paid, missing = 0 }
end

-- One quote for a mixed ticket. items = { { cfg = , qty = , cost = , label = "a portal to Stormwind" }, ... }.
-- Returns the total that must be paid and one readable line.
function Pr.quote(items, lang)
	local total, parts = 0, {}
	for _, it in ipairs(items) do
		total = total + Pr.required(it.cfg, it.qty, it.cost)
		local phrase = Pr.phrase(it.cfg, lang, it.qty, it.cost, it.service)
		parts[#parts + 1] = it.label and (it.label .. ": " .. phrase) or phrase
	end
	return total, table.concat(parts, "; ")
end

-- ---------------------------------------------------------------------------------------------
-- The player's own wording, prices per item, prices per customer, and the quote that stays fixed.
local function saved(name)
	local db = ns.db
	if not db then return nil end
	if type(db[name]) ~= "table" then db[name] = {} end
	return db[name]
end

-- Which service a price table belongs to.
function Pr.serviceOf(cfg)
	if type(cfg) ~= "table" then return nil end
	if cfg.service then return cfg.service end
	for id, c in pairs(ns.db and ns.db.prices or {}) do
		if c == cfg then return id end
	end
	return nil
end
function Pr.ownPhrase(service, lang)
	local all = service and ns.db and ns.db.phrases
	local p = all and all[service]
	local text = type(p) == "table" and p[lang == "fr" and "fr" or "en"]
	if type(text) == "string" and text:gsub("%s", "") ~= "" then return text end
	return nil
end
function Pr.setPhrase(service, lang, text)
	local all = saved("phrases")
	if not all or not service then return end
	text = type(text) == "string" and text:gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 120) or ""
	local p = all[service] or {}
	p[lang == "fr" and "fr" or "en"] = text ~= "" and text or nil
	all[service] = next(p) and p or nil
end

-- A different price for one item of a service (a city, a rank, an enchant, a potion): db.priceFor[service][item].
-- For modules that keep no price list of their own. nil = the service's price applies.
function Pr.override(service, item)
	local all = ns.db and ns.db.priceFor
	local per = all and service and all[service]
	local cfg = per and item ~= nil and per[item]
	if type(cfg) == "table" and VALID[cfg.mode] then return cfg end
	return nil
end
function Pr.setOverride(service, item, cfg)
	local all = saved("priceFor")
	if not all or not service or item == nil then return end
	local per = all[service] or {}
	per[item] = (type(cfg) == "table" and VALID[cfg.mode]) and { mode = cfg.mode, amount = tonumber(cfg.amount) or 0, first = cfg.first } or nil
	all[service] = next(per) and per or nil
end

-- The price for one customer: a tag can make it free or take a percentage off (see Core/Tags.lua). Returns cfg
-- itself when nothing applies, a changed copy otherwise.
function Pr.forCustomer(cfg, key)
	local deal = key and ns.Tags and ns.Tags.Deal(key)
	if not deal or type(cfg) ~= "table" then return cfg end
	if deal.kind == "free" then return { mode = "free", service = Pr.serviceOf(cfg) } end
	local pct = math.min(100, math.max(0, tonumber(deal.pct) or 0))
	local amount = Pr.amount(cfg)
	if deal.kind ~= "percent" or pct <= 0 or amount <= 0 then return cfg end
	return { mode = cfg.mode, amount = math.floor(amount * (100 - pct) / 100), first = cfg.first, service = Pr.serviceOf(cfg), discount = pct, placed = true }
end

-- The quote given to a customer stays what it was, even when the price list changes while they are on their way.
-- Pr.freeze(ticket) copies the price of every line that has none yet (t.quoted[lineIndex], also kept on the line);
-- a line whose item changed since (another city, another enchant) is quoted again.
function Pr.freeze(t, priceOf)
	if type(t) ~= "table" or type(t.lines) ~= "table" then return end
	priceOf = priceOf or (ns.Desk and ns.Desk.PriceOf)
	t.quoted = {}
	for i, l in ipairs(t.lines) do
		local q = l.quoted
		if not (q and q.item == l.item) then
			local cfg = priceOf and priceOf(l, t) or nil
			q = nil
			if type(cfg) == "table" then
				q = { item = l.item,
					cfg = { mode = cfg.mode, amount = Pr.amount(cfg), placed = true, first = cfg.first, discount = cfg.discount, service = Pr.serviceOf(cfg) or l.service } }
			end
			l.quoted = q
		end
		t.quoted[i] = q and q.cfg or nil
	end
end
function Pr.frozen(t, line)
	local q = line and line.quoted
	if q and q.item == line.item then return q.cfg end
	return nil
end
