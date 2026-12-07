-- Find-me help: one click puts a raid marker on your head and tells the party where you stand (zone, subzone,
-- and a map pin when the client has them, coordinates otherwise). Never automatic. An opt-in option makes the
-- same place available to the invite whisper as the message token {where}.
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["Find me"] = "Me trouver",
	["Marks you with a raid icon and tells the party where you stand."] = "Vous marque d'une icône de raid et dit au groupe où vous êtes.",
	["You are not in a group: nothing was said."] = "Vous n'êtes pas dans un groupe : rien n'a été dit.",
	["Only the raid leader or an assistant can set a marker: none was set."] = "Seul le chef de raid ou un assistant peut poser une marque : aucune n'a été posée.",
	["Wait a few seconds before saying it again."] = "Attendez quelques secondes avant de le redire.",
	["Mage's BFF: say where I am to the party"] = "Mage's BFF : dire au groupe où je suis",
})

M.FINDME_DEFAULTS = { icon = 1, pin = true, invite = false }
function M.FindMeCfg() return M.Saved("findme", M.FINDME_DEFAULTS) end

-- What we say to customers, in the interface language (the party is mixed; the core does the same).
local SAY = {
	en = { at = "i'm in %s", mark = "look for {rt%d} over my head", token = "(i'm in %s)" },
	fr = { at = "je suis ici : %s", mark = "cherchez {rt%d} au-dessus de ma tête", token = "(je suis ici : %s)" },
}

-- "Ironforge, The Commons" (the client's own names), and the map id and position (0-1) when the game gives them.
function M.Where()
	local zone = GetRealZoneText and GetRealZoneText() or nil
	if (not zone or zone == "") and GetZoneText then zone = GetZoneText() end
	local sub = GetSubZoneText and GetSubZoneText() or nil
	local place = zone or ""
	if type(sub) == "string" and sub ~= "" and sub ~= zone then place = place ~= "" and (place .. ", " .. sub) or sub end
	local map, x, y
	if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
		local ok, id = pcall(C_Map.GetBestMapForUnit, "player")
		if ok and id then
			local ok2, pos = pcall(C_Map.GetPlayerMapPosition, id, "player")
			if ok2 and pos then
				local px, py
				if type(pos) == "table" and pos.GetXY then px, py = pos:GetXY() else px, py = pos.x, pos.y end
				if tonumber(px) and tonumber(py) and (px > 0 or py > 0) then map, x, y = id, px, py end
			end
		end
	end
	return place, map, x, y
end

-- The map pin link of the modern client: |Hworldmap:uiMapID:x*10000:y*10000|h (warcraft.wiki.gg "Hyperlinks").
-- Only when the client itself knows map pins (its own link text MAP_PIN_HYPERLINK exists and the map accepts a
-- pin); otherwise nil and the caller says the coordinates. Unverified on the Forever client.
function M.PinLink(map, x, y)
	if not (map and x and y) then return nil end
	if type(MAP_PIN_HYPERLINK) ~= "string" or not (C_Map and C_Map.CanSetUserWaypointOnMap) then return nil end
	local ok, can = pcall(C_Map.CanSetUserWaypointOnMap, map)
	if not ok or not can then return nil end
	return ("|cffffff00|Hworldmap:%d:%d:%d|h[%s]|h|r"):format(map, math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5), MAP_PIN_HYPERLINK)
end

local function coords(x, y)
	if not (x and y) then return nil end
	return ("(%d, %d)"):format(math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5))
end

-- The party line. marked = the raid icon we carry (1-8) or nil.
function M.WhereLine(lang, marked)
	local w = SAY[lang] or SAY.en
	local cfg = M.FindMeCfg()
	local place, map, x, y = M.Where()
	local text = w.at:format(place ~= "" and place or "?")
	local pin = cfg.pin ~= false and M.PinLink(map, x, y) or nil
	local spot = pin or coords(x, y)
	if spot then text = text .. " " .. spot end
	if marked then text = text .. ", " .. w.mark:format(marked) end
	return text
end

-- The message token {where}: "(i'm in Ironforge, The Commons)" when the option is on, "" otherwise.
function M.WhereToken(lang)
	if not M.FindMeCfg().invite then return "" end
	local place = M.Where()
	if place == "" then return "" end
	return (SAY[lang] or SAY.en).token:format(place)
end

-- Sets the raid icon on ourselves when the game lets us. Returns the icon we now carry, or nil.
local function mark()
	local icon = tonumber(M.FindMeCfg().icon) or 1
	if icon < 1 or icon > 8 or not SetRaidTarget then return nil end
	if GetRaidTargetIndex then
		local ok, cur = pcall(GetRaidTargetIndex, "player")
		if ok and cur == icon then return icon end
	end
	if IsInRaid and IsInRaid() then
		local lead = UnitIsGroupLeader and UnitIsGroupLeader("player")
		local assist = UnitIsGroupAssistant and UnitIsGroupAssistant("player")
		if not (lead or assist) then
			BFF.Print(L["Only the raid leader or an assistant can set a marker: none was set."])
			return nil
		end
	end
	local ok = pcall(SetRaidTarget, "player", icon)
	return ok and icon or nil
end

local last
-- From a click or a key. Returns the line said, or nil.
function M.FindMe()
	local now = GetTime and GetTime() or 0
	if last and now - last < 8 then
		BFF.Print(L["Wait a few seconds before saying it again."])
		return nil
	end
	local marked = mark()
	if not (IsInGroup and IsInGroup()) then
		BFF.Print(L["You are not in a group: nothing was said."])
		return nil
	end
	last = now
	local text = M.WhereLine(BFF.Lang(), marked)
	BFF.GroupSay(text)
	return text
end

-- for Bindings.xml
function BFF_Mage_FindMe() M.FindMe() end
