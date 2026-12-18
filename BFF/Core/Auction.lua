-- The auction house, for anything in BFF that has materials to buy: what a thing costs, and a search for a whole list.
-- With Auctionator loaded (its public API, Auctionator.API.v1):
--   at the auction house the list is searched at once, on Auctionator's Shopping tab (MultiSearchAdvanced opens it);
--   anywhere else the list is saved there under the customer's name, and searched by itself the next time you open
--   the auction house (within half an hour).
-- Without it: the first thing missing is searched in the game's own window.
-- A list saved for a customer is taken out of Auctionator again when their conversation closes or their order
-- leaves the Desk (A.Drop): only lists made here, by the name they were made under.
-- Nothing here buys anything. Every call into another addon is guarded.
local ADDON, ns = ...
local A = {}
ns.Auction = A
local CALLER = ADDON or "BFF"
A.KEEP = 1800 -- seconds a list waits for the auction house to open

local function api()
	local a = rawget(_G, "Auctionator")
	a = type(a) == "table" and type(a.API) == "table" and a.API.v1
	return type(a) == "table" and a or nil
end
function A.HasAuctionator()
	local a = api()
	return a ~= nil and type(a.CreateShoppingList) == "function" and type(a.ConvertToSearchString) == "function"
end
-- What one of it costs in copper by Auctionator's last scan, or nil.
function A.Price(id)
	local a = api()
	if not (a and type(a.GetAuctionPriceByItemID) == "function" and tonumber(id)) then return nil end
	local ok, copper = pcall(a.GetAuctionPriceByItemID, CALLER, tonumber(id))
	copper = ok and tonumber(copper) or nil
	return copper and copper > 0 and copper or nil
end
function A.IsOpen()
	for _, name in ipairs({ "AuctionFrame", "AuctionHouseFrame" }) do
		local f = rawget(_G, name)
		if type(f) == "table" and f.IsShown and f:IsShown() then return true end
	end
	return false
end

-- The game's own window: a shift-click on the link fills in the name, then the search is started.
local function browse(it)
	local link = ns.Mats and ns.Mats.ItemLink(it.id)
	local insert = (type(ChatFrameUtil) == "table" and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
	if not (link and insert) then return false end
	pcall(insert, link)
	if BrowseName and BrowseName.IsVisible and BrowseName:IsVisible() and AuctionFrameBrowse_Search then pcall(AuctionFrameBrowse_Search) end
	return true
end
local function termsOf(list)
	local terms = {}
	for _, it in ipairs(list or {}) do
		local name = (it.id and ns.Mats and ns.Mats.ItemName(it.id)) or it.name
		if type(name) ~= "string" or name == "" or name:find("^#") then return nil end
		terms[#terms + 1] = { searchString = name, isExact = true, quantity = math.max(1, tonumber(it.count) or 1) }
	end
	return terms
end
local function search(terms)
	local a = api()
	if a and type(a.MultiSearchAdvanced) == "function" and pcall(a.MultiSearchAdvanced, CALLER, terms) then return true end
	if a and type(a.MultiSearchExact) == "function" then
		local names = {}
		for i, t in ipairs(terms) do names[i] = t.searchString end
		return (pcall(a.MultiSearchExact, CALLER, names))
	end
	return false
end

-- list = { { id = , name = , count = } }, title = whom it is for. Returns what happened:
--   "search"  Auctionator is searching it now        "list"   saved in Auctionator, searched when the house opens
--   "browse"  the first one searched, no Auctionator "none"   nothing in the list
--   "names"   the game is still loading a name: press again in a moment
--   "closed"  no Auctionator and no auction house open        "error"  Auctionator refused it
-- key: the customer it is for; their list goes when their conversation or their order does.
function A.Buy(title, list, key)
	if type(list) ~= "table" or #list == 0 then return "none" end
	local terms = termsOf(list)
	if not terms then return "names" end
	if A.IsOpen() then
		A.waiting = nil
		if search(terms) then return "search" end
		return browse(list[1]) and "browse" or "error"
	end
	if not A.HasAuctionator() then return "closed" end
	local a, strings = api(), {}
	for i, t in ipairs(terms) do
		local ok, s = pcall(a.ConvertToSearchString, CALLER, t)
		if not ok or type(s) ~= "string" then return "error" end
		strings[i] = s
	end
	local name = "BFF: " .. tostring(title or "?")
	if not pcall(a.CreateShoppingList, CALLER, name, strings) then return "error" end
	A.waiting = { terms = terms, at = GetTime and GetTime() or 0, key = key }
	if key then
		local made = A.made()
		-- had: they have an order on the Desk now, so the list goes with it; else with their conversation only
		local t = ns.Desk and ns.Desk.FindByUnitName(key)
		made[name] = { key = key, had = (t ~= nil and t.stage ~= "done") or nil }
	end
	return "list", name
end

-- The lists made here that are still in Auctionator: [name] = { key = , had = }. Kept over a /reload, so a list of
-- yesterday's customer is cleared too.
function A.made()
	if not ns.db then return {} end
	if type(ns.db.shopLists) ~= "table" then ns.db.shopLists = {} end
	return ns.db.shopLists
end
-- Auctionator's public API makes lists and has nothing to delete one; its own list manager does (the API uses it
-- to replace a list). Guarded: if it is not there, the list simply stays.
local function delete(name)
	local a = rawget(_G, "Auctionator")
	local m = type(a) == "table" and type(a.Shopping) == "table" and a.Shopping.ListManager
	if type(m) ~= "table" or type(m.Delete) ~= "function" or type(m.GetIndexForName) ~= "function" then return false end
	local ok, at = pcall(m.GetIndexForName, m, name)
	if not ok or at == nil then return ok end -- gone already (deleted by hand)
	return (pcall(m.Delete, m, name))
end
-- This customer's lists out of Auctionator, and no search waiting for the auction house any more.
function A.Drop(key)
	if not key then return end
	if A.waiting and A.waiting.key == key then A.waiting = nil end
	local made = A.made()
	for name, m in pairs(made) do
		if type(m) ~= "table" or m.key == key then
			if delete(name) then made[name] = nil end
		end
	end
end
-- Orders that left the Desk (dismissed, done, run out) take their list along.
function A.Sweep()
	if not (ns.db and type(ns.db.shopLists) == "table" and next(ns.db.shopLists)) or not ns.Desk then return end
	local gone = {}
	for _, m in pairs(ns.db.shopLists) do
		if type(m) == "table" and m.had and m.key then
			local t = ns.Desk.FindByUnitName(m.key)
			if not t or t.stage == "done" then gone[m.key] = true end
		end
	end
	for key in pairs(gone) do A.Drop(key) end
end

ns.Listen("DESK_CHANGED", function() A.Sweep() end)
ns.Listen("READY", function()
	pcall(ns.On, "AUCTION_HOUSE_SHOW", function()
		local w = A.waiting
		A.waiting = nil
		if not w or (GetTime and GetTime() or 0) - w.at > A.KEEP then return end
		-- Auctionator builds its tabs on the same event: give it a moment
		C_Timer.After(0.5, function() if A.IsOpen() then search(w.terms) end end)
	end)
end)
