-- Shopping lists for customers who run Shopper's BFF (a small separate addon for buyers). Whenever a module tells a
-- customer which materials to bring, the same list goes along as a hidden addon message: their Shopper's BFF turns
-- it into a list with the right amounts (and an Auctionator list, a TSM search) in THEIR game's language. Players
-- without it get nothing more than the chat line: an addon message nobody listens for is simply dropped.
--   format: "L1;<recipe spell ids>;<item id>:<count>,<item id>:<count>"   e.g. "L1;20034;14344:4,12811:2"
local ADDON, ns = ...
local SL = { PREFIX = "BFFShop", MAX_ITEMS = 12 }
ns.ShopList = SL

-- items = { { id = , count = }, ... }, spells = { spellID, ... } (what the materials are for; may be empty)
function SL.Payload(items, spells)
	local parts, sp = {}, {}
	for _, it in ipairs(items or {}) do
		local id, n = tonumber(it.id), tonumber(it.count)
		if id and n and id > 0 and n > 0 and #parts < SL.MAX_ITEMS then parts[#parts + 1] = ("%d:%d"):format(id, math.min(999, n)) end
	end
	if #parts == 0 then return nil end
	for _, id in ipairs(spells or {}) do
		if tonumber(id) and #sp < 4 then sp[#sp + 1] = ("%d"):format(tonumber(id)) end
	end
	return "L1;" .. table.concat(sp, ",") .. ";" .. table.concat(parts, ",")
end

-- The list and the private enchanting book use the same channel, with distinct message types.
function SL.SendPayload(name, text)
	if ns.Secret(name) or type(name) ~= "string" or name == "" then return false end
	if type(text) ~= "string" or #text > 255 or #text == 0 then return false end
	local send = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
	if not send then return false end
	local ok, result = pcall(send, SL.PREFIX, text, "WHISPER", name)
	return ok and (result == nil or result == true or result == 0)
end

function SL.Send(name, items, spells)
	return SL.SendPayload(name, SL.Payload(items, spells))
end
