-- From a list to the auction house:
--   Auctionator: the list is made in its Shopping tab through Auctionator's own API (Auctionator.API.v1), each item
--     searched by its exact name with the amount still to buy. With the auction house open the search is started too:
--     a new list alone shows only when that tab is already in front (MultiSearchAdvanced brings it there).
--   TSM: TSM takes no list from another addon, so the search is shown ready to copy: "Name/exact/x4;Name/exact/x2"
--     ("/exact" and "/x<amount>" are TSM's own Shopping qualifiers).
--   any auction house window: a click on an item hands its link to the game as a shift-click would, and the open
--     auction house (Blizzard's, Auctionator's, TSM's) searches for it.
local ADDON, S = ...
local CALLER = "Shopper's BFF"

function S.HasAuctionator()
	local api = type(Auctionator) == "table" and type(Auctionator.API) == "table" and Auctionator.API.v1
	return type(api) == "table" and type(api.CreateShoppingList) == "function" and type(api.ConvertToSearchString) == "function"
end
function S.HasTSM() return type(TSM_API) == "table" end

-- What is still to buy: { { it = , name = , left = } }, or nil and "names" while the game still loads a name.
local function toBuy(list)
	local out = {}
	for _, it in ipairs(list.items or {}) do
		local have, done = S.State(list, it)
		if not done then
			local name = S.ItemName(it)
			if not name then return nil, "names" end
			out[#out + 1] = { it = it, name = name, left = math.max(1, (it.bring or it.count) - have) }
		end
	end
	return out
end

function S.AuctionatorName(list) return "BFF: " .. tostring(list.from or "?") end

-- Returns true and how many items went in, or false and why: "names" (wait a moment), "none" (all bought),
-- "error" (Auctionator refused).
function S.ToAuctionator(list)
	if not S.HasAuctionator() then return false, "error" end
	local buy, why = toBuy(list)
	if not buy then return false, why end
	if #buy == 0 then return false, "none" end
	local api, strings, terms = Auctionator.API.v1, {}, {}
	for i, b in ipairs(buy) do
		terms[i] = { searchString = b.name, isExact = true, quantity = b.left }
		local ok, s = pcall(api.ConvertToSearchString, CALLER, terms[i])
		if not ok or type(s) ~= "string" then return false, "error" end
		strings[i] = s
	end
	if not pcall(api.CreateShoppingList, CALLER, S.AuctionatorName(list), strings) then return false, "error" end
	if S.AtAH() and type(api.MultiSearchAdvanced) == "function" then pcall(api.MultiSearchAdvanced, CALLER, terms) end
	return true, #strings
end

-- The TSM Shopping search for what is still to buy, or nil and why ("names", "none").
function S.TSMText(list)
	local buy, why = toBuy(list)
	if not buy then return nil, why end
	if #buy == 0 then return nil, "none" end
	local parts = {}
	for i, b in ipairs(buy) do parts[i] = b.name .. "/exact/x" .. b.left end
	return table.concat(parts, ";")
end

-- Is an auction house window open?
function S.AtAH()
	for _, f in ipairs({ AuctionFrame, AuctionHouseFrame }) do
		if type(f) == "table" and f.IsShown and f:IsShown() then return true end
	end
	return false
end
-- Search the open auction house for this item, the way a shift-click on its link does.
function S.Search(it)
	local link = S.ItemLink(it)
	if not link then return false end
	local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
	if insert then pcall(insert, link) end
	-- Blizzard's own window only fills in the name: start its search too
	if BrowseName and BrowseName.IsVisible and BrowseName:IsVisible() and AuctionFrameBrowse_Search then pcall(AuctionFrameBrowse_Search) end
	return true
end
