-- The customer card in one line of the game's own tooltip: hover a player anywhere and see visits, what they
-- paid in total, their tags, what they owe (red) and whether they are blocked. Off with db.ui.tooltip = false.
local ADDON, ns = ...
local L = ns.L
local Tp = {}
ns.Tooltip = Tp

ns.AddStrings("frFR", {
	["%d visits"] = "%d visites", ["owes %s"] = "doit %s", ["blocked"] = "bloqué", ["paid %s"] = "a payé %s",
})

-- The line for a player, or nil when there is nothing to say (no card, never served, no tag, not blocked).
function Tp.Line(key)
	if not key or not ns.db then return nil end
	local c, blocked = ns.db.customers[key], ns.Customers.Blocked(key)
	if not c and not blocked then return nil end
	c = c or {}
	local parts = {}
	if (c.visits or 0) > 0 then parts[#parts + 1] = L["%d visits"]:format(c.visits) end
	if (c.paid or 0) > 0 then parts[#parts + 1] = L["paid %s"]:format(ns.Coins(c.paid)) end
	local tags = ns.Tags and ns.Tags.Text(key, true) or ""
	if tags ~= "" then parts[#parts + 1] = tags end
	if (c.owes or 0) > 0 then parts[#parts + 1] = "|cffff4c4c" .. L["owes %s"]:format(ns.Coins(c.owes)) .. "|r" end
	if blocked then parts[#parts + 1] = "|cffff4c4c" .. L["blocked"] .. "|r" end
	if #parts == 0 then return nil end
	return "|cff3fc7ebBFF|r  " .. table.concat(parts, "  ")
end

local function onUnit(tip)
	if not tip or not ns.db or ns.db.ui.tooltip == false then return end
	if tip ~= GameTooltip or not tip.GetUnit then return end
	local ok, _, unit = pcall(tip.GetUnit, tip)
	if not ok or type(unit) ~= "string" then return end
	local ok2, player = pcall(UnitIsPlayer, unit)
	if not ok2 or not player then return end
	local key = ns.Tags and ns.Tags.KeyOfUnit(unit) or ns.KeyOf((UnitName(unit)))
	if ns.Tags then pcall(ns.Tags.SeeUnit, unit, key) end
	local text = Tp.Line(key)
	if text then
		tip:AddLine(text, 1, 1, 1)
		tip:Show()
	end
end
Tp.OnUnit = onUnit

ns.Listen("READY", function()
	local hooked = false
	if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
		hooked = pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tip) pcall(onUnit, tip) end)
	end
	if not hooked and GameTooltip and GameTooltip.HookScript then
		pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tip) pcall(onUnit, tip) end)
	end
end)
