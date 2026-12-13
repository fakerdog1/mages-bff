local when, ns = ...
if when == "before" then
	-- Pro Enchanters leans on many game functions the stand-in does not have: any unknown plain
	-- function answers nothing (C_ tables stay unknown, so its own "is this there" checks hold).
	local known = { GetCurrentRegion = function() return 3 end, GetRealmName = function() return "Market" end,
		GetLocale = function() return "enUS" end, GetBuildInfo = function() return "1.16.1", "60001", "Dec 1 2026", 16001 end,
		UnitFactionGroup = function() return "Alliance", "Alliance" end, UnitRace = function() return "Human", "Human" end,
		UnitClass = function() return "Mage", "MAGE" end, UnitLevel = function() return 60 end, GetNumGroupMembers = function() return 0 end }
	known.Mixin = function(o, ...) for i = 1, select("#", ...) do for k, v in pairs((select(i, ...)) or {}) do o[k] = v end end return o end
	known.CreateFromMixins = function(...) return known.Mixin({}, ...) end
	known.CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGB = function() return r, g, b end, WrapTextInColorCode = function(_, t) return t end, GenerateHexColor = function() return "ffffffff" end } end
	known.hooksecurefunc = function() end
	known.securecallfunction = function(f, ...) return f(...) end
	known.geterrorhandler = function() return function() end end
	known.issecurevariable = function() return false end
	known.InCombatLockdown = function() return false end
	for _, n in ipairs({ "DEFAULT_CHAT_FRAME", "ChatFrame1", "SELECTED_CHAT_FRAME" }) do
		local f = rawget(_G, n) or {}
		rawset(_G, n, setmetatable(f, { __index = function() return function() return 100 end end }))
	end
	setmetatable(_G, { __index = function(_, k)
		if known[k] then return known[k] end
		if k == "C_PartyInfo" then local t = setmetatable({ InviteUnit = function(n) return InviteUnit(n) end }, { __index = function() return function() end end }) rawset(_G, k, t) return t end
		if type(k) == "string" and k:find("^C_") then local t = setmetatable({}, { __index = function() return function() end end }) rawset(_G, k, t) return t end
		if type(k) == "string" and k:find("^L_DropDown") then local w = CreateFrame("Frame") rawset(_G, k, w) return w end
		if type(k) == "string" and k:find("^[%u%d_]+$") then -- a constant of the game: a colour, or its own name as text
			if k:find("COLOR") then return { r = 1, g = 1, b = 1, a = 1, GetRGB = function() return 1, 1, 1 end, GetRGBA = function() return 1, 1, 1, 1 end, WrapTextInColorCode = function(_, t) return t end, GenerateHexColor = function() return "ffffffff" end } end
			if k:find("^NUM_") or k:find("^MAX_") or k:find("_ID$") or k:find("HEIGHT") or k:find("WIDTH") or k:find("SIZE") then return 1 end
			return k
		end
		if type(k) == "string" and (k:find("^Get%u") or k:find("^Is%u") or k:find("^Unit%u") or k:find("^Set%u") or k:find("^Has%u")
			or k:find("^Can%u") or k:find("^Play%u") or k:find("^Send%u") or k:find("^Register%u") or k:find("^Hook%u")
			or k:find("^Toggle%u") or k:find("^Close%u") or k:find("^Show%u") or k:find("^Hide%u") or k:find("^Update%u") or k:find("^Num%u")) then
			return function() end
		end
	end })
	ProEnchantersCharOptions = { WorkWhileClosed = true }
else
	if ProEnchantersCharOptions then ProEnchantersCharOptions.AutoInvite, ProEnchantersCharOptions.WorkWhileClosed = true, true end
end
