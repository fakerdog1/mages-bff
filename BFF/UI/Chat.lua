-- Conversations with customers, in one of two ways (Settings > Look):
--   separate windows (the default): a small window per customer, in one block on the screen. People in your group
--   first, the same service together; the ones there is no room for are folded to a line each ("Where the separate
--   windows stand" below). They start small, without the chat; the button in the corner makes one large;
--   one window: a single larger window with a strip of names along the top to switch between people.
-- Green: they are in your group. Purple: they are not (yet). Windows are solid, so nothing shows through.
--
-- From the top: their name; where the order stands and what they owe; the next thing to do, as one big button, with
-- "Open trade" beside it; the order, a row per thing (a guess has a tick and a cross: accept it or dismiss it); the
-- buttons for the order; then the conversation, or the materials of the order (two tabs); your quick replies and the
-- typing line. The corner at the bottom right makes the windows larger or smaller.
local ADDON, ns = ...
local L = ns.L
local Ch = ns.Chats
ns.AddStrings("frFR", {
	["(to the group)"] = "(à tout le groupe)", ["in public"] = "en public",
	["Send the recipe"] = "Envoyer la recette",
	["Previous page"] = "Page précédente", ["Next page"] = "Page suivante",
	["No book sections available. Check that the BFF modules are up to date and open your profession window once."] =
		"Aucune rubrique disponible. Vérifiez que les modules BFF sont à jour et ouvrez une fois votre fenêtre de métier.",
	["Sends the recipe link to %s: in party chat when they are in your group, whispered otherwise."] =
		"Envoie le lien de la recette à %s : dans le groupe s'il est dans votre groupe, en chuchotement sinon.",
	["is next"] = "à servir", ["done"] = "fait", ["to do"] = "à faire", ["Owes %s"] = "Doit %s", ["paid %s"] = "payé %s", ["Paid %s"] = "Payé %s",
	["Nothing to do for them right now"] = "Rien à faire pour ce client pour l'instant",
	["Chat"] = "Discussion", ["Materials"] = "Compos", ["guess"] = "supposition",
	["Invite %s"] = "Inviter %s", ["Invite %s again"] = "Réinviter %s",
	["Waiting for %s to join your group"] = "En attente : %s doit rejoindre votre groupe",
	["Waiting for their answer"] = "En attente de sa réponse",
	["On hold: press Resume to go on"] = "En pause : appuyez sur Reprendre pour continuer",
	["Nothing of this is something you can do"] = "Rien de tout ça n'est possible pour vous",
	["Materials are missing: see the list"] = "Il manque des compos : voir la liste",
	["Yes, that is what they want"] = "Oui, c'est ce qu'il veut",
	["The addon was guessing. Accepted, it is an order like any other."] = "L'addon supposait. Une fois accepté, c'est une commande comme une autre.",
	["No, dismiss it"] = "Non, refuser", ["Take it off their order"] = "Retirer de sa commande",
	["Nothing is said to the customer."] = "Rien n'est dit au client.",
	["%d-%d of %d: the mouse wheel shows the rest"] = "%d-%d sur %d : la molette montre le reste",
	["Drag: the chat windows larger or smaller"] = "Glisser : agrandir ou réduire les fenêtres de discussion",
	["Right-click: back to the usual size."] = "Clic droit : retour à la taille d'origine.",
	["What their order takes, what is here already, what is missing, and the way to the auction house."] =
		"Ce que demande sa commande, ce qui est déjà là, ce qui manque, et l'accès à l'hôtel des ventes.",
	["What you and this customer said."] = "Ce que vous et ce client avez dit.",
	["Click to do the next thing for this customer: cast, open the trade, or put their order in it."] = "Cliquez pour l'étape suivante de ce client : lancer le sort, ouvrir l'échange ou y placer sa commande.",
	["Sent to this customer, whispered or in party chat as chosen beside the typing line. Edit the list in the Texts window (/bff texts)."] =
		"Envoyé à ce client, en chuchotement ou dans le groupe selon le choix à côté de la ligne de saisie. Modifiez la liste dans la fenêtre Textes (/bff texts).",
	["In your group, asking"] = "Dans votre groupe, demande", ["Take %s on"] = "Prendre la commande de %s", ["Take on"] = "Accepter",
	["Looking up where they are"] = "Recherche de sa position", ["Invite %s anyway"] = "Inviter %s quand même",
	["In another city: it goes on when they are here"] = "Dans une autre ville : la suite à son arrivée",
	["Party"] = "Groupe", ["Whisper"] = "Chuchoter", ["Party chat"] = "Discussion de groupe",
	["Party chat, once they are in your group"] = "Discussion de groupe, dès son arrivée dans le groupe",
	["Whisper or party chat"] = "Chuchoter ou parler au groupe",
	["Where what you type here and your quick replies go, for this customer. Party chat needs them in your group; until then it is whispered."] =
		"Où va ce que vous tapez ici et vos réponses rapides, pour ce client. Le groupe seulement si le client en fait partie ; d'ici là, c'est chuchoté.",
	["Make this window large"] = "Agrandir cette fenêtre", ["Make this window small"] = "Réduire cette fenêtre",
	["The conversation, the quick replies, the materials and the other buttons."] = "La discussion, les réponses rapides, les compos et les autres boutons.",
	["Only the order and the next step. How the windows start is in Settings > Look."] = "Seulement la commande et l'étape suivante. La taille de départ se règle dans Réglages > Apparence.",
	["You are AFK: not invited"] = "Vous êtes ABS : pas invité", ["Shop closed: not invited"] = "Boutique fermée : pas invité",
	["Click to write to them"] = "Cliquez pour lui écrire", ["Nothing said yet"] = "Rien de dit pour l'instant",
	["The window changes when the fight is over."] = "La fenêtre changera après le combat.",
	["Click to open this conversation"] = "Cliquez pour ouvrir cette discussion",
	["In your group"] = "Dans votre groupe", ["Not in your group"] = "Pas dans votre groupe", ["%d new"] = "%d nouveau(x)",
	["Takes their order off your list and closes this window. Shift-click: never show this player again."] =
		"Retire sa commande de la liste et ferme cette fenêtre. Maj-clic : ne plus jamais afficher ce joueur.",
	["Close this window"] = "Fermer cette fenêtre", ["Their order stays on your list. Dismiss takes it off."] = "Sa commande reste dans la liste. Écarter l'en retire.",
	["%s's window opens when the fight is over."] = "La fenêtre de %s s'ouvrira après le combat.",
})
local Chat = {}
ns.ChatWindows = Chat

local MAX_TABS, MAX_WINS = 4, 10   -- names in the one window; separate windows at most
local MAX_ROWS, ROW_H = 6, 22      -- the rows of an order in a window
-- A separate window is large (everything) or small: their name and stage, the next step, "Open trade", the order and
-- the last thing they said. Small is how they start (db.ui.chatLarge = true: large); the button in the corner switches.
local SMALL_ROWS, SMALL_TOP, LARGE_TOP = 4, -62, -89
-- The raid icon on a customer (Core/Marks.lua). The game reads a file added by an update only when it starts: after
-- an update and a mere /reload that file is missing, and the windows must still work, without the mark button.
local Marks = ns.Marks or { missing = true, Auto = function() return false end, Of = function() end, Arm = function() end, ArmDue = function() end,
	Explain = function() end, Texture = function() return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" end }
local DISMISS_W = 62 -- "Dismiss", in the corner of a small window
local SEND_SMALL = 21 -- a send icon beside it
local function smallHeight(order)
	local n = order and #order.lines or 0
	return -SMALL_TOP + math.min(n, SMALL_ROWS) * ROW_H + (n > SMALL_ROWS and 14 or 0) + 24
end
-- The size of a separate window and of the one window, until the corner is dragged (db.ui.chatSize, chatSizeOne).
local USUAL = { [true] = { 360, 440 }, [false] = { 420, 520 } }
local MIN_W, MIN_H, MAX_W, MAX_H = 320, 380, 640, 800
local function sizeOf(compact)
	local usual, own = USUAL[compact and true or false], ns.db.ui[compact and "chatSize" or "chatSizeOne"]
	local w, h = usual[1], usual[2]
	if type(own) == "table" then w, h = tonumber(own.w) or w, tonumber(own.h) or h end
	return math.max(MIN_W, math.min(MAX_W, w)), math.max(MIN_H, math.min(MAX_H, h))
end
local frame      -- the one window with tabs
local wins = {}  -- the separate windows, by slot
local talks = {} -- { key, name, short, seq, win or card }
local applyLook
local function separate() return ns.db.ui.chatWindows ~= "tabs" end
local function fighting() return InCombatLockdown and InCombatLockdown() and true or false end
local function byTurn() return ns.db.ui.chatOrder == "turn" end
-- in your group / not in your group: the window behind, its edge, and the strip with their name
local IN  = { bg = { 0.04, 0.10, 0.06 }, edge = { 0.35, 0.85, 0.45 }, head = { 0.20, 0.75, 0.35, 0.26 } }
local OUT = { bg = { 0.09, 0.06, 0.14 }, edge = { 0.66, 0.52, 0.95 }, head = { 0.55, 0.38, 0.95, 0.26 } }
-- Where a customer stands in the queue (1 = served next), or nil when they are not in it.
local function placeOf(t)
	if not t or t.stage == "lead" then return nil end
	for i, x in ipairs(ns.Desk.Queue()) do
		if x == t then return i end
	end
	return nil
end


-- The conversation, one block per message, newest at the bottom; the mouse wheel steps back through older ones.
-- Who said it shows at a glance: the customer's messages sit on the left on a gold band, yours sit on the right on
-- a blue band (gold and blue stay apart for colour-blind eyes too), with a gap between messages so a long one never
-- runs into the next.
local FONTS = { small = "GameFontHighlightSmall", medium = "GameFontHighlight", large = "GameFontHighlightLarge" }
local THEM = { bar = { 1, 0.82, 0, 0.9 }, bg = { 1, 0.82, 0, 0.13 }, name = "ffd100", body = { 1, 1, 1 } }
local ME   = { bar = { 0.38, 0.7, 1, 0.9 }, bg = { 0.3, 0.55, 1, 0.22 }, name = "80c4ff", body = { 0.87, 0.94, 1 } }
-- a line of yours said to the whole group rather than to them (Chats.RouteMine): on your side, in grey
local GROUP = { bar = { 0.6, 0.6, 0.6, 0.8 }, bg = { 1, 1, 1, 0.07 }, name = "b8b8b8", body = { 0.82, 0.82, 0.82 } }
local SIDE, PAD, VPAD, GAP, MAX_SHOWN = 26, 6, 4, 5, 14

local function bubble(f, i)
	f.bubbles = f.bubbles or {}
	local b = f.bubbles[i]
	if b then return b end
	b = CreateFrame("Frame", nil, f.lines) -- takes no mouse: the wheel still reaches the conversation behind it
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bar = b:CreateTexture(nil, "BORDER")
	b.bar:SetWidth(3)
	b.body = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.body:SetJustifyH("LEFT")
	b.body:SetJustifyV("TOP")
	b.body:SetWordWrap(true)
	if b.body.SetSpacing then b.body:SetSpacing(2) end
	f.bubbles[i] = b
	return b
end

local function drawTalk(f, height)
	local all = Ch.Lines(f.key)
	f.back = math.max(0, math.min(f.back or 0, #all - 1))
	local last = #all - f.back
	local today = date and date("%d/%m") or nil
	local width = math.max(120, (f.viewW or 300)) - SIDE
	local font = FONTS[ns.db.ui.chatFont] or FONTS.medium
	local y, n = 0, 0
	for i = last, math.max(1, last - MAX_SHOWN + 1), -1 do
		if n > 0 and y >= height then break end -- the rest is above the top edge
		local l = all[i]
		local at = (l.day and l.day ~= today and not l.dated) and (l.day .. " " .. l.at) or l.at
		local tag = (l.where == "p" and (" |cff999999" .. L["(group)"] .. "|r"))
			or (l.where == "g" and (" |cff999999" .. L["(to the group)"] .. "|r"))
			or (l.where == "c" and (" |cff999999(" .. (l.src or L["in public"]) .. ")|r")) or ""
		local look = (l.mine and l.where == "g" and GROUP) or (l.mine and ME) or THEM
		n = n + 1
		local b = bubble(f, n)
		b.body:SetFontObject(font)
		b.body:SetTextColor(look.body[1], look.body[2], look.body[3]) -- a link's own colour ends back on this one
		b.body:SetWidth(width - PAD * 2)
		b.body:SetText(("|cff999999%s|r |cff%s%s%s:|r %s"):format(at or "", look.name, l.mine and L["me"] or (f.short or ""), tag, l.text or ""))
		local sh = b.body:GetStringHeight()
		local h = math.ceil(type(sh) == "number" and sh > 0 and sh or 12) + VPAD * 2
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", f.lines, "BOTTOMLEFT", l.mine and SIDE or 0, y)
		b:SetSize(width, h)
		b.body:ClearAllPoints()
		b.body:SetPoint("TOPLEFT", PAD, -VPAD)
		b.bg:SetColorTexture(look.bg[1], look.bg[2], look.bg[3], look.bg[4])
		b.bar:SetColorTexture(look.bar[1], look.bar[2], look.bar[3], look.bar[4])
		b.bar:ClearAllPoints()
		b.bar:SetPoint("TOP" .. (l.mine and "RIGHT" or "LEFT"))
		b.bar:SetPoint("BOTTOM" .. (l.mine and "RIGHT" or "LEFT"))
		b:Show()
		y = y + h + GAP
	end
	for i = n + 1, #(f.bubbles or {}) do f.bubbles[i]:Hide() end
	f.text:SetText(n == 0 and ("|cff999999" .. L["Nothing said yet. Whispers and group chat with this player appear here."] .. "|r") or "")
end

-- The chat link of what this line is for (an enchant's recipe), when its module can give one (lineLink), else nil.
local function linkOf(line)
	local m = line and ns.modules[line.module or ""]
	if not (m and m.lineLink) then return nil end
	local ok, link = pcall(m.lineLink, line)
	return ok and type(link) == "string" and link ~= "" and link or nil
end
-- A small speech-bubble button that sends that link to the customer, like a quick reply (party chat when they are
-- in your group, whispered otherwise). Its own button, so a click on the rest of an order row still does the row.
-- With nothing to send it is hidden and 1 wide, so what is anchored to it moves up to the edge.
local function linkButton(parent, f)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(1, 16)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(14, 14)
	b.icon:SetPoint("CENTER")
	b.icon:SetTexture("Interface\\GossipFrame\\GossipGossipIcon")
	if b.SetHighlightTexture then b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD") end
	b:SetScript("OnClick", function(self)
		if self.link and f.name then Ch.Quick(f.name, self.link) end
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L["Send the recipe"])
		if self.link then GameTooltip:AddLine(self.link) end
		GameTooltip:AddLine(L["Sends the recipe link to %s: in party chat when they are in your group, whispered otherwise."]:format(f.short or f.name or "?"), 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:Hide()
	return b
end
local function setLink(b, link)
	if not b then return end
	b.link = link
	b:SetWidth(link and 16 or 1)
	b:SetShown(link ~= nil)
end

-- A secure button can only be changed out of combat: what its click does in the game (a spell, an item, a macro).
local function arm(b, a)
	local kind = (a and a.kind == "spell" and a.spell) and "spell" or nil
	local spell, item, unit = kind and a.spell or nil, nil, nil
	if a and a.kind == "item" and a.itemUse then kind, item, unit = "item", a.itemUse, a.unit end
	local macro = a and a.macro or nil -- an enchant cast inside the open trade: "/cast <its name>"
	if macro then kind = "macro" end
	if b:GetAttribute("type") ~= kind or b:GetAttribute("spell") ~= spell or b:GetAttribute("item") ~= item or b:GetAttribute("unit") ~= unit
		or b:GetAttribute("macrotext") ~= macro then
		b:SetAttribute("macrotext", macro)
		b:SetAttribute("type", kind)
		b:SetAttribute("spell", spell)
		b:SetAttribute("item", item)
		b:SetAttribute("unit", unit)
	end
end

-- Where the order stands, in words and a colour: the strip of a window, the second line of a card.
local function stageOf(t)
	if not t then return L["No open order"], 0.7, 0.7, 0.7 end
	if t.stage ~= "lead" then return ns.UI.StageText(t) end
	if ns.Group.UnitFor(t.key) then return L["In your group, asking"], 1, 0.82, 0 end
	if t.looking then return L["Looking up where they are"], 0.7, 0.7, 0.7 end
	local away = ns.UI.AwayText(t)
	if away then return L["Asking, not invited yet"] .. ": " .. away, 1, 0.6, 0.1 end
	if ns.Desk.Away() then return L["You are AFK: not invited"], 1, 0.6, 0.1 end
	if not ns.db.open then return L["Shop closed: not invited"], 1, 0.6, 0.1 end
	return L["Asking, not invited yet"], 0.7, 0.7, 0.7
end
local paint
local ICON_INVITE, ICON_MATS, ICON_WAIT = "Interface\\Icons\\INV_Letter_15", "Interface\\Icons\\INV_Misc_Bag_10", "Interface\\Icons\\INV_Misc_PocketWatch_01"
-- What the big button does: the Desk's next action for this customer, and when there is none, the step that gets
-- them there (the invitation, the materials), or in plain words what is being waited for.
local function nextFor(f, t)
	local D = ns.Desk
	if not t then return nil end
	local a = D.ActionFor(t)
	if a then return a end
	local function idle(text) return { kind = "idle", icon = ICON_WAIT, text = text } end
	if t.stage == "lead" then
		if #D.Open(t) == 0 and #t.lines > 0 then return idle(L["Nothing of this is something you can do"]) end
		if ns.Group.UnitFor(t.key) then -- they are here already: taken on, nothing to invite
			return { kind = "do", icon = ICON_INVITE, text = L["Take %s on"]:format(t.short or f.short), click = function() D.Accept(t, true) end }
		end
		if t.looking then return idle(L["Looking up where they are"]) end
		local away = ns.Where.On() and t.away
		return { kind = "do", icon = ICON_INVITE, text = (away and L["Invite %s anyway"] or L["Invite %s"]):format(t.short or f.short), click = function() D.InviteClick(t) end }
	end
	if t.held then return idle(L["On hold: press Resume to go on"]) end
	if D.NotInGroup(t) then
		return { kind = "do", icon = ICON_INVITE, text = L["Invite %s again"]:format(t.short or f.short), click = function() D.Reinvite(t) end }
	end
	if t.stage == "coming" then return idle(L["Waiting for %s to join your group"]:format(t.short or f.short)) end
	for _, l in ipairs(t.lines) do
		if not l.done and l.state == "materials" then
			return { kind = "do", icon = ICON_MATS, text = L["Materials are missing: see the list"], click = function() f.view = "mats" paint(f) end }
		end
	end
	if t.stage == "waiting" and t.waitingFor == "place" then return idle(L["In another city: it goes on when they are here"]) end
	if t.stage == "waiting" and t.waitingFor == "answer" then return idle(L["Waiting for their answer"]) end
	return nil
end

-- Their name on top: "Anna  is next", and a number only when the windows stand by turn.
local function drawTitle(f, t, width)
	local pos = placeOf(t)
	local number = byTurn() and pos and ("|cffffd100" .. pos .. ".|r ") or ""
	f.title:SetWidth(math.max(60, width))
	f.title:SetText(number .. f.short .. (pos == 1 and (" |cff40e659" .. L["is next"] .. "|r") or ""))
	-- no room for "is next" beside a long name: the name stays whole and its green "1." says it instead
	if pos == 1 and f.title.IsTruncated and f.title:IsTruncated() then f.title:SetText("|cff40e659" .. pos .. ".|r " .. f.short) end
end
-- Several professions can have more sections than fit on screen. Paging never sends a chat line.
local SEND_PAGE = 16
local function openSendMenu(anchor, options, first)
	if #options <= SEND_PAGE then return ns.UI.OpenMenu(anchor, options, true) end
	local page = {}
	if first > 1 then
		page[1] = { text = "|cffffd100< " .. L["Previous page"] .. "|r", pick = function() openSendMenu(anchor, options, first - SEND_PAGE) end }
	end
	for i = first, math.min(first + SEND_PAGE - 1, #options) do page[#page + 1] = options[i] end
	if first + SEND_PAGE <= #options then
		page[#page + 1] = { text = "|cffffd100" .. L["Next page"] .. " >|r", pick = function() openSendMenu(anchor, options, first + SEND_PAGE) end }
	end
	ns.UI.OpenMenu(anchor, page, true)
end
-- The send icons (a module names them with chatSends: the enchanter's book, the materials of their order), rightmost
-- first: at the end of the typing line in a large window, beside "Dismiss" in a small one. Returns how many show.
local function drawSends(f, t)
	-- (an icon two modules both offer, the materials, shows once and comes last, at the far right)
	local sends, seen, last = {}, {}, nil
	for _, m in ipairs(ns.ActiveModules()) do
		if m.chatSends then
			local ok, list = pcall(m.chatSends, f.name, t)
			for _, s in ipairs(ok and type(list) == "table" and list or {}) do
				if type(s) == "table" and not (s.id and seen[s.id]) then
					if s.id then seen[s.id] = true end
					if s.id == "mats" then last = s else sends[#sends + 1] = s end
				end
			end
		end
	end
	-- the core's own: what is still missing of their order, to the auction house (the Materials tab has the same)
	local shop
	if t and t.stage ~= "done" and ns.MatsPanel and ns.MatsPanel.Shop and f.mats and f.mats.owner and #ns.Mats.Sheet(t).buy > 0 then
		local has = ns.Auction.HasAuctionator()
		shop = { id = "shop", icon = "Interface\\Icons\\INV_Misc_Coin_02", title = L["Find the missing materials at the auction house"],
			tip = has and L["At the auction house: Auctionator searches for everything still missing, with the amounts. Anywhere else: the list is saved in Auctionator under this customer's name, and searched by itself when you open the auction house."]
				or L["At an open auction house: searches for the first missing material. With the Auctionator addon, for all of them at once."],
			run = function()
				local said = ns.MatsPanel.Shop(f.mats)
				if said and (f.small or f.view ~= "mats") then ns.Print((f.short or f.name or "?") .. ": " .. said) end
			end }
	end
	while #sends > #(f.sends or {}) - (last and 1 or 0) - (shop and 1 or 0) do table.remove(sends) end
	if shop then sends[#sends + 1] = shop end
	if last then sends[#sends + 1] = last end
	for i, b in ipairs(f.sends or {}) do
		local s = sends[#sends - i + 1]
		b.send = s
		b:SetShown(s ~= nil)
		if s then
			b.icon:SetTexture(s.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
			if b.icon.SetDesaturated then b.icon:SetDesaturated(s.off and true or false) end
			b:SetAlpha(s.off and 0.5 or 1)
			if b.more then b.more:SetShown(s.menu ~= nil and not s.off) end
		end
	end
	return #sends
end
-- The mark button, left of the `slots` send icons that show. Returns 1 when it takes room.
local function drawMark(f, slots)
	local b = f.mark
	if not b then return 0 end
	if Marks.missing then
		if not (InCombatLockdown and InCombatLockdown()) then b:Hide() end
		return 0
	end
	if not (InCombatLockdown and InCombatLockdown()) then -- a secure button: not moved, shown or hidden in a fight
		b:SetShown(f.inGroup and true or false)
		b:ClearAllPoints()
		b:SetSize(f.small and 18 or 20, f.small and 18 or 20)
		if f.small then b:SetPoint("BOTTOMRIGHT", -12 - DISMISS_W - slots * SEND_SMALL, 4)
		else b:SetPoint("BOTTOMRIGHT", -24 - slots * 22, 10) end
	end
	local has = Marks.Of(f.key)
	b.icon:SetTexture(Marks.Texture(has and has > 0 and has or 1))
	if b.icon.SetDesaturated then b.icon:SetDesaturated(not has) end
	b.icon:SetAlpha(has and 1 or 0.45)
	return (b.IsShown and b:IsShown()) and 1 or 0
end
-- The bottom line of a small window: the last thing they said, gold until you have seen it.
local function drawLast(f)
	local all = Ch.Lines(f.key)
	local said
	for i = #all, 1, -1 do
		if not all[i].mine then said = all[i].text break end
	end
	local unread = Ch.Unread(f.key)
	if unread > 0 and f.IsMouseOver and f:IsMouseOver() == true then
		Ch.Read(f.key)
		unread = 0
	end
	f.last.text:SetText((unread > 1 and ("|cff40e659" .. L["%d new"]:format(unread) .. "|r  ") or "") .. (said or ("|cff808080" .. L["Nothing said yet"] .. "|r")))
	if unread > 0 then f.last.text:SetTextColor(1, 0.82, 0) else f.last.text:SetTextColor(0.75, 0.75, 0.75) end
end

function paint(f)
	local t = ns.Desk.FindByUnitName(f.key)
	if t and t.stage == "done" then t = nil end
	local D, lang = ns.Desk, ns.Lang()
	local combat = InCombatLockdown and InCombatLockdown()
	local width, height = (f.GetWidth and f:GetWidth()) or 0, (f.GetHeight and f:GetHeight()) or 0
	if f.w then width, height = f.w, f.h end
	local lines = (t and t.lines) or {}
	-- green for who is in your group, purple for who is not
	local inGroup = ns.Group.UnitFor(f.key) ~= nil
	local side = inGroup and IN or OUT
	f.inGroup = inGroup
	if f.SetBackdropColor then
		f:SetBackdropColor(side.bg[1], side.bg[2], side.bg[3], 1)
		f:SetBackdropBorderColor(side.edge[1], side.edge[2], side.edge[3], 1)
	end
	f.head:SetColorTexture(side.head[1], side.head[2], side.head[3], side.head[4])
	-- where the order stands, and what they owe
	if t then
		local text, r, g, b = stageOf(t)
		if #lines == 0 then text = text .. ": " .. L["asked for an invite"] end
		-- a request the parser is not sure about carries a "?" until you take it
		f.stage:SetText(text .. ((t.weak and t.stage == "lead") and " |cffffd100?|r" or ""))
		f.stage:SetTextColor(r, g, b)
		f.ribbon:SetColorTexture(r, g, b, 0.16)
	else
		f.stage:SetText(L["No open order"])
		f.stage:SetTextColor(0.7, 0.7, 0.7)
		f.ribbon:SetColorTexture(1, 1, 1, 0.05)
	end
	local owesText = ""
	if t and t.stage ~= "lead" then
		local need, paid = D.Required(t), t.paid or 0
		local owes = D.Owes(t)
		if owes > 0 then owesText = L["Owes %s"]:format(ns.Coins(owes))
		elseif need > 0 and paid > 0 then owesText = "|cff40e659" .. L["Paid %s"]:format(ns.Coins(paid)) .. "|r" end
	end
	f.todo:SetText(owesText)
	-- "Open trade": opens a trade with this player whatever the big button is offering, so a portal can be cast and
	-- the trade opened at the same moment. The game lets addons open a trade only through a secure button: it
	-- targets the player by name and trades (no such player nearby: nothing happens).
	if f.trade and not combat then
		local text = f.name and ("/cleartarget\n/targetexact " .. f.name .. "\n/trade") or nil
		if f.trade:GetAttribute("macrotext") ~= text then
			f.trade:SetAttribute("type", text and "macro" or nil)
			f.trade:SetAttribute("macrotext", text)
		end
	end
	-- in your group: "Remove" sits next to their name, away from the order buttons, so it is not hit by mistake
	if f.remove then
		f.remove:SetShown(inGroup and not f.small)
		f.remove:SetEnabled(ns.Group.CanInvite())
	end
	-- the next thing to do for this customer, as a button: the same click the one-key bar would make
	local a = nextFor(f, t)
	f.action = a
	f.next.text:SetText(a and a.text or ("|cff999999" .. L["Nothing to do for them right now"] .. "|r"))
	f.next.icon:SetTexture(a and a.icon or "Interface\\Icons\\INV_Misc_Book_11")
	if f.next.icon.SetDesaturated then f.next.icon:SetDesaturated(not a or a.kind == "idle") end
	f.next.bg:SetColorTexture(1, 0.82, 0, (a and a.kind ~= "idle") and 0.22 or 0.06)
	if not combat then arm(f.next, a) end -- a cast button cannot be changed during a fight

	-- everything this customer is here for: one row per thing, and a click on a row does that thing (this enchant,
	-- that portal), whatever the queue would have done first
	local shown, marked = 0, false
	-- (a small window is as high as its order; one more thing on it shows once the window may grow)
	local maxRows = f.small and math.max(0, math.min(SMALL_ROWS, math.floor((f.h + SMALL_TOP - 24) / ROW_H + 0.01))) or MAX_ROWS
	f.rowOff = math.max(0, math.min(f.rowOff or 0, #lines - maxRows))
	for i = f.rowOff + 1, math.min(#lines, f.rowOff + maxRows) do
		local line = lines[i]
		shown = shown + 1
		local row = f.rows[shown]
		local m = ns.modules[line.module]
		local icon, label = "Interface\\Icons\\INV_Misc_QuestionMark", line.service
		if m and m.short then icon, label = m.short(line, lang) end
		if (line.qty or 1) > 1 and not tostring(label):find(tostring(line.qty), 1, true) then label = line.qty .. " x " .. label end
		local act = D.ActionForLine(t, line)
		-- the addon's own reading, which it is not sure of: the seller says yes or no
		local guess = not line.done and (line.guess or (t.weak and t.stage == "lead")) and true or false
		local state
		if line.done then state = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t"
		elseif line.state and line.state ~= "ready" then state = "|cffff5555" .. ns.Reason(line.state, line.unlock, lang) .. "|r"
		elseif guess then state = "|cffffd100" .. L["guess"] .. "|r"
		elseif a and not marked and a.kind ~= "idle" and a.kind ~= "do" and (a.service == nil or a.service == line.service) and (a.item == nil or a.item == line.item) then
			marked = true
			state = "|cff40e659" .. L["next"] .. "|r"
		elseif t.stage == "lead" then state = ""
		else state = "|cffffd100" .. L["to do"] .. "|r" end
		row.action, row.line, row.ticket, row.guess = act, line, t, guess
		row.icon:SetTexture(icon)
		if row.icon.SetDesaturated then row.icon:SetDesaturated(line.done and true or false) end
		row.label:SetText((line.done and "|cff808080" or "") .. tostring(label) .. (line.done and "|r" or ""))
		row.state:SetText(state)
		row.bg:SetColorTexture(1, guess and 0.82 or 1, guess and 0 or 1, guess and 0.16 or 0.06)
		setLink(row.link, linkOf(line))
		row.yes:SetShown(guess)
		row.yes:SetWidth(guess and 20 or 1)
		row.no:SetShown(not line.done)
		row.no:SetAlpha(guess and 1 or 0.45)
		row.tip = act and act.text or nil
		if not combat then arm(row, act) end
	end
	if not combat then -- a cast button cannot be shown or hidden during a fight
		for i, row in ipairs(f.rows) do row:SetShown(i <= shown) end
		f.rowsShown = shown
	end
	local y = f.rowsTop - (f.rowsShown or shown) * ROW_H
	local hidden = #lines > (f.small and SMALL_ROWS or MAX_ROWS)
	f.more:SetShown(hidden)
	if hidden then
		f.more:SetText(L["%d-%d of %d: the mouse wheel shows the rest"]:format(f.rowOff + 1, f.rowOff + shown, #lines))
		f.more:ClearAllPoints()
		f.more:SetPoint("TOPLEFT", f, "TOPLEFT", 14, y)
		y = y - 14
	end
	if f.small then
		f.stage:SetWidth(0) -- as wide as its words, within reason; the name has the rest
		local sw = math.min(190, (tonumber(f.stage:GetStringWidth()) or 80) + 6)
		f.stage:SetWidth(sw)
		drawTitle(f, t, width - 12 - sw - 8 - 52)
		-- the book and the materials, one click each, between the last thing they said and "Dismiss"
		local sends = drawSends(f, t)
		local room = (sends + drawMark(f, sends)) * SEND_SMALL
		f.todo:SetPoint("BOTTOMRIGHT", -14 - DISMISS_W - room, 8)
		f.last:SetPoint("BOTTOMRIGHT", -12 - DISMISS_W - room, 5)
		drawLast(f)
		return
	end
	-- what you can do with this order: the same buttons as their Desk row
	local acts = {}
	if t and t.stage == "lead" then
		acts = { { inGroup and L["Take on"] or L["Invite"], function() D.InviteClick(t) end, not t.looking }, { L["Dismiss"], function() D.Dismiss(t) end } }
	elseif t then
		-- taken, but not in our group (they were in another one, or left): "Invite" again where "Serve next" was
		local first = { t.pinned and L["Is next"] or L["Serve next"], function() D.ServeNext(t) end, not t.pinned }
		if D.NotInGroup(t) then first = { L["Invite"], function() D.Reinvite(t) end } end
		acts = { first,
			{ t.held and L["Resume"] or L["Hold"], function() D.Hold(t) end }, { L["Dismiss"], function() D.Dismiss(t) end } }
	elseif not ns.Group.UnitFor(f.key) then
		acts = { { L["Invite"], function() ns.Group.InviteClicked(f.name) end } }
	end
	local E = ns.Enchanting
	if E and E.usable() and ns.Picker then
		acts[#acts + 1] = { L["+ Enchant"], function() ns.Picker.Open(f.name, f) end }
	end
	y = y - 3
	local bw = (width - 20 + 3) / math.max(3, #acts)
	for i, b in ipairs(f.acts) do
		local act = acts[i]
		b:SetShown(act ~= nil)
		b:SetSize(bw - 3, 22)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f, "TOPLEFT", 10 + (i - 1) * bw, y)
		if act then
			b:SetText(act[1])
			b.act = act[2]
			b:SetEnabled(act[3] ~= false)
		end
	end
	y = y - 28
	-- the two tabs: the conversation, or the materials of the order; beside them what you know about the customer
	local sheet = ns.Mats.Sheet(t)
	local onMats = f.view == "mats"
	local unread = onMats and Ch.Unread(f.key) or 0
	local count, tabsW = "", 0
	if sheet.kinds > 0 then count = " " .. (sheet.ready >= sheet.kinds and "|cff40e659" or "|cffff9919") .. sheet.ready .. "/" .. sheet.kinds .. "|r"
	elseif #sheet.loose > 0 then count = " |cffffd100?|r" end
	for i, d in ipairs({ { L["Chat"] .. (unread > 0 and (" |cff40e659" .. unread .. "|r") or ""), not onMats }, { L["Materials"] .. count, onMats } }) do
		local b = f.views[i]
		b.text:SetText(d[1])
		b.text:SetTextColor(1, d[2] and 0.82 or 1, d[2] and 0 or 1)
		b.line:SetShown(d[2])
		b.bg:SetColorTexture(1, 1, 1, d[2] and 0.1 or 0.04)
		local tw = math.max(64, (tonumber(b.text:GetStringWidth()) or 50) + 18)
		tabsW = tabsW + tw + 3
		b:SetSize(tw, 20)
		b:ClearAllPoints()
		if i == 1 then b:SetPoint("TOPLEFT", f, "TOPLEFT", 10, y) else b:SetPoint("LEFT", f.views[1], "RIGHT", 3, 0) end
	end
	local sub = ""
	local card = ns.db.customers[f.key] or (t and ns.db.customers[t.key])
	if card and card.note and card.note ~= "" then sub = "|cff40e659" .. card.note .. "|r" end
	if card and (card.visits or 0) > 0 then
		sub = sub .. (sub ~= "" and "   " or "") .. L["%d visits, paid %s"]:format(card.visits, ns.Coins(card.paid or 0))
	end
	f.sub:SetText(sub)
	f.sub:ClearAllPoints()
	f.sub:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, y - 4)
	f.sub:SetWidth(math.max(10, width - 10 - tabsW - 18))
	y = y - 25
	-- quick replies, in the customer's language: two rows of three where the window is tall enough
	local quick = ns.Quick((t and t.lang) or ns.Lang())
	local quickRows = (#quick > 3 and height + y - 82 >= 110) and 2 or 1
	local qw = (width - 24 + 2) / 3
	for i, b in ipairs(f.quick or {}) do
		local line = i <= quickRows * 3 and quick[i] or nil
		b:SetShown(line ~= nil)
		if line then
			b.line = line
			b:SetText(line)
			b:SetSize(qw - 2, 20)
			b:ClearAllPoints()
			b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12 + ((i - 1) % 3) * qw, 35 + (quickRows - math.ceil(i / 3)) * 22)
		end
	end
	local bottom = 38 + quickRows * 22
	f.viewW = width - 24
	local viewH = math.max(20, height + y - bottom)
	for _, v in ipairs({ f.lines, f.mats }) do
		v:ClearAllPoints()
		v:SetPoint("TOPLEFT", f, "TOPLEFT", 12, y)
		v:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, bottom)
	end
	f.lines:SetShown(not onMats)
	f.mats:SetShown(onMats)
	if onMats then
		f.mats.width, f.mats.height = f.viewW, viewH
		if ns.MatsPanel then ns.MatsPanel.Paint(f.mats, t, sheet) end
	else
		drawTalk(f, viewH)
	end
	local sent = drawSends(f, t)
	sent = sent + drawMark(f, sent)
	f.box:SetPoint("RIGHT", -24 - sent * 22 - (sent > 0 and 2 or 0), 0)
	-- where what you send from here goes
	local party = Ch.Route(f.name) == "p"
	f.via:SetText((party and "|cffaaaaff" or "|cffff9cff") .. (party and L["Party"] or L["Whisper"]) .. "|r |TInterface\\ChatFrame\\ChatFrameExpandArrow:9|t")
	drawTitle(f, t, width - 12 - (f.compact and 94 or 12) - 66) -- up to "Remove"
	if f:IsShown() and not onMats then Ch.Read(f.key) end
end

-- Large or small (not during a fight: the next step and the rows are the game's protected buttons).
local function shape(f, small)
	if f.small == small then return end
	f.small = small
	f.rowsTop = small and SMALL_TOP or LARGE_TOP
	local top = small and -31 or -53
	for _, b in ipairs({ f.next, f.trade }) do
		b:ClearAllPoints()
		b:SetHeight(small and 28 or 32)
	end
	f.trade:SetPoint("TOPRIGHT", f, "TOPRIGHT", -9, top)
	f.next:SetPoint("TOPLEFT", f, "TOPLEFT", 10, top)
	f.next:SetPoint("TOPRIGHT", f, "TOPRIGHT", -95, top)
	for i, row in ipairs(f.rows) do
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, f.rowsTop - (i - 1) * ROW_H)
		row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, f.rowsTop - (i - 1) * ROW_H)
	end
	f.stage:ClearAllPoints()
	f.todo:ClearAllPoints()
	if small then
		f.stage:SetFontObject("GameFontHighlightSmall")
		f.stage:SetJustifyH("RIGHT")
		f.stage:SetPoint("TOPRIGHT", -52, -12)
		f.todo:SetFontObject("GameFontHighlightSmall")
		f.todo:SetPoint("BOTTOMRIGHT", -14 - DISMISS_W, 8)
	else
		f.stage:SetFontObject("GameFontNormal")
		f.stage:SetJustifyH("LEFT")
		f.stage:SetPoint("LEFT", f.ribbon, "LEFT", 6, 0)
		f.stage:SetPoint("RIGHT", f.todo, "LEFT", -8, 0)
		f.todo:SetFontObject("GameFontHighlight")
		f.todo:SetPoint("RIGHT", f.ribbon, "RIGHT", -6, 0)
	end
	for _, w in ipairs(f.largeOnly) do w:SetShown(not small) end
	if small then
		for _, list in ipairs({ f.acts, f.quick }) do
			for _, b in ipairs(list) do b:Hide() end
		end
		f.lines:Hide()
		f.mats:Hide()
	end
	for i, b in ipairs(f.sends) do
		b:ClearAllPoints()
		b:SetSize(small and 18 or 20, small and 18 or 20)
		if small then b:SetPoint("BOTTOMRIGHT", -12 - DISMISS_W - (i - 1) * SEND_SMALL, 4)
		else b:SetPoint("BOTTOMRIGHT", -24 - (i - 1) * 22, 10) end
	end
	f.last:SetShown(small)
	f.dismiss:SetShown(small)
	local art = small and "RedButton-Expand" or "RedButton-Condense"
	if f.sizer.SetNormalAtlas then
		pcall(f.sizer.SetNormalAtlas, f.sizer, art)
		pcall(f.sizer.SetPushedAtlas, f.sizer, art .. "-Pressed")
	else f.sizer:SetText(small and "+" or "_") end
end

local views -- the conversations in their order, below
local function hideTabs()
	if frame and frame:IsShown() and not fighting() then frame:Hide() end
end
local function showTalk(i)
	local t = talks[i]
	if not t then return hideTabs() end
	-- the names along the top stand in the same order as separate windows would (not while the mouse is on them)
	if not (frame.IsMouseOver and frame:IsMouseOver() == true and frame.key == t.key and frame:IsShown()) then
		local list = views()
		for n, v in ipairs(list) do talks[n] = v.talk end
	end
	if frame.key ~= t.key then frame.back, frame.rowOff, frame.view = 0, 0, "chat" end
	frame.key, frame.name, frame.short = t.key, t.name, t.short
	for n, b in ipairs(frame.tabs) do
		local x = talks[n]
		b:SetShown(x ~= nil)
		if x then
			local unread = Ch.Unread(x.key)
			local pos = placeOf(ns.Desk.FindByUnitName(x.key))
			b:SetText((ns.Group.UnitFor(x.key) and "|cff59e673" or "|cffc0a0ff") .. (byTurn() and pos and (pos .. ". ") or "") .. x.short .. "|r" .. (unread > 0 and x.key ~= t.key and (" |cff40e659" .. unread .. "|r") or ""))
			b:SetEnabled(x.key ~= t.key)
		end
	end
	paint(frame)
end

local function smallFont(b)
	for _, set in ipairs({ { "SetNormalFontObject", "GameFontNormalSmall" }, { "SetHighlightFontObject", "GameFontHighlightSmall" },
		{ "SetDisabledFontObject", "GameFontDisableSmall" } }) do
		if b[set[1]] then b[set[1]](b, set[2]) end
	end
end
local function tooltip(b, fill)
	local hook = b.HookScript and "HookScript" or "SetScript"
	b[hook](b, "OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		fill(self)
		GameTooltip:Show()
	end)
	b[hook](b, "OnLeave", function() GameTooltip:Hide() end)
end
-- Every chat window of this kind takes the size set by the corner of one of them.
local function resizeAll()
	if InCombatLockdown and InCombatLockdown() then return end -- they hold cast buttons: the game refuses it in a fight
	local function one(f)
		if not f then return end
		f.w, f.h = sizeOf(f.compact)
		f:SetSize(f.w, f.h)
	end
	one(frame) -- (the separate ones: when they are placed again, below)
end
-- The corner that is dragged to size the windows.
local function addGrip(f)
	if not f.SetResizable then return end
	f:SetResizable(true)
	if f.SetResizeBounds then pcall(f.SetResizeBounds, f, MIN_W, MIN_H, MAX_W, MAX_H)
	elseif f.SetMinResize then pcall(f.SetMinResize, f, MIN_W, MIN_H) pcall(f.SetMaxResize, f, MAX_W, MAX_H) end
	local key = f.compact and "chatSize" or "chatSizeOne"
	local g = CreateFrame("Button", nil, f)
	f.grip = g
	g:SetSize(16, 16)
	g:SetPoint("BOTTOMRIGHT", -4, 4)
	g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	g:SetScript("OnMouseDown", function(_, button)
		if button == "RightButton" or (ns.Look and ns.Look.Locked()) or (InCombatLockdown and InCombatLockdown()) then return end
		f.sizing = true
		f:StartSizing("BOTTOMRIGHT")
	end)
	local function stop(_, button)
		if button == "RightButton" then
			ns.db.ui[key] = nil
		elseif f.sizing then
			f:StopMovingOrSizing()
			local w, h = f:GetSize()
			if tonumber(w) and tonumber(h) then ns.db.ui[key] = { w = math.floor(w + 0.5), h = math.floor(h + 0.5) } end
		else return end
		f.sizing = nil
		resizeAll()
		if not f.compact then
			local point, _, relPoint, x, y = f:GetPoint(1)
			ns.db.ui.chat = { point = point, relPoint = relPoint, x = x, y = y }
		end
		Chat.ApplyLook()
	end
	g:SetScript("OnMouseUp", stop)
	f:SetScript("OnSizeChanged", function(self, w, h)
		if not (self.sizing and self.key and tonumber(w) and tonumber(h)) then return end
		self.w, self.h = w, h
		local now = GetTime()
		if now - (self.sizedAt or 0) < 0.03 then return end
		self.sizedAt = now
		paint(self)
	end)
	tooltip(g, function()
		GameTooltip:SetText(L["Drag: the chat windows larger or smaller"])
		GameTooltip:AddLine(L["Right-click: back to the usual size."], 1, 1, 1, true)
	end)
end

-- "Dismiss" on a small window: the order off the list and the window gone, also for someone in the group. The next
-- window moves up under the mouse, so a second click right after does not count: it would dismiss the next customer.
local dismissedAt
local function dismiss(f, forever)
	local now = GetTime()
	if not f.key or (dismissedAt and now - dismissedAt < 0.6) then return end
	dismissedAt = now
	local talk
	for _, x in ipairs(talks) do if x.win == f then talk = x end end
	local t = ns.Desk.FindByUnitName(f.key)
	if t and t.stage ~= "done" then
		if forever then ns.Desk.Ignore(t) else ns.Desk.Dismiss(t) end
	end
	for _, x in ipairs(talks) do -- (dismissing may have closed it already)
		if x == talk then Chat.Close(x.key) break end
	end
end

-- compact = one of the separate windows (no strip of names).
local function build(name, compact)
	local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	local up = compact and 0 or -26 -- the one window has the strip of names on top
	f.compact, f.view = compact, "chat"
	f.w, f.h = sizeOf(compact)
	f:SetSize(f.w, f.h)
	if f.SetBackdrop then
		-- (a pale edge, which takes the green or purple; the gold one would turn it brown)
		f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
		f:SetBackdropColor(0.06, 0.05, 0.04, 1) -- solid: nothing behind shows through
	end
	f:SetFrameStrata("HIGH") -- same layer as the main window, so whichever you click comes to the front
	if f.SetToplevel then f:SetToplevel(true) end
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnMouseDown", function(self) if self.Raise then self:Raise() end end)
	f:SetScript("OnDragStart", function(self) if (ns.Look and ns.Look.Locked()) or (InCombatLockdown and InCombatLockdown()) then return end self.moving = true self:StartMoving() end)
	if ns.Look then ns.Look.Apply(f) end
	f:SetScript("OnDragStop", function(self)
		if not self.moving then return end
		self.moving = nil
		self:StopMovingOrSizing()
		local point, _, relPoint, x, y = self:GetPoint(1)
		local at = { point = point, relPoint = relPoint, x = x, y = y }
		if compact then
			Chat.Moved(self) -- the separate windows stand in one block: moving one moves them all
		else
			ns.db.ui.chat = at
		end
	end)
	-- The spell buttons protect their whole window. Only the player's click on the X may hide
	-- it in combat. The ordinary handler then forgets this window, leaving the order alone.
	local close = CreateFrame("Button", nil, f, "SecureFrameTemplate,UIPanelCloseButton")
	f.close = close
	close:SetPoint("TOPRIGHT", 0, 0)
	close:SetScript("OnClick", function()
		if compact and f.key then Chat.Close(f.key)
		elseif f:IsShown() and not fighting() then f:Hide() end
	end)
	if SecureHandlerWrapScript then
		SecureHandlerWrapScript(close, "OnClick", close, [[ self:GetParent():Hide(true) ]])
	end
	if compact then
		tooltip(close, function()
			GameTooltip:SetText(L["Close this window"])
			GameTooltip:AddLine(L["Their order stays on your list. Dismiss takes it off."], 1, 1, 1, true)
		end)
	end
	f.head = f:CreateTexture(nil, "BORDER")
	f.head:SetPoint("TOPLEFT", 6, -5)
	f.head:SetPoint("TOPRIGHT", -6, -5)
	f.head:SetHeight(compact and 25 or 51)
	f.largeOnly = {} -- what a small window leaves out
	if compact then
		f.sizer = CreateFrame("Button", nil, f, not close.SetNormalAtlas and "UIPanelButtonTemplate" or nil)
		f.sizer:SetSize(20, 20)
		f.sizer:SetPoint("TOPRIGHT", -27, -6)
		f.sizer:SetScript("OnClick", function() Chat.Size(f) end)
		tooltip(f.sizer, function()
			GameTooltip:SetText(f.small and L["Make this window large"] or L["Make this window small"])
			GameTooltip:AddLine(f.small and L["The conversation, the quick replies, the materials and the other buttons."]
				or L["Only the order and the next step. How the windows start is in Settings > Look."], 1, 1, 1, true)
		end)
	end
	-- smaller / larger, right on the window (the same size as Settings > Look > Chat window size)
	for i, d in ipairs({ { "+", 0.1 }, { "-", -0.1 } }) do
		local z = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		z:SetSize(20, 18)
		z:SetPoint("TOPRIGHT", (compact and -49 or -28) - (i - 1) * 21, -7)
		z:SetText(d[1])
		f.largeOnly[i] = z
		z:SetScript("OnClick", function()
			local v = (tonumber(ns.db.ui.chatScale) or 1) + d[2]
			ns.db.ui.chatScale = math.max(0.7, math.min(2, math.floor(v * 10 + 0.5) / 10))
			Chat.ApplyLook()
		end)
		z:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(d[2] > 0 and L["Larger chat windows"] or L["Smaller chat windows"])
			GameTooltip:Show()
		end)
		z:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end

	f.tabs = {}
	for i = 1, compact and 0 or MAX_TABS do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetSize(72, 20)
		b:SetPoint("TOPLEFT", 10 + (i - 1) * 74, -8)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		b:SetScript("OnClick", function(_, btn)
			if btn == "RightButton" then table.remove(talks, i) showTalk(1) else showTalk(i) end
		end)
		f.tabs[i] = b
	end
	-- the title row: "1. Anna  is next" on the left; "Remove" in a fixed place on the right, clear of the size buttons
	-- and the close button (kept free while it is hidden, so nothing jumps). A long name ends in "...".
	local REMOVE_W = 60
	f.remove = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.remove:SetSize(REMOVE_W, 18)
	f.remove:SetPoint("TOPRIGHT", compact and -94 or -12, -7 + up)
	smallFont(f.remove)
	f.remove:SetText("|cffff8080" .. L["Remove"] .. "|r")
	f.remove:SetScript("OnClick", function()
		if ns.Group.Remove(f.name) then
			if ns.Log then ns.Log("invite", L["Removed %s from the group"]:format(f.short or f.name)) end
		else
			ns.Print(L["You can't remove them: you are not the group leader."])
		end
	end)
	tooltip(f.remove, function() GameTooltip:SetText(L["Remove from the group"]) end)
	f.remove:Hide()
	f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.title:SetPoint("TOPLEFT", 12, -8 + up)
	f.title:SetJustifyH("LEFT")
	f.title:SetWordWrap(false)
	-- where the order stands on the left, what they owe on the right
	f.ribbon = f:CreateTexture(nil, "ARTWORK")
	f.ribbon:SetPoint("TOPLEFT", 6, -30 + up)
	f.ribbon:SetPoint("TOPRIGHT", -6, -30 + up)
	f.ribbon:SetHeight(20)
	f.todo = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.todo:SetPoint("RIGHT", f.ribbon, "RIGHT", -6, 0)
	f.todo:SetJustifyH("RIGHT")
	f.stage = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.stage:SetPoint("LEFT", f.ribbon, "LEFT", 6, 0)
	f.stage:SetPoint("RIGHT", f.todo, "LEFT", -8, 0)
	f.stage:SetJustifyH("LEFT")
	f.stage:SetWordWrap(false)
	-- the next action for this customer: a cast, a trade, putting their order in the trade window, the invitation.
	-- It and "Open trade" are secure buttons: anchored only to the window, and never moved.
	local TRADE_W = 82
	f.trade = CreateFrame("Button", name and (name .. "Trade") or nil, f, "SecureActionButtonTemplate,UIPanelButtonTemplate")
	f.trade:SetSize(TRADE_W, 32)
	f.trade:SetPoint("TOPRIGHT", f, "TOPRIGHT", -9, -53 + up)
	smallFont(f.trade)
	f.trade:RegisterForClicks("AnyUp", "AnyDown")
	f.trade:SetText(L["Open trade"])
	tooltip(f.trade, function()
		GameTooltip:AddLine(L["Open trade"])
		GameTooltip:AddLine(L["Opens a trade with this player, whatever else you are doing. They must be next to you. Your target changes to them."], 1, 1, 1, true)
	end)
	local nb = CreateFrame("Button", name and (name .. "Next") or nil, f, "SecureActionButtonTemplate")
	f.next = nb
	nb:SetHeight(32)
	nb:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -53 + up)
	nb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -13 - TRADE_W, -53 + up)
	nb:RegisterForClicks("AnyUp", "AnyDown")
	nb.bg = nb:CreateTexture(nil, "BACKGROUND")
	nb.bg:SetAllPoints()
	nb.bg:SetColorTexture(1, 0.82, 0, 0.22)
	nb:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
	nb.icon = nb:CreateTexture(nil, "ARTWORK")
	nb.icon:SetSize(26, 26)
	nb.icon:SetPoint("LEFT", 3, 0)
	nb.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	nb.text = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	nb.text:SetPoint("LEFT", nb.icon, "RIGHT", 7, 0)
	nb.text:SetPoint("RIGHT", -4, 0)
	nb.text:SetJustifyH("LEFT")
	nb.text:SetWordWrap(true) -- "Open trade with Anna  -  weapon Crusader" needs two lines
	if nb.text.SetMaxLines then nb.text:SetMaxLines(2) end
	-- the next step is "open the trade": the mark goes on with the same press, when that is switched on; and a
	-- press with nothing protected of its own takes off an icon that is a minute old
	nb:SetScript("PreClick", function(self, _, down)
		local a = f.action
		if not a or a.macro or (a.kind == "spell" and a.spell) or (a.kind == "item" and a.itemUse) then return end
		local set
		if a.kind == "trade" and Marks.Auto() then set = Marks.Arm(self, f.key, down, false) end
		if not set then Marks.ArmDue(self, down) end -- an icon set a minute ago goes with this press
	end)
	nb:SetScript("PostClick", function(self, _, down)
		-- a cast started by the button itself: its module looks at the result when the button is released
		if f.action and f.action.afterClick then
			if not down then pcall(f.action.afterClick, f.action) end
			return
		end
		local now = GetTime() -- a click arrives twice (down and up): act once
		if now - (self.last or 0) < 0.5 then return end
		self.last = now
		if f.action then ns.Desk.ClickAction(f.action) end
	end)
	tooltip(nb, function()
		GameTooltip:SetText(f.action and f.action.text or L["Nothing to do for them right now"])
		local t = f.key and ns.Desk.FindByUnitName(f.key)
		local why = t and t.stage == "lead" and not t.accepted and ns.Desk.WhyNot(t)
		if why then GameTooltip:AddLine(why, 1, 0.6, 0.1, true) end -- why the addon did not invite them by itself
		GameTooltip:AddLine(L["Click to do the next thing for this customer: cast, open the trade, or put their order in it."], 1, 1, 1, true)
	end)
	-- the rows of the order, each one a button that does its own thing
	f.rows, f.rowsTop = {}, -89 + up
	local function scrollRows(_, delta)
		if InCombatLockdown and InCombatLockdown() then return end
		f.rowOff = math.max(0, (f.rowOff or 0) - delta)
		paint(f)
	end
	for i = 1, MAX_ROWS do
		local row = CreateFrame("Button", name and (name .. "Row" .. i) or nil, f, "SecureActionButtonTemplate")
		row:SetHeight(ROW_H - 1)
		row:SetPoint("TOPLEFT", f, "TOPLEFT", 10, f.rowsTop - (i - 1) * ROW_H)
		row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, f.rowsTop - (i - 1) * ROW_H)
		row:RegisterForClicks("AnyUp", "AnyDown")
		row.bg = row:CreateTexture(nil, "BACKGROUND")
		row.bg:SetAllPoints()
		row.bg:SetColorTexture(1, 1, 1, 0.06)
		row:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(17, 17)
		row.icon:SetPoint("LEFT", 3, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		-- right to left: take it off / no, yes (a guess only), send the recipe, where this line stands
		for _, d in ipairs({ { "no", "Interface\\RaidFrame\\ReadyCheck-NotReady" }, { "yes", "Interface\\RaidFrame\\ReadyCheck-Ready" } }) do
			local b = CreateFrame("Button", nil, row)
			b:SetSize(20, 20)
			b.icon = b:CreateTexture(nil, "ARTWORK")
			b.icon:SetSize(16, 16)
			b.icon:SetPoint("CENTER")
			b.icon:SetTexture(d[2])
			if b.SetHighlightTexture then b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD") end
			row[d[1]] = b
		end
		row.no:SetPoint("RIGHT", -2, 0)
		row.yes:SetPoint("RIGHT", row.no, "LEFT", -2, 0)
		row.no:SetScript("OnClick", function()
			if not (row.ticket and row.line) then return end
			if row.guess then ns.Desk.RejectLine(row.ticket, row.line) else ns.Desk.RemoveLine(row.ticket, row.line) end
		end)
		row.yes:SetScript("OnClick", function() if row.ticket and row.line then ns.Desk.ApproveLine(row.ticket, row.line) end end)
		tooltip(row.yes, function()
			GameTooltip:SetText(L["Yes, that is what they want"])
			GameTooltip:AddLine(L["The addon was guessing. Accepted, it is an order like any other."], 1, 1, 1, true)
		end)
		tooltip(row.no, function()
			GameTooltip:SetText(row.guess and L["No, dismiss it"] or L["Take it off their order"])
			GameTooltip:AddLine(L["Nothing is said to the customer."], 1, 1, 1, true)
		end)
		row.link = linkButton(row, f)
		row.link:SetPoint("RIGHT", row.yes, "LEFT", -2, 0)
		row.state = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		row.state:SetPoint("RIGHT", row.link, "LEFT", -3, 0)
		row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		row.label:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
		row.label:SetPoint("RIGHT", row.state, "LEFT", -6, 0)
		row.label:SetJustifyH("LEFT")
		row.label:SetWordWrap(false)
		row:SetScript("PostClick", function(self, _, down)
			if self.action and self.action.afterClick then
				if not down then pcall(self.action.afterClick, self.action) end
				return
			end
			local now = GetTime()
			if now - (self.last or 0) < 0.5 then return end
			self.last = now
			if self.action then ns.Desk.ClickAction(self.action) end
		end)
		tooltip(row, function(self)
			GameTooltip:SetText(self.tip or self.label:GetText() or "")
			GameTooltip:AddLine(self.action and L["Click to do this one now."] or L["Nothing to click here right now: it is done, or the customer is not ready for it."], 1, 1, 1, true)
		end)
		row:EnableMouseWheel(true)
		row:SetScript("OnMouseWheel", scrollRows)
		row:Hide()
		f.rows[i] = row
	end
	f.more = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") -- "1-6 of 9"
	f.more:SetTextColor(0.8, 0.8, 0.8)
	f.more:Hide()
	-- what you can do with this customer, right here: the same buttons as their Desk row
	f.acts = {}
	for i = 1, 4 do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		b:SetScript("OnClick", function(self) if self.act then self.act() end end)
		f.acts[i] = b
	end
	-- the conversation, or the materials of the order: which of the two is on view
	f.views = {}
	for i, d in ipairs({ { "chat", "What you and this customer said." },
		{ "mats", "What their order takes, what is here already, what is missing, and the way to the auction house." } }) do
		local b = CreateFrame("Button", name and (name .. "View" .. i) or nil, f)
		b:SetHeight(20)
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints()
		b.line = b:CreateTexture(nil, "ARTWORK")
		b.line:SetPoint("BOTTOMLEFT")
		b.line:SetPoint("BOTTOMRIGHT")
		b.line:SetHeight(2)
		b.line:SetColorTexture(1, 0.82, 0, 0.9)
		b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.text:SetPoint("CENTER", 0, 1)
		b:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
		b:SetScript("OnClick", function()
			f.view = d[1]
			paint(f)
		end)
		tooltip(b, function() GameTooltip:SetText(L[d[2]], 1, 1, 1, 1, true) end)
		f.views[i] = b
	end
	-- your note on them, and their visits
	f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.sub:SetJustifyH("RIGHT")
	f.sub:SetWordWrap(false)

	-- whispered, or said in party chat: what you type and your quick replies
	f.via = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.via:SetSize(74, 22)
	f.via:SetPoint("BOTTOMLEFT", 10, 9)
	smallFont(f.via)
	f.via:SetScript("OnClick", function(self)
		local party = Ch.Route(f.name) == "p"
		local function go(v) return function() Ch.SetRoute(f.name, v) paint(f) end end
		GameTooltip:Hide()
		ns.UI.OpenMenu(self, {
			{ text = L["Whisper"], checked = not party, pick = go("w") },
			{ text = ns.Group.UnitFor(f.key) and L["Party chat"] or L["Party chat, once they are in your group"], checked = party, pick = go("p") },
		}, "left")
	end)
	tooltip(f.via, function()
		GameTooltip:SetText(L["Whisper or party chat"])
		GameTooltip:AddLine(L["Where what you type here and your quick replies go, for this customer. Party chat needs them in your group; until then it is whispered."], 1, 1, 1, true)
	end)
	f.box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	f.box:SetHeight(20)
	f.box:SetPoint("BOTTOMLEFT", 92, 10)
	f.box:SetPoint("RIGHT", -24, 0)
	f.box:SetAutoFocus(false)
	f.box:SetMaxLetters(255)
	f.box:SetScript("OnEnterPressed", function(self)
		Ch.Say(f.name, self:GetText())
		self:SetText("")
	end)
	f.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	-- things to send with one click, as small icons at the end of the typing line (a module names them with
	-- chatSends: the enchanter's book, the materials of their order). No icon, no room taken: the line is full width.
	f.sends = {}
	for i = 1, 4 do
		local b = CreateFrame("Button", name and (name .. "Send" .. i) or nil, f)
		b:SetSize(20, 20)
		b:SetPoint("BOTTOMRIGHT", -24 - (i - 1) * 22, 10)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetAllPoints()
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		if b.SetHighlightTexture then b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD") end
		-- a small arrow in the corner when a right-click offers a choice (one enchant out of several)
		b.more = b:CreateTexture(nil, "OVERLAY")
		b.more:SetSize(10, 10)
		b.more:SetPoint("BOTTOMRIGHT", 2, -2)
		b.more:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
		b.more:Hide()
		if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
		b:SetScript("OnClick", function(self, button)
			local s = self.send
			if not s or s.off then return end
			if button == "RightButton" then
				if s.menu then
					local ok, options = pcall(s.menu)
					if ok and type(options) == "table" and #options > 0 then
						GameTooltip:Hide()
						return openSendMenu(self, options, 1)
					end
				end
				-- An older profession module may still offer only a whole book. Never send it by mistake.
				if s.id == "enchBook" or s.id == "profBook" then
					return ns.Print(L["No book sections available. Check that the BFF modules are up to date and open your profession window once."])
				end
				if s.menu then return end
			end
			if s.run then pcall(s.run) end
		end)
		b:SetScript("OnEnter", function(self)
			local s = self.send
			if not s then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(tostring(s.title or ""))
			if s.tip then GameTooltip:AddLine(s.tip, 1, 1, 1, true) end
			if s.menu and not s.off and s.menuTip then GameTooltip:AddLine(s.menuTip, 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:Hide()
		f.sends[i] = b
	end

	-- the mark: a raid icon over their head, to find them in a crowd. A secure button: the game lets nothing else
	-- set an icon (Core/Marks.lua). Shown for someone in your group, left of the send icons.
	local mk = CreateFrame("Button", name and (name .. "Mark") or nil, f, "SecureActionButtonTemplate")
	f.mark = mk
	mk:SetSize(20, 20)
	mk:SetPoint("BOTTOMRIGHT", -24, 10)
	mk:RegisterForClicks("AnyUp", "AnyDown")
	mk.icon = mk:CreateTexture(nil, "ARTWORK")
	mk.icon:SetAllPoints()
	if mk.SetHighlightTexture then mk:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD") end
	mk:SetScript("PreClick", function(self, _, down)
		local step, why = Marks.Arm(self, f.key, down, true)
		self.why = self.why or (not step and why) or nil
	end)
	mk:SetScript("PostClick", function(self, _, down)
		if down then return end
		if self.why then Marks.Explain(self.why) end
		self.why = nil
		paint(f)
	end)
	tooltip(mk, function()
		GameTooltip:SetText(Marks.Of(f.key) and L["Take the mark off"] or L["Mark this customer"])
		GameTooltip:AddLine(L["Puts a raid icon over their head, so you find them in a crowd. Your group sees it too. Click again to take it off."], 1, 1, 1, true)
	end)
	mk:Hide()

	-- quick replies: the lines you type all day, one click each (party chat when they are in your group)
	f.quick = {}
	for i = 1, ns.QUICK_MAX or 6 do
		local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		local fs = b.GetFontString and b:GetFontString()
		if fs and fs.SetWordWrap then fs:SetWordWrap(false) end
		b:SetScript("OnClick", function(self)
			if self.line and f.name then Ch.Quick(f.name, self.line) end
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(self.line or "")
			GameTooltip:AddLine(L["Sent to this customer, whispered or in party chat as chosen beside the typing line. Edit the list in the Texts window (/bff texts)."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.quick[i] = b
	end

	f.lines = CreateFrame("Frame", nil, f)
	if f.lines.SetClipsChildren then f.lines:SetClipsChildren(true) end
	f.text = f.lines:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.text:SetPoint("BOTTOMLEFT")
	f.text:SetPoint("BOTTOMRIGHT")
	f.text:SetJustifyH("LEFT")
	f.text:SetJustifyV("BOTTOM")
	f.text:SetWordWrap(true)
	if f.text.SetSpacing then f.text:SetSpacing(3) end
	f.lines:EnableMouseWheel(true)
	f.lines:SetScript("OnMouseWheel", function(_, delta)
		f.back = math.max(0, (f.back or 0) + (delta > 0 and 3 or -3))
		paint(f)
	end)
	-- (a file added by an update is read only when the game starts: after a mere /reload the panel can be missing)
	f.mats = ns.MatsPanel and ns.MatsPanel.Build(f) or CreateFrame("Frame", nil, f)
	addGrip(f)
	if compact then
		-- in the corner of a small window, away from the big button: dismiss this customer
		f.dismiss = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
		f.dismiss:SetSize(DISMISS_W, 18)
		f.dismiss:SetPoint("BOTTOMRIGHT", -8, 4)
		smallFont(f.dismiss)
		f.dismiss:SetText("|cffff8080" .. L["Dismiss"] .. "|r")
		f.dismiss:SetScript("OnClick", function() dismiss(f, IsShiftKeyDown and IsShiftKeyDown()) end)
		tooltip(f.dismiss, function()
			GameTooltip:SetText(L["Dismiss"])
			GameTooltip:AddLine(L["Takes their order off your list and closes this window. Shift-click: never show this player again."], 1, 1, 1, true)
			GameTooltip:AddLine(L["Nothing is said to the customer."], 0.6, 0.6, 0.6, true)
		end)
		-- a small window's bottom line: the last thing they said; the pointer shows the last few, a click the whole window
		f.last = CreateFrame("Button", nil, f)
		f.last:SetHeight(16)
		f.last:SetPoint("BOTTOMLEFT", 10, 5)
		f.last:SetPoint("BOTTOMRIGHT", -12 - DISMISS_W, 5)
		f.last:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
		f.last.text = f.last:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		f.last.text:SetPoint("LEFT", 3, 0)
		f.last.text:SetPoint("RIGHT", f.todo, "LEFT", -6, 0)
		f.last.text:SetJustifyH("LEFT")
		f.last.text:SetWordWrap(false)
		f.last:SetScript("OnClick", function() Chat.Size(f) end)
		tooltip(f.last, function()
			GameTooltip:SetText(f.short or "?")
			local all = Ch.Lines(f.key)
			for i = math.max(1, #all - 5), #all do
				local l = all[i]
				local look = l.mine and ME or THEM
				GameTooltip:AddLine(("|cff%s%s:|r %s"):format(look.name, l.mine and L["me"] or (f.short or ""), l.text or ""), look.body[1], look.body[2], look.body[3], true)
			end
			GameTooltip:AddLine(L["Click to write to them"], 0.6, 0.6, 0.6)
			Ch.Read(f.key)
		end)
		for _, w in ipairs({ f.ribbon, f.views[1], f.views[2], f.sub, f.via, f.box, f.grip }) do f.largeOnly[#f.largeOnly + 1] = w end
	end
	applyLook(f)
	f:Hide()
	return f
end


-- The open conversation with this player. The game writes one name several ways ("Anna", "Anna Stone",
-- "Anna-Market"), so a conversation is also found under its older spelling or by the first name, and is then
-- carried over to the current spelling: one player never gets a second window.
local function first(key) return (key or ""):match("^[^ %-]+") or key end
-- Size of the chat windows and of the text in them (Settings > Look), on top of the addon's general scale.
local function chatScale()
	local base = ns.Look and tonumber(ns.Look.Get().scale) or 1
	local own = math.max(0.7, math.min(2, tonumber(ns.db.ui.chatScale) or 1))
	return math.max(0.5, math.min(2.5, base * own))
end
function applyLook(f)
	if not f then return end
	f:SetScale(chatScale())
	if f.text and f.text.SetFontObject then f.text:SetFontObject(FONTS[ns.db.ui.chatFont] or FONTS.medium) end
end
local function talkOf(key)
	for i, t in ipairs(talks) do
		if t.key == key then return t, i end
	end
	for i, t in ipairs(talks) do
		if Ch.Key(t.key) == key or first(t.key) == first(key) then
			if frame and frame.key == t.key then frame.key = key end
			if t.win and t.win.key == t.key then t.win.key = key end
			if t.card and t.card.key == t.key then t.card.key = key end
			t.key = key
			return t, i
		end
	end
	return nil
end
local opened = 0
local function newTalk(key, name)
	opened = opened + 1
	local t = { key = key, name = Ch.names[key] or name, short = ns.FirstName(name), seq = opened }
	t.wasIn = ns.Group.UnitFor(key) ~= nil or nil -- opened when they were in the group already: closes when they leave
	talks[#talks + 1] = t
	return t
end

-- ---- The order of the conversations
-- People in your group come first, the others after them. Within each, the same service stands together (always in the
-- same order of services), and within a service whoever came first. It changes only when somebody joins, leaves or is
-- new, so nothing jumps while you work; who is served next shows by "is next", not by moving about.
-- db.ui.chatOrder = "turn": by the turn they are served in, instead of by service.
local function serviceOf(order)
	local line = order and order.lines[1]
	if not line then return nil, 1000 end
	local n, rank, names, seen = 0, 999, {}, {}
	for _, m in ipairs(ns.ActiveModules()) do
		for _, s in ipairs(m.services or {}) do
			n = n + 1
			if s.id == line.service then rank = n end
			for _, l in ipairs(order.lines) do
				if l.service == s.id and not seen[s.id] then
					seen[s.id] = true
					table.insert(names, s.id == line.service and 1 or #names + 1, ns.Tr(tostring(s.title or s.id)))
				end
			end
		end
	end
	return names[1] and table.concat(names, " + ") or nil, rank
end
function views()
	local out = {}
	for _, t in ipairs(talks) do
		local o = ns.Desk.FindByUnitName(t.key)
		if o and o.stage == "done" then o = nil end
		local label, rank = serviceOf(o)
		out[#out + 1] = { talk = t, order = o, inGroup = ns.Group.UnitFor(t.key) ~= nil, pos = placeOf(o), service = label, rank = rank }
	end
	local turn = byTurn()
	table.sort(out, function(a, b)
		if a.inGroup ~= b.inGroup then return a.inGroup end
		local x, y = turn and (a.pos or 999) or a.rank, turn and (b.pos or 999) or b.rank
		if x ~= y then return x < y end
		return a.talk.seq < b.talk.seq
	end)
	return out
end

-- ---- Where the separate windows stand
-- One block, from the place on the screen you dragged it to (db.ui.chatAt: the nearer side of the screen, how far from
-- it, and the top): the windows on top, the conversations there is no room for as one-line cards beneath them, always
-- in the order above. When the block reaches the bottom of the screen it moves up as far as it must; what is taller
-- than the screen goes into the next column, always towards the middle.
--   db.ui.chatOpen = "one"   one customer at a time: who is next has the window, everyone else a card
--                    "fit"   (default) as many windows as fit under each other, the rest are cards
--                    "all"   every conversation a window, as long as the screen has room for it
-- A click on a card opens it. The windows hold the game's protected buttons, so they cannot be opened, sized or moved
-- during a fight; and nothing moves by itself while the mouse is on them or you are typing.
local CARD_H, GAP = 42, 6
local TOP, INSET = -20, 230 -- beside the minimap and the quest list, which the game keeps at the right edge
local cards = {}
local layout
local function openMode()
	local m = ns.db.ui.chatOpen
	return (m == "one" or m == "all") and m or "fit"
end
local function positive(v, other) return type(v) == "number" and v > 0 and v or other end
local function screen()
	local any = wins[1] or cards[1]
	local ps = positive(UIParent:GetEffectiveScale(), 1)
	local k = ps / (any and positive(any:GetEffectiveScale(), 1) or ps * chatScale())
	return positive(UIParent:GetWidth(), 1024) * k, positive(UIParent:GetHeight(), 768) * k, k
end
-- The block: which side, its distance from it, the top you gave it, and the screen. In the windows' own scale.
local function block()
	local CW = sizeOf(true)
	local sw, sh, k = screen()
	local at = type(ns.db.ui.chatAt) == "table" and ns.db.ui.chatAt or {}
	local inset = math.max(0, math.min(tonumber(at.inset) or INSET * k, sw - CW))
	local top = math.min(0, math.max(tonumber(at.top) or TOP * k, -(sh - CARD_H)))
	return at.side == "LEFT" and "LEFT" or "RIGHT", inset, top, sw, sh
end
-- Hands out places one under the other, column after column, for things of these heights.
local function flow(heights)
	local CW = sizeOf(true)
	local side, inset, top, sw, sh = block()
	local need, tallest = -GAP, 0
	for _, h in ipairs(heights) do need, tallest = need + h + GAP, math.max(tallest, h) end
	-- up as far as it must: to keep it all in one column, or (side by side) to keep the tallest on the screen
	top = math.min(0, math.max(top, -(sh - math.min(sh, openMode() == "all" and tallest or need))))
	local col, y = 0, 0
	return function(h)
		if y > 0 and y + h > sh + top then col, y = col + 1, 0 end
		local off = inset + col * (CW + GAP)
		local x = math.max(0, math.min(side == "LEFT" and off or sw - CW - off, sw - CW))
		local at = { x = x, y = top - y, top = top }
		y = y + h + GAP
		return at
	end
end
local function put(f, at)
	if f.at and f.at.x == at.x and f.at.y == at.y then return end
	f.at = at
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", at.x, at.y)
end
-- Dropped somewhere else: the whole block goes along, by as much as this window was moved.
function Chat.Moved(f)
	local x, y = f:GetLeft(), f:GetTop()
	if not (type(x) == "number" and type(y) == "number" and f.at) then return end
	local CW = sizeOf(true)
	local side, inset, _, sw, sh = block()
	local x0 = (side == "LEFT" and inset or sw - CW - inset) + (x - f.at.x)
	x0 = math.max(0, math.min(x0, sw - CW))
	local left = x0 + CW / 2 < sw / 2
	ns.db.ui.chatAt = { side = left and "LEFT" or "RIGHT", inset = left and x0 or sw - CW - x0, top = math.min(0, f.at.top + (y - sh - f.at.y)) }
	f.at = nil
	layout(true)
end
function Chat.Arrange()
	for _, w in pairs(wins) do w.at = nil end
	for _, c in pairs(cards) do c.at = nil end
	layout(true)
end

-- ---- A folded conversation: their name and service, and the last thing they said or where the order stands
-- The one you clicked open last keeps its window, whoever is next; the one before it goes back to its turn.
local function setWanted(t)
	for _, x in ipairs(talks) do x.wanted = nil end
	t.wanted, t.hadOrder = true, ns.Desk.FindByUnitName(t.key) ~= nil
end
local function closeTalk(key)
	local t, i = talkOf(key)
	if not t then return end
	if t.win and t.win:IsShown() and fighting() then t.closing = true return end -- automatic close, without a click
	table.remove(talks, i)
	if t.win then
		t.win.key = nil
		if t.win:IsShown() then t.win:Hide() end
	end
	if t.card then t.card.key = nil t.card:Hide() end
	if ns.Auction and ns.Auction.Drop then ns.Auction.Drop(key) end -- their shopping list goes with the window
	layout(true)
end
Chat.Close = closeTalk
local function buildCard()
	local c = CreateFrame("Button", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	c:SetSize((sizeOf(true)), CARD_H)
	if c.SetBackdrop then
		c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	end
	c:SetFrameStrata("HIGH")
	c:SetClampedToScreen(true)
	c:SetMovable(true)
	c:RegisterForDrag("LeftButton")
	c:SetScript("OnDragStart", function(self)
		if ns.Look and ns.Look.Locked() then return end
		self.moving = true
		self:StartMoving()
	end)
	c:SetScript("OnDragStop", function(self)
		if not self.moving then return end
		self:StopMovingOrSizing()
		self.moving = nil
		Chat.Moved(self)
	end)
	c:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
	c.bar = c:CreateTexture(nil, "ARTWORK")
	c.bar:SetPoint("TOPLEFT", 4, -4)
	c.bar:SetPoint("BOTTOMLEFT", 4, 4)
	c.bar:SetWidth(4)
	c.x = CreateFrame("Button", nil, c, "UIPanelCloseButton")
	c.x:SetPoint("RIGHT", 2, 0)
	c.x:SetScript("OnClick", function() if c.key then closeTalk(c.key) end end)
	c.service = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	c.service:SetPoint("TOPRIGHT", -30, -8)
	c.service:SetTextColor(0.75, 0.75, 0.75)
	c.name = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	c.name:SetPoint("TOPLEFT", 14, -7)
	c.name:SetPoint("RIGHT", c.service, "LEFT", -6, 0)
	c.name:SetJustifyH("LEFT")
	c.name:SetWordWrap(false)
	c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	c.text:SetPoint("BOTTOMLEFT", 14, 7)
	c.text:SetPoint("RIGHT", -30, 0)
	c.text:SetJustifyH("LEFT")
	c.text:SetWordWrap(false)
	c:SetScript("OnClick", function(self)
		local t = self.key and talkOf(self.key)
		if not t then return end
		setWanted(t)
		if fighting() then ns.Print(L["%s's window opens when the fight is over."]:format(t.short or "?")) return end
		layout(true)
	end)
	tooltip(c, function(self)
		GameTooltip:SetText(L["Click to open this conversation"])
		GameTooltip:AddLine(self.inGroup and L["In your group"] or L["Not in your group"], 1, 1, 1, true)
	end)
	applyLook(c)
	c:Hide()
	return c
end
local function paintCard(c, v)
	local t, o = v.talk, v.order
	local look = v.inGroup and IN or OUT
	c.key, c.inGroup = t.key, v.inGroup
	if c.SetBackdropColor then
		c:SetBackdropColor(look.bg[1], look.bg[2], look.bg[3], 1)
		c:SetBackdropBorderColor(look.edge[1], look.edge[2], look.edge[3], 0.9)
	end
	c.bar:SetColorTexture(look.edge[1], look.edge[2], look.edge[3], 1)
	local unread = Ch.Unread(t.key)
	c.name:SetText((byTurn() and v.pos and (v.pos .. ". ") or "") .. (t.short or "?") .. (v.pos == 1 and (" |cff40e659" .. L["is next"] .. "|r") or "")
		.. (unread > 0 and (" |cff40e659(" .. L["%d new"]:format(unread) .. ")|r") or ""))
	c.service:SetText(v.service or "")
	local said
	if unread > 0 then
		local lines = Ch.Lines(t.key)
		for i = #lines, 1, -1 do
			if not lines[i].mine then said = lines[i].text break end
		end
	end
	if said then
		c.text:SetText(said)
		c.text:SetTextColor(1, 0.82, 0)
	else
		local text, r, g, b = stageOf(o)
		c.text:SetText(text)
		c.text:SetTextColor(r, g, b)
	end
end

-- ---- Open or folded, and where
local function inUse()
	for _, list in ipairs({ wins, cards }) do
		for _, f in pairs(list) do
			if f:IsShown() then
				if f.sizing or f.moving then return true end
				if f.IsMouseOver and f:IsMouseOver() == true then return true end
				if f.box and f.box:HasFocus() then return true end
			end
		end
	end
	return false
end
local function fold(t)
	local w = t.win
	if not w then return end
	t.draft = w.box:GetText()
	t.view = w.view
	w.key, t.win = nil, nil
	w:Hide()
end
local function unfold(t)
	if t.card then t.card.key = nil t.card:Hide() t.card = nil end
	local f = t.win
	if not f then
		for slot = 1, MAX_WINS do
			local w, used = wins[slot], false
			if not w then
				w = build("BFFChatWin" .. slot, true)
				wins[slot] = w
			end
			for _, x in ipairs(talks) do used = used or x.win == w end
			if not used then f = w break end
		end
		if not f then return false end
		t.win, f.back, f.rowOff, f.view = f, 0, 0, t.view or "chat"
		f.box:SetText(t.draft or "")
		t.draft = nil
	end
	f.key, f.name, f.short = t.key, t.name, t.short
	return true
end
local function cardFor(t)
	if t.card then return t.card end
	for i = 1, #cards + 1 do
		local c = cards[i]
		if not c then
			c = buildCard()
			cards[i] = c
		end
		local used = false
		for _, x in ipairs(talks) do used = used or x.card == c end
		if not used then
			t.card, c.at = c, nil
			return c
		end
	end
end
local function isLarge(t)
	if t.large ~= nil then return t.large end
	return ns.db.ui.chatLarge == true
end
-- Which conversations get a window: the one you clicked open, then who is served next, then the order.
local function chooseOpen(list)
	local CW, CH = sizeOf(true)
	local side, inset, top, sw, sh = block()
	local can, rest = {}, 0
	for i, v in ipairs(list) do
		v.i = i
		v.large = isLarge(v.talk)
		v.h = v.large and CH or smallHeight(v.order)
		local t = v.talk
		if t.wanted and t.hadOrder and not v.order then t.wanted, t.hadOrder = nil, nil end -- served: no longer held open
		can[i] = v
		rest = rest + CARD_H + GAP
	end
	table.sort(can, function(a, b)
		local x, y = a.talk.wanted or false, b.talk.wanted or false
		if x ~= y then return x end
		if (a.pos == 1) ~= (b.pos == 1) then return a.pos == 1 end
		return a.i < b.i
	end)
	local mode, open = openMode(), {}
	local cols = mode == "all" and math.max(1, math.floor((sw - inset + GAP) / (CW + GAP))) or 1
	local room = (mode == "all" and sh + top or sh) + GAP
	local col, used = 1, 0
	for n, v in ipairs(can) do
		if n > MAX_WINS or (mode == "one" and n > 1) then break end
		rest = rest - CARD_H - GAP
		-- no room for it large: small, before it becomes a card
		if v.large and n > 1 and mode ~= "all" and used + v.h + GAP + rest > room then v.large, v.h = false, smallHeight(v.order) end
		if mode == "all" then
			if used > 0 and used + v.h + GAP > room then col, used = col + 1, 0 end
			if col > cols or (col == cols and cols > 1 and used + v.h + GAP + rest > room and rest > 0) then break end
		elseif n > 1 and used + v.h + GAP + rest > room then break end
		used = used + v.h + GAP
		open[v.talk] = true
	end
	return open
end
local laying, again, later, waiting, place = false, false, false, false, nil
local function heightsOf(list, open)
	local out = {}
	for _, v in ipairs(list) do if open[v.talk] then out[#out + 1] = v.h end end
	for _, v in ipairs(list) do if not open[v.talk] then out[#out + 1] = CARD_H end end
	return out
end
local function arrange(now)
	for i = #talks, 1, -1 do -- hidden by something else than us: that conversation is closed
		local t = talks[i]
		if not fighting() and (t.closing or (t.win and not t.win:IsShown())) then
			if t.win then t.win.key = nil t.win:Hide() end
			if t.card then t.card.key = nil t.card:Hide() end
			if ns.Auction and ns.Auction.Drop then ns.Auction.Drop(t.key) end
			table.remove(talks, i)
		end
	end
	local list = views()
	local free = not fighting() and (now or not inUse())
	if free then
		later = false
		local open = chooseOpen(list)
		for _, v in ipairs(list) do if not open[v.talk] then fold(v.talk) end end
		place = flow(heightsOf(list, open))
		for _, v in ipairs(list) do
			if open[v.talk] and unfold(v.talk) then
				local w = v.talk.win
				shape(w, not v.large)
				w.w, w.h = (sizeOf(true)), v.h
				w:SetSize(w.w, w.h)
				put(w, place(v.h))
				w:Show()
			end
		end
		for _, v in ipairs(list) do
			if not v.talk.win then
				local c = cardFor(v.talk)
				put(c, place(CARD_H))
				c:Show()
			end
		end
	else
		later = true -- the mouse is on them, you are typing, or a fight is on: somebody new goes to the end for now
		place = place or flow(heightsOf(list, {}))
		for _, v in ipairs(list) do
			if not v.talk.win and not v.talk.card then
				local c = cardFor(v.talk)
				put(c, place(CARD_H))
				c:Show()
			end
		end
	end
	for _, v in ipairs(list) do
		if v.talk.win then paint(v.talk.win) elseif v.talk.card then paintCard(v.talk.card, v) end
	end
	return free
end
function layout(now)
	if not separate() then return end
	if laying then again = true return end -- (drawing a window marks it read, which asks for a redraw)
	laying, again = true, false
	local ok, free = pcall(arrange, now)
	laying = false
	if not ok then geterrorhandler()(free) return end
	if later and not waiting and not fighting() and C_Timer and C_Timer.After then
		waiting = true
		C_Timer.After(0.7, function() waiting = false if later then layout() end end)
	end
	if again and free then
		again = false
		layout(now)
	end
end
-- The button in the corner: large or small, for this one.
function Chat.Size(f)
	local t = f.key and talkOf(f.key)
	if not t then return end
	t.large = f.small == true
	if t.large then setWanted(t) else t.wanted = nil end
	if fighting() then ns.Print(L["The window changes when the fight is over."]) return end
	layout(true)
end

-- Every conversation on screen, redrawn (the order moved on, a line arrived).
local function paintAll()
	if separate() then return layout() end
	if #talks == 0 then return hideTabs() end
	if frame and frame:IsShown() and frame.key then
		for i, t in ipairs(talks) do
			if t.key == frame.key then showTalk(i) break end
		end
	end
end
-- Switching between one window and separate windows starts clean.
function Chat.Reset()
	if frame then frame:Hide() end
	for _, w in pairs(wins) do w.key = nil w:Hide() end
	for _, c in pairs(cards) do c.key = nil c:Hide() end
	talks, place, later = {}, nil, false
end
function Chat.Windows() -- the open ones, as they stand
	local out = {}
	for _, v in ipairs(views()) do
		if v.talk.win and v.talk.win:IsShown() then out[#out + 1] = v.talk.win end
	end
	return out
end
function Chat.Cards() -- the folded ones
	local out = {}
	for _, v in ipairs(views()) do
		if v.talk.card and v.talk.card:IsShown() then out[#out + 1] = v.talk.card end
	end
	return out
end
function Chat.ApplyLook()
	applyLook(frame)
	for _, w in pairs(wins) do applyLook(w) end
	for _, c in pairs(cards) do
		applyLook(c)
		c:SetSize((sizeOf(true)), CARD_H)
	end
	if separate() then Chat.Arrange() end
	if frame and frame:IsShown() and frame.key then paint(frame) end
end

-- Opens the conversation with a player, beside the main window unless you moved it.
-- Working from chats: a customer's conversation is added on its own (when they are invited, when they whisper). It
-- never takes you away from the conversation you are reading.
local held = {} -- conversations that wanted to open during a fight
function Chat.Add(name)
	local key = Ch.Key(name)
	if not key then return end
	-- nothing pops up in the middle of a fight unless you asked for it (Settings > Look); it opens when the fight ends
	if fighting() and not ns.db.ui.chatCombat then
		-- An update to an already open chat must not reopen it after the player clicks X.
		if not (talkOf(key) and (separate() or (frame and frame:IsShown()))) then held[key] = name end
		return
	end
	if separate() then
		if not talkOf(key) then newTalk(key, name) end
		return layout()
	end
	if not (frame and frame:IsShown() and #talks > 0) then return Chat.Open(name) end
	if talkOf(key) then return end
	if #talks >= MAX_TABS then return end -- full: their unread count shows on the Desk instead
	newTalk(key, name)
	for i, t in ipairs(talks) do
		if t.key == frame.key then showTalk(i) return end
	end
	showTalk(1)
end
function Chat.Style() return ns.db.ui.style == "chat" end
-- A customer who was in the group and has left is done with: their tab closes (the conversation itself is kept
-- for the session and opens again from their card). So is one who never came and whose request is gone: dismissed, or
-- it ran out. Not while you are typing to them, nor right after they wrote. Off in Settings if unwanted.
local FRESH, checkAgain = 15, false
local function requestGone(t)
	if ns.Desk.FindAny(t.key) then t.order, t.dropped = true, nil return false end
	if t.dropped then return true end
	if not t.order then return false end -- a conversation you opened yourself, with no request in it
	local list = Ch.log[t.key]
	local last = list and list[#list]
	if last and not last.mine and last.stamp and time and time() - last.stamp < FRESH then return false, true end
	return true
end
local function closeGone()
	if ns.db.ui.chatKeep then return paintAll() end
	local current, removed = frame and frame.key, false
	for i = #talks, 1, -1 do
		local t = talks[i]
		local here = ns.Group.UnitFor(t.key) ~= nil
		local gone, soon = false, false
		if not here and not t.wasIn then gone, soon = requestGone(t) end
		if here then
			t.wasIn = true
		elseif soon then
			if not checkAgain and C_Timer and C_Timer.After then
				checkAgain = true
				C_Timer.After(FRESH, function() checkAgain = false Chat.CloseGone() end)
			end
		elseif t.wasIn or gone then
			local f = t.win or (t.key == current and frame) or nil
			local typing = f and f.box and f.box.HasFocus and f.box:HasFocus() and (f.box:GetText() or "") ~= ""
			if not typing then
				if t.win and fighting() then
					t.closing = true -- the game does not let it go during a fight: right after
				else
					table.remove(talks, i)
					if t.win then t.win.key = nil t.win:Hide() end
					if t.card then t.card.key = nil t.card:Hide() end
					if ns.Auction and ns.Auction.Drop then ns.Auction.Drop(t.key) end
					removed = true
				end
			end
		end
	end
	if separate() then return layout() end
	if not removed or not frame then return end
	if #talks == 0 then return hideTabs() end
	for i, t in ipairs(talks) do
		if t.key == current then showTalk(i) return end
	end
	showTalk(1)
end
Chat.CloseGone = closeGone
ns.Listen("READY", function()
	ns.db.ui.chatCol = nil -- the place of the older rows of windows
	ns.On("PLAYER_REGEN_ENABLED", function()
		local list = held
		held = {}
		for _, name in pairs(list) do Chat.Add(name) end
		paintAll()
	end)
	ns.On("GROUP_ROSTER_UPDATE", function()
		if C_Timer and C_Timer.After then C_Timer.After(0.5, closeGone) else closeGone() end
	end)
	ns.Listen("CUSTOMER_ACCEPTED", function(t)
		if Chat.Style() and t and t.name then Chat.Add(t.name) end
	end)
	ns.Listen("CHAT_LINE", function(key)
		if not (Chat.Style() and key and key ~= "") then return end
		local t = ns.queue and ns.queue:find(key)
		-- t.quiet: we only said "can't do"; the window waits for their answer (CUSTOMER_REPLIED)
		if t and t.stage ~= "done" and (t.stage ~= "lead" or t.direct) and not t.quiet then Chat.Add(t.name) end
	end)
	ns.Listen("CUSTOMER_DISMISSED", function(t) -- by your own click: nothing left to read
		local talk = t and talkOf(t.key)
		if talk then talk.dropped = true end
	end)
	ns.Listen("CUSTOMER_REPLIED", function(t)
		if Chat.Style() and t and t.name and t.stage ~= "done" then Chat.Add(t.name) end
	end)
end)

-- Asked for by hand (a Chat button): it is opened, whatever else is on screen.
function Chat.Open(name)
	local key = Ch.Key(name)
	if not key then return end
	if separate() then
		local t = talkOf(key) or newTalk(key, name)
		t.large = true -- to write to them
		setWanted(t)
		layout(true)
		if t.win and t.win.Raise then t.win:Raise() end
		return
	end
	-- The tabbed window also contains spell buttons. After X, wait to show or reposition it.
	if fighting() then held[key] = name return end
	if not frame then frame = build("BFFChat", false) end
	local t, had = talkOf(key)
	if had then table.remove(talks, had) end
	while #talks >= MAX_TABS do table.remove(talks) end
	if t then talks[#talks + 1] = t else newTalk(key, name) end
	frame:ClearAllPoints()
	local s = ns.db.ui.chat
	if s and s.point then frame:SetPoint(s.point, UIParent, s.relPoint or s.point, s.x or 0, s.y or 0)
	elseif BFFMainFrame and BFFMainFrame:IsShown() then frame:SetPoint("TOPLEFT", BFFMainFrame, "TOPRIGHT", 4, 0)
	else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
	frame:Show()
	if frame.Raise then frame:Raise() end
	showTalk(#talks)
end

ns.Listen("READY", function()
	-- materials put in the trade window count at once
	pcall(ns.On, "TRADE_TARGET_ITEM_CHANGED", function() C_Timer.After(0.1, paintAll) end)
	ns.Listen("MARKS_CHANGED", function() paintAll() end)
	ns.Listen("DESK_CHANGED", function() -- the order moved on: keep the ribbons and the places in the queue current
		for _, t in ipairs(talks) do
			if not t.wasIn then
				local gone, soon = requestGone(t)
				if gone or soon then return Chat.CloseGone() end
			end
		end
		paintAll()
	end)
	ns.Listen("CHAT_LINE", function(key)
		-- a first line can rename a conversation ("anna" becomes "anna stone"): follow it
		local shown = false
		for _, t in ipairs(talks) do
			local k = Ch.Key(t.key)
			if k ~= t.key then
				if frame and frame.key == t.key then frame.key = k end
				if t.win and t.win.key == t.key then t.win.key = k end
				t.key = k
			end
			t.name = Ch.names[t.key] or t.name
			if t.key == key and ((t.win and t.win:IsShown()) or (frame and frame:IsShown() and frame.key == key)) then shown = true end
		end
		paintAll()
		if not shown then ns.Signal("DESK_CHANGED") end
	end)
end)
