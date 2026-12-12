-- The auction house, for anything in BFF that has materials to buy: what a thing costs, and a search for a whole list.
-- With Auctionator loaded (its public API, Auctionator.API.v1):
--   at the auction house the list is searched at once, on Auctionator's Shopping tab (MultiSearchAdvanced opens it);
--   anywhere else the list is saved there under the customer's name, and searched by itself the next time you open
--   the auction house (within half an hour).
-- Without it: the first thing missing is searched in the game's own window.
-- Nothing here buys anything. Every call into another addon is guarded.
local ADDON, ns = ...
local A = {}
ns.Auction = A
local CALLER = "BFF"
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
function A.Buy(title, list)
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
	A.waiting = { terms = terms, at = GetTime and GetTime() or 0 }
	return "list", name
end

ns.Listen("READY", function()
	pcall(ns.On, "AUCTION_HOUSE_SHOW", function()
		local w = A.waiting
		A.waiting = nil
		if not w or (GetTime and GetTime() or 0) - w.at > A.KEEP then return end
		-- Auctionator builds its tabs on the same event: give it a moment
		C_Timer.After(0.5, function() if A.IsOpen() then search(w.terms) end end)
	end)
end)
