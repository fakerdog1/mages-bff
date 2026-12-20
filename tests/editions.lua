-- Two sellers on the same simulated addon channel. No shared tables between clients.
local client, advance, eq, has = ...
local mage, priest = client("Merlin"), client("Sage")
local function connect(env)
	function env.GetChannelName(channel) return channel == "BFFnet" and 5 or 0 end
	function env.GetRealZoneText() return env.zone or "Ironforge" end
	env.SendChatMessage = env.C_ChatInfo.SendChatMessage
end
connect(mage)
connect(priest)
function priest.UnitClass() return "Priest", "PRIEST" end

local full = mage.load("BFF")
mage.load("BFF_Mage")
local original = mage.load("BFF_Enchanting")
mage.load("BFF_Professions")
local frames, slash = #mage.frames, mage.SlashCmdList.BFF
local mixed = mage.load("BFFEnchanter")
eq(mixed.core, nil, "full suite owns the core")
eq(mixed.enchanting, nil, "full suite owns the service")
eq(mage.BFF, full, "global unchanged")
eq(mage.SlashCmdList.BFF, slash, "one slash handler")
eq(#mage.frames, frames, "no duplicate event frames")
eq(mage.BFFEnchanterDB, nil, "standalone profile untouched")
eq(full.modules.professions ~= nil and full.modules.mage ~= nil, true, "other modules still loaded")
original.db().recipes[20034] = { name = "Enchant Weapon - Crusader" }

priest.BFFEnchanterCharDB = { on = true }
local bundle = priest.load("BFFEnchanter")
local en, E = bundle.core, bundle.enchanting
eq(mage.SLASH_BFFTIME1, "/bfftime", "suite timing command")
eq(mage.SlashCmdList.BFFENCHTIME, nil, "only one timing handler with both installed")
eq(priest.SLASH_BFFENCHTIME1, "/bffenchtime", "standalone timing command")
eq(type(priest.SlashCmdList.BFFENCHTIME), "function", "standalone timing handler")
local book = E.db()
book.recipes[20034] = { name = "Enchant Weapon - Crusader" }
book.bookLink = "|cffffd000|Htrade:333:300:300|h[Enchanting]|h|r"
eq(en.db, priest.BFFEnchanterDB, "own settings")
eq(en.char, priest.BFFEnchanterCharDB, "own character")
eq(book, priest.BFFEnchanterBookDB, "own book")
eq(priest.BFFDB, nil, "suite settings untouched")
eq(#en.moduleOrder, 1, "just one seller module")
for _, env in ipairs({ mage, priest }) do
	env.BFF.db.setupDone, env.BFF.db.ui.style = true, "desk"
	env.fire("PLAYER_LOGIN")
	env.BFF.db.open = true
end
local M, P = full.Net, en.Net
eq(P.Sells(), "enchant", "only enchanting on the network")
has(M.Sells(), "portal")
local _, cat = P.Catalogue()
eq(cat.portal ~= nil and cat.alchemy ~= nil, true, "other sellers' services visible")
eq(P.CanDo("portal", "SW"), false, "never offer a portal")
eq(P.CanDo("enchant", "weapon:crusader:"), true, "can serve an enchant")
has(en.Sign("invite", "hi", "Tim-Market", "en"), "Enchanter's BFF")
has(full.Sign("invite", "hi", "Tim-Market", "en"), "Mage's BFF")

for _, core in ipairs({ full, en }) do
	eq(core.Radar.Read("LF +5agi necklace", false).lines[1].item, "neck:agility:", "recognize an unlearned enchant")
	eq(core.Radar.Read("WTB Arcanum of Focus enchant", false), nil, "arcanum purchase")
	eq(core.Radar.Read("Anyone want free Crusader?", false), nil, "enchant giveaway")
	for _, sig in ipairs({ full.SIGNATURE, en.SIGNATURE }) do
		eq(core.Radar.Read("LF Crusader" .. sig.en, true), nil, "signed English seller text")
		eq(core.Radar.Read("LF Crusader" .. sig.fr, true), nil, "signed French seller text")
	end
end
eq(en.Radar.Read("LF Crusader", true).lines[1].service, "enchant", "real customer request")
eq(en.Radar.Read("LF port to SW", false), nil, "no mage requests")
eq(en.Radar.Read("LF alchemist", false), nil, "no profession requests")

local function relay(from, to)
	for _, msg in ipairs(from.wire) do
		if msg[3] == "CHANNEL" or msg[4] == to.UnitName("player") .. "-Market" or msg[4] == to.UnitName("player") then
			to.fire("CHAT_MSG_ADDON", msg[1], msg[2], msg[3], from.UnitName("player") .. "-Market")
		end
	end
	from.wire = {}
end
local function sync()
	for _ = 1, 5 do
		advance(2)
		relay(mage, priest)
		relay(priest, mage)
	end
end
M.JoinCircle("Bench")
eq(M.Invite("Sage-Market", "Bench"), true, "community invitation")
sync()
eq(P.Invites()[1].name, "Bench", "received")
eq(P.AcceptInvite(P.Invites()[1]), true, "join")
P.Hello(true)
M.Hello(true)
sync()
eq(#P.Members(), 2, "standalone sees both")
eq(#M.Members(), 2, "suite sees both")
eq(M.Members()[2].s.sells, "enchant", "suite sees enchanting only")
M.Refer("Sage-Market", "Buyer-Market", "enchant", "weapon:crusader:")
sync()
eq(P.Referrals()[1].dir, "in", "cross-edition handoff")
eq(#priest.invites, 1, "one invitation")
local key = en.KeyOf("Buyer-Market")
en.Customers.Payment(key, "Buyer", 20000, 1000, "Crusader", { { "enchant", "Crusader", 19000 } })
en.Customers.Cost(5000, "Shard", "enchant")
P.Paid(key)
sync()
eq(M.Referrals()[1].served, true, "sender gets thanks")
local report = en.Books.Report(1)
eq(report.income, 20000, "earnings")
eq(report.cost, 5000, "material costs")
eq(report.profit, 15000, "profit")
eq(en.Customers.Card(key).paid, 20000, "customer history")
eq(#full.db.ledger, 0, "private earnings")
mage.zone = "Stormwind"
M.Heard({ lines = { { service = "enchant", item = "Crusader" } } })
M.Tell()
sync()
eq(P.Pooled()[1].key, "enchant:Crusader", "shared Market demand")

local A = en.Advert
eq(#A.Scopes(), 2, "everything and enchanting")
eq(A.Scopes()[2][1], "enchanting", "enchanting advert scope")
has(A.Text("en"), book.bookLink)
has(A.Text("en"), "!ench")
eq(A.Tokens("en").dests, nil, "no portal destinations")
A.Add("One {offer}", "say")
A.Add("Two {book}", "yell")
A.SetMode("own")
eq(A.Send(), true, "send first")
eq(priest.chat[#priest.chat][2], "SAY", "first channel")
eq(A.Credit(), true, "credit request")
local sends, leads = A.Results(1)
eq(sends, 1, "sent")
eq(leads, 1, "lead")
advance(A.GUARD + 1)
eq(A.Send(), true, "rotate")
eq(priest.chat[#priest.chat][2], "YELL", "second channel")
has(priest.chat[#priest.chat][1], book.bookLink)

local before = #mage.chat
mage.fire("CHAT_MSG_WHISPER", "!ench", "Buyer-Market")
advance(1)
eq(#mage.chat - before, 1, "one book reply with both installed")

-- An owner can still share selected settings using the existing export path.
full.db.auto = 3
full.db.prices.enchant = { mode = "mats_fee", amount = 30000 }
full.Advert.Add("Mage {offer}", "say")
full.Advert.SetScope(1, "mage")
full.Advert.Add("Enchant {offer}", "trade")
full.Advert.SetScope(2, "enchanting")
eq(en.Share.Import(full.Share.Export()), true, "import from suite")
eq(en.db.prices.enchant.amount, 30000, "imported fee")
eq(en.db.auto, 2, "no unavailable auto-fill mode")
eq(#A.Ready(), 1, "only matching adverts can rotate")
has(A.Text("en"), "Enchant ")
eq(en.Customers.Card(key).paid, 20000, "import keeps earnings")

-- A partial suite with BFF_Enchanting disabled can use the standalone service once.
local partial = client("Dara")
local existing = partial.load("BFF")
partial.load("BFF_Mage")
local attached = partial.load("BFFEnchanter")
eq(attached.core, nil, "reuse partial suite")
eq(partial.BFF, existing, "one core with partial suite")
eq(existing.modules.enchanting ~= nil, true, "add missing service")
eq(attached.enchanting.db(), partial.BFFEnchanterBookDB, "standalone book with partial suite")
