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
	["Tells the party where you stand. The raid icon over your head is set by the Find button of the portal bar or by the Find me key: the game allows it only from those."] = "Dit au groupe où vous êtes. L'icône de raid au-dessus de votre tête est posée par le bouton Trouver de la barre de portails ou par la touche Me trouver : le jeu ne le permet que depuis ceux-là.",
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

-- The raid icon over our own head. This client blocks addon code from setting one ("blocked from an action only
-- available to the Blizzard UI"), even from a click: only a secure button may do it, with the game's own /tm
-- command. So the icon is set by the Find button of the bar and by the key binding (M.SecureFind below); the
-- other Find me buttons say the line and leave the icon as it is.
-- GetRaidTargetIndex may hand over a "secret" value here, so only "nothing or something" is read from it.
local placed -- the icon we set in this group
local function carrying()
	if not GetRaidTargetIndex then return false end
	local ok, cur = pcall(GetRaidTargetIndex, "player")
	return ok and cur ~= nil
end
-- The icon a secure click should set now, or nil: not alone, allowed to (in a raid: leader or assistant), and not
-- carrying one already (asking for the icon we have would take it off).
function M.MarkWanted()
	local icon = tonumber(M.FindMeCfg().icon) or 1
	if icon < 1 or icon > 8 then return nil end
	if not (IsInGroup and IsInGroup()) then return nil end
	if IsInRaid and IsInRaid() then
		local lead = UnitIsGroupLeader and UnitIsGroupLeader("player")
		local assist = UnitIsGroupAssistant and UnitIsGroupAssistant("player")
		if not (lead or assist) then return nil, "raid" end
	end
	if not GetRaidTargetIndex or carrying() then return nil end
	return icon
end

local last
-- Says where we are. marking = the icon the secure click has just set (nil from a plain button or the slash
-- command). Returns the line said, or nil.
function M.FindMe(marking)
	local now = GetTime and GetTime() or 0
	if last and now - last < 8 then
		BFF.Print(L["Wait a few seconds before saying it again."])
		return nil
	end
	if not (IsInGroup and IsInGroup()) then
		BFF.Print(L["You are not in a group: nothing was said."])
		return nil
	end
	if marking then placed = marking
	elseif not carrying() then
		placed = nil
		local _, why = M.MarkWanted()
		if why == "raid" then BFF.Print(L["Only the raid leader or an assistant can set a marker: none was set."]) end
	end
	last = now
	local text = M.WhereLine(BFF.Lang(), placed)
	BFF.GroupSay(text, "*")
	return text
end

-- Makes `b` (a SecureActionButton) the button that sets the icon and says the line. The game acts on the press
-- or on the release of a click, depending on a setting of its own: the /tm line is given to that one only, so
-- it can never run twice and take the icon off again.
function M.SecureFind(b)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", "macro")
	b:SetScript("PreClick", function(self, _, down)
		if InCombatLockdown and InCombatLockdown() then return end
		local onDown = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") and true or false
		if (down and true or false) == onDown then
			self.marking = M.MarkWanted()
			self:SetAttribute("macrotext", self.marking and ("/tm [@player] " .. self.marking) or nil)
		else
			self:SetAttribute("macrotext", nil)
		end
	end)
	b:SetScript("PostClick", function(self, _, down)
		if down then return end
		local marking = self.marking
		self.marking = nil
		M.FindMe(marking)
	end)
	return b
end
BFF.On("GROUP_ROSTER_UPDATE", function()
	if not (IsInGroup and IsInGroup()) then placed = nil end
end)


