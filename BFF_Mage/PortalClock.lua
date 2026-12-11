-- Portal clock: after you open a portal, a small timer counts the seconds it stays open and lists the group
-- members who asked for that city and are still next to you (they have not taken it). The nudge button says one
-- short party line, only when you click it.
-- Portal duration: 1 minute (wowhead.com/forever, Portal: Stormwind, spell 10059).
local ADDON, M = ...
local BFF = BFF
local L = BFF.L

BFF.AddStrings("frFR", {
	["%s: %ds left"] = "%s : encore %d s",
	["Still here: %s"] = "Encore là : %s",
	["Everyone who asked has left."] = "Tous ceux qui l'ont demandé sont partis.",
	["Nudge"] = "Rappel",
	["Says one short line in party chat: the portal is closing, with the names of those still here."] = "Dit une courte ligne au groupe : le portail se ferme, avec les noms de ceux encore là.",
	["Portal clock. Drag to move."] = "Minuteur de portail. Glissez pour déplacer.",
})

M.PORTAL_SECONDS = 60
local Clock = {}
M.Clock = Clock

local PORTAL_OF = {}
for code, d in pairs(M.DEST) do
	if d.portal then PORTAL_OF[d.portal] = code end
end

local SAY = {
	en = { to = "portal to %s closes in %ds", names = "%s: " },
	fr = { to = "le portail pour %s ferme dans %ds", names = "%s : " },
}

local state -- { code, ends, wanted = { { key, short } }, nudged }
local frame

-- Who asked for this city: every ticket with a portal line to it, served or not.
local function wanters(code)
	local out = {}
	for _, t in ipairs(BFF.queue and BFF.queue.tickets or {}) do
		for _, l in ipairs(t.lines or {}) do
			if l.service == "portal" and l.item == code then
				out[#out + 1] = { key = t.key, short = t.short or t.name or t.key }
				break
			end
		end
	end
	return out
end

-- Of those, who is still in the group and close enough to be seen (someone who took the portal is in another
-- zone: no longer visible).
local function stillHere(list)
	local names = {}
	for _, w in ipairs(list or {}) do
		local unit = BFF.Group and BFF.Group.UnitFor(w.key)
		if unit then
			local visible = true
			if UnitIsVisible then
				local ok, v = pcall(UnitIsVisible, unit)
				if ok and v == false then visible = false end
			end
			if visible then names[#names + 1] = w.short end
		end
	end
	return names
end

function Clock.Left()
	if not state then return 0 end
	return math.max(0, math.ceil(state.ends - GetTime()))
end
function Clock.State() return state end
function Clock.Waiting() return state and stillHere(state.wanted) or {} end

-- The nudge line, or nil when no portal is open.
function Clock.NudgeText(lang)
	if not state or Clock.Left() <= 0 then return nil end
	local w = SAY[lang] or SAY.en
	local names = Clock.Waiting()
	local text = w.to:format(M.destName(state.code, lang), Clock.Left())
	if #names > 0 then text = w.names:format(table.concat(names, ", ")) .. text end
	return text
end

function Clock.Nudge()
	local now = GetTime()
	if not state or (state.nudged and now - state.nudged < 8) then return nil end
	local text = Clock.NudgeText(BFF.Lang())
	if not text then return nil end
	state.nudged = now
	BFF.GroupSay(text, "*")
	return text
end

local function refresh()
	if not frame or not state then return end
	local left = Clock.Left()
	if left <= 0 then
		state = nil
		frame:Hide()
		return
	end
	frame.title:SetText(L["%s: %ds left"]:format(L["Portal: %s"]:format(M.destName(state.code, BFF.Lang())), left))
	local names = Clock.Waiting()
	if #names > 0 then frame.names:SetText(L["Still here: %s"]:format(table.concat(names, ", ")))
	elseif #state.wanted > 0 then frame.names:SetText("|cff999999" .. L["Everyone who asked has left."] .. "|r")
	else frame.names:SetText("") end
	frame.nudge:SetShown((IsInGroup and IsInGroup()) and true or false)
end

local function build()
	frame = CreateFrame("Frame", "BFFMagePortalClock", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	frame:SetSize(250, 52)
	if frame.SetBackdrop then
		frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
		frame:SetBackdropColor(0.06, 0.05, 0.04, 0.92)
		frame:SetBackdropBorderColor(0.25, 0.78, 0.92, 0.9)
	end
	local place = M.Saved("clock", {})
	if place.x and place.top then frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", place.x, place.top)
	else frame:SetPoint("TOP", UIParent, "TOP", 0, -140) end
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, top = self:GetLeft(), self:GetTop()
		if x and top then
			local p = M.Saved("clock", {})
			p.x, p.top = x, top
		end
	end)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Portal clock. Drag to move."])
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
	frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	frame.title:SetPoint("TOPLEFT", 10, -9)
	frame.names = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	frame.names:SetPoint("TOPLEFT", 10, -28)
	frame.names:SetPoint("RIGHT", -10, 0)
	frame.names:SetJustifyH("LEFT")
	frame.names:SetWordWrap(false)
	frame.nudge = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	frame.nudge:SetSize(64, 20)
	frame.nudge:SetPoint("TOPRIGHT", -8, -6)
	frame.nudge:SetText(L["Nudge"])
	frame.nudge:SetScript("OnClick", function() Clock.Nudge() end)
	frame.nudge:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Nudge"])
		GameTooltip:AddLine(L["Says one short line in party chat: the portal is closing, with the names of those still here."], 1, 1, 1, true)
		GameTooltip:Show()
	end)
	frame.nudge:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local since = 0
	frame:SetScript("OnUpdate", function(_, elapsed)
		since = since + (elapsed or 0)
		if since < 0.25 then return end
		since = 0
		refresh()
	end)
end

-- A portal was opened just now.
function Clock.Start(code)
	state = { code = code, ends = GetTime() + M.PORTAL_SECONDS, wanted = wanters(code) }
	if BFF.db and BFF.db.mage and BFF.db.mage.clockOff then return state end -- timing still runs for the nudge
	if not frame then build() end
	frame:Show()
	refresh()
	return state
end

BFF.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
	if unit ~= "player" then return end
	local code = PORTAL_OF[spellID]
	if code then Clock.Start(code) end
end)
