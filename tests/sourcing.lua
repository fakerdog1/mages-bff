-- Run with lua5.1 tests/sourcing.lua [frFR]. Use the same game and TOC loader as the selling session.
local src = {}
for line in io.lines("tests/smoke.lua") do
	if line:match('^check%("default portal price"') then break end
	src[#src + 1] = line
end
local fire, eq, bags, advance, sent, invites = assert(loadstring(table.concat(src, "\n") ..
	"\nreturn fire, check, bags, advance, sentChat, invites"))()
local S = BFF.Sourcing
local dust, shard = 16204, 14344
local link = "|cff1eff00|Hitem:14344:0:0:0|h[Large Brilliant Shard]|h|r"
local names = { [dust]="Illusion Dust", [shard]="Large Brilliant Shard" }
local counts = { [dust]=90, [shard]=7 }
function GetItemInfo(id) return names[id] end
function GetItemInfoInstant(id) return id, nil, nil, nil, nil, names[id] and 7 or 2 end
function GetItemCount(id) return counts[id] or 0 end
bags[1] = { id=dust, count=90 }
BFF.db.open = false
local function post(text, who, channel, zone)
	fire("CHAT_MSG_CHANNEL", text, who or "Seller-Test", "", channel or "Trade", "", "", zone or 2, 2, channel or "Trade")
end
local function parse(text) return S.Parse(text, S.Stock()) end
local function checkPost(text, side, n, price)
	local r = assert(parse(text), text)
	eq(text .. " side", r.side, side)
	eq(text .. " quantity", r.qty, n)
	eq(text .. " each", r.price, price)
end
checkPost("WTS 20x"..link.." 1g 50s each", "seller", 20, 15000)
checkPost("ACHÈTE 5 "..link.." 1,25po l'unité", "buyer", 5, 12500)
checkPost("Vends "..link.." x15 42pa/u", "seller", 15, 4200)
checkPost("WTB 200 Illusion Dust 3.5g ea", "buyer", 200, 35000)
checkPost("WTS Illusion Dust 5g", "seller", nil, nil)
checkPost("WTB "..link.." 25g per stack", "buyer", nil, nil)
checkPost("WTS 3 stacks of "..link.." 20g each", "seller", nil, nil)
checkPost("WTS 25 "..link.." 5g total", "seller", 25, nil)
checkPost("WTS 12xIllusion Dust 3g40s/ea", "seller", 12, 34000)
checkPost("WTB "..link.." 40 @ 5g each", "buyer", 40, 50000)
eq("asking for a seller", parse("Is anyone selling "..link.."?"), nil)
eq("buying a service", parse("WTB port for "..link), nil)
eq("multiple prices are ambiguous", parse("WTS "..link.." 10g or 5g each").price, nil)
eq("no partial material names", parse("WTB Illusion Dust Bag 5g each"), nil)
eq("mixed directions", parse("WTB "..link.." WTS dust"), nil)
eq("multiple items", parse("WTS "..link.." "..link.." 42s each"), nil)
eq("recipe link", parse("WTS |Htrade:111|h[Enchanting]|h"), nil)
eq("equipment", parse("WTB |Hitem:1000|h[Sword]|h"), nil)
eq("chatter", parse("Does anyone have "..link), nil)
eq("no inferred target", S.Balance({id=shard}), 7)
local offer = "WTS 10x "..link.." 3g ea"
post(offer, nil, "Trade - Friends", 0)
post(offer, nil, "General", 1)
post(offer, nil, "Trade", 0)
post(offer, "Testmagus-Market")
BFF.db.ignore.seller = true
post(offer)
BFF.db.ignore.seller = nil
BFF.db.listen.trade = false
post(offer)
BFF.db.listen.trade = true
eq("set manual target", S.Target(shard, 20), true)
eq("filtered posts", #S.Matches(), 0)
post(offer)
local m = assert(S.Matches()[1])
eq("no price addon needed", m.ah, nil)
eq("no invented savings", m.total, nil)
S.SetBetterOnly(true)
eq("comparison requires a known price", #S.Matches(), 0)
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_,id) return id == shard and 40000 or 3000 end } } }
post("WTS "..link.." 5g each")
eq("expensive seller filtered", #S.Matches(), 0)
post("WTS "..link.." 2g")
eq("ambiguous price filtered", #S.Matches(), 0)
post("Vends 30 "..link.." 2po pièce", nil, "Commerce", 42)
eq("repost replaces offer", #S.Matches(), 1)
m = S.Matches()[1]
eq("target minus bags", m.balance, -13)
eq("cost difference limited to needed quantity", m.total, 260000)
counts[shard] = 20
eq("restocked", #S.Matches(), 0)
counts[shard] = 7
S.Target(shard, 0)
BFFEnchantCharDB.want = { ["weapon:crusader:"]=4, ["missing"]=1 }
eq("shopping list included", S.Stock()[shard].goal, 16)
eq("no editing the shopping list", BFFEnchantCharDB.want.missing, 1)
S.Target(shard, 12)
eq("manual and shopping target overlap", S.Stock()[shard].goal, 16)
BFF.modules.test = { matsFor=function(line)
	return { theirs=line.theirs, reagents={{id=shard,count=2}, {id=dust,count=8}} }
end }
local q = BFF.queue.tickets
q[1] = { stage="ready", matsGot={[dust]=6}, matsLoose={[dust]=3}, lines={
	{module="test"}, {module="test",theirs=true}, {module="test",done=true} } }
q[2] = { stage="lead", lines={{module="test"}} }
q[3] = { stage="working", lines={{module="test"}} }
eq("two accepted jobs after shopping", S.Stock()[shard].goal, 20)
S.Target(dust, 50)
eq("exclude held, loose, orders and target", S.Balance(S.Stock()[dust]), 15)
q[1], q[2], q[3] = nil, nil, nil
local alerts = 0
BFF.Print = function() alerts = alerts + 1 end
S.SetAlerts(true)
post("WTB 100 Illusion Dust 40s each", "Buyer-Test")
advance(15)
post("WTB 100 Illusion Dust 40s each", "Buyer-Test")
eq("repeat alert muted", alerts, 1)
m = S.Matches()[1]
eq("sell only excess", m.qty, 40)
eq("premium over last AH price", m.total, 40000)
post("WTB 20 Illusion Dust 25s each", "Other-Test")
eq("low offer filtered", #S.Matches(), 2)
S.SetBetterOnly(false)
eq("show every price", #S.Matches(), 3)
S.SetBetterOnly(true)
eq("no sends", #sent, 0)
eq("no invites", #invites, 0)
SlashCmdList.BFF("mats")
local frame = BFFMaterialDeals
eq("panel opens", frame:IsShown(), true)
local function click(b) b.scripts.OnClick(b) end
local recipient
ChatFrame_SendTell = function(name) recipient = name end
click(frame.rows[1].action)
eq("open whisper to the right buyer", recipient, "Buyer-Test")
eq("no automatic message", #sent, 0)
click(frame.stock)
eq("pick item", BFF.SourcingPanel.TakeLink(link), true)
frame.qty:SetText("60")
click(frame.save)
eq("set from UI", S.Target(shard), 60)
click(frame.deals)
advance(901)
eq("expire offers", #S.Matches(), 0)
S.SetAlerts(false)
for i = 1, S.limit+2 do post(offer, "Supplier"..i.."-Test") end
eq("bounded memory", #S.Matches(), S.limit)
click(frame.next)
eq("page 2", frame.counter:GetText(), "2 / 16")
S.Pause(true)
post(offer)
S.Pause(false)
eq("pause clears offers", #S.Matches(), 0)
eq("no saved posts", BFFCharDB.sourcing.posts, nil)
print("sourcing ok (" .. BFF.locale .. ")")
