-- Connects the extra files to the mage module without touching Module.lua: each hook is taken only when the
-- module does not already do the thing itself, so nothing is done twice once Module.lua calls these directly.
--   priceOf      -> M.PriceOverride(line)             (own prices per city and per rank)
--   tokens       -> adds where = M.WhereToken(lang)   (the message token {where})
--   buildPage    -> M.AddMageTabExtras(parent, y)     ("Next to learn" and the buttons, at the foot of the right column)
local ADDON, M = ...
local BFF = BFF

local mod = BFF.modules and BFF.modules.mage
if not mod then return end

if not mod.priceOf then mod.priceOf = function(line) return M.PriceOverride(line) end end

local tokens = mod.tokens
mod.tokens = function(lang, ticket)
	local t = tokens and tokens(lang, ticket) or {}
	if type(t) == "table" and t.where == nil then t.where = M.WhereToken(lang) end
	return t
end

local buildPage, refreshPage = mod.buildPage, mod.refreshPage
if buildPage then
	mod.buildPage = function(f)
		buildPage(f)
		if M.tabExtras then return end -- Module.lua placed the block itself
		local holder = CreateFrame("Frame", nil, f)
		holder:SetPoint("TOPLEFT", f, "TOP", 10, -190)
		holder:SetPoint("BOTTOMRIGHT")
		M.AddMageTabExtras(holder, 0)
	end
	mod.refreshPage = function()
		if refreshPage then refreshPage() end
		if M.RefreshTabExtras then M.RefreshTabExtras() end
	end
end
