-- Events: lists arriving (BFF's hidden message, item links with amounts in whispers and group chat), the bags
-- filling up, the auction house opening. Only a click on the book's order button sends a chat message.
local ADDON, S = ...
local L = S.L
local pendingOpen -- a list that arrived during a fight: shown when it ends

local function me(sender)
	local mine = UnitName and UnitName("player")
	return mine ~= nil and S.KeyOf(sender) == S.KeyOf(mine)
end

-- A list arrived: one line in chat and the window, unless it only repeats the one just received.
local function arrived(list, isNew)
	if not isNew then
		if S.IsOpen() then S.Paint() end
		return
	end
	local title = S.Title(list)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff40e659Shopper's BFF:|r " .. L["%s sent you a shopping list%s. Type /shopper to see it."]:format(list.from,
			title and L[" (%s)"]:format(title) or ""))
	end
	if InCombatLockdown and InCombatLockdown() then pendingOpen = list return end
	S.Open(list)
end
S.Arrived = arrived

local paintSoon = false
local function repaint()
	if paintSoon or not (S.IsOpen() or (S.Book and S.Book.IsOpen())) then return end
	paintSoon = true
	local function go()
		paintSoon = false
		if S.IsOpen() then S.Paint() end
		if S.Book then S.Book.RefreshItems() end
	end
	if C_Timer then C_Timer.After(0.2, go) else go() end
end

-- Lines read from chat wait a moment before they make a list: a long line comes in pieces (a whisper holds 255
-- letters, and item links are long), and a seller who runs BFF sends the exact list as a hidden message right
-- after the chat line. Pieces from one player are added up; BFF's own list, when it comes, wins.
local WAIT = 1.5
local pending = {}   -- seller key -> { sender = , items = { } }
local usesBFF = {}   -- seller key -> true once their hidden list arrived (this session): their chat lines are skipped
local function flush(key)
	local p = pending[key]
	pending[key] = nil
	if p and #p.items > 0 then arrived(S.Add(p.sender, p.items, nil, "chat")) end
end
local function fromChat(sender, items)
	local key = S.KeyOf(sender)
	if usesBFF[key] then return end
	local p = pending[key]
	if not p then
		p = { sender = sender, items = {} }
		pending[key] = p
		if C_Timer then C_Timer.After(WAIT, function() flush(key) end) end
	end
	for _, it in ipairs(items) do
		local same
		for _, o in ipairs(p.items) do
			if o.id == it.id then same = o end
		end
		if same then same.count = math.min(999, same.count + it.count)
		elseif #p.items < 12 then p.items[#p.items + 1] = it end
	end
	if not C_Timer then flush(key) end
end

local CHAT = { CHAT_MSG_WHISPER = true, CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true, CHAT_MSG_RAID = true,
	CHAT_MSG_RAID_LEADER = true }

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if (...) ~= ADDON then return end
		S.db()
		if S.Book then S.Book.Register() end
		local register = (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) or RegisterAddonMessagePrefix
		if register then pcall(register, S.PREFIX) end
		for _, e in ipairs({ "CHAT_MSG_ADDON", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED", "AUCTION_HOUSE_SHOW",
			"PLAYER_REGEN_ENABLED" }) do frame:RegisterEvent(e) end
		for e in pairs(CHAT) do frame:RegisterEvent(e) end
	elseif event == "PLAYER_LOGIN" then
		S.Expire()
	elseif event == "CHAT_MSG_ADDON" then
		local prefix, text, channel, sender = ...
		if S.Secret(prefix) or prefix ~= S.PREFIX or S.Secret(text) or S.Secret(sender) or type(sender) ~= "string" then return end
		if S.Book and type(text) == "string" and text:sub(1, 1) ~= "L" then
			S.Book.Receive(text, sender, channel)
			return
		end
		local items, spells = S.ParsePayload(text)
		if items then
			local key = S.KeyOf(sender)
			usesBFF[key], pending[key] = true, nil
			arrived(S.Add(sender, items, spells, "bff"))
		end
	elseif CHAT[event] then
		local msg, sender = ...
		if not S.db().chat or S.Secret(msg) or S.Secret(sender) or type(sender) ~= "string" or me(sender) then return end
		local items = S.ReadChat(msg)
		if items then fromChat(sender, items) end
	elseif event == "BAG_UPDATE_DELAYED" or event == "GET_ITEM_INFO_RECEIVED" then
		if event == "BAG_UPDATE_DELAYED" or select(2, ...) ~= false then repaint() end
	elseif event == "AUCTION_HOUSE_SHOW" then
		-- at the auction house: the newest list that still has something to buy
		for _, l in ipairs(S.Lists()) do
			if S.Left(l) > 0 then S.Open(l) break end
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingOpen then
			local list = pendingOpen
			pendingOpen = nil
			S.Open(list)
		end
	end
end)

SLASH_BFFSHOPPER1, SLASH_BFFSHOPPER2 = "/shopper", "/bffshop"
SlashCmdList.BFFSHOPPER = function(arg)
	arg = (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	local say = function(text) if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff40e659Shopper's BFF:|r " .. text) end end
	if arg == "" then
		S.Toggle()
	elseif S.Book and (arg == "book" or arg == "livre") then
		S.Book.Open()
	elseif S.Book and (arg == "booktest" or arg == "testlivre") then
		S.Book.Test()
	elseif arg == "chat" then
		S.db().chat = not S.db().chat
		say(L["Reading lists from whispers and group chat: %s."]:format(S.db().chat and L["on"] or L["off"]))
	elseif arg == "test" then
		-- a sample from an enchanter: Enchant Weapon - Crusader, 4 Large Brilliant Shard and 2 Righteous Orb
		arrived(S.Add("Shopper's BFF (" .. L["test"] .. ")", { { id = 14344, count = 4 }, { id = 12811, count = 2 } }, { 20034 }, "test"))
	elseif arg == "clear" then
		wipe(S.Lists())
		if S.IsOpen() then S.Paint() end
		say(L["All lists removed."])
	else
		say(L["/shopper: show or hide the list.  /shopper chat: read lists from whispers on or off.  /shopper test: a sample list.  /shopper clear: remove all lists."])
		say(L["Use /shopper book for the latest book or /shopper booktest to preview your scan or a sample."])
	end
end
