-- The Community tab. Sellers who use the addon and typed the same community name are one community: customers one of
-- them cannot serve go to the others first. A seller can be in up to three; the first gets their customers first.
-- The tab shows a row with our communities (each emblem is made from the name's fingerprint, so every member sees
-- the same one), the one chosen (its banner), the members with what they sell and who is on,
-- what the community covers and what nobody sells yet, who helped most this week, what happened lately (customers
-- passed each way, thanks, members joining), whispers we could not serve with a button to pass each on, the list of
-- communities to join (every one a member lists), and every other seller met, with favourites and blocks. The
-- talking is Core/Net.lua.
local ADDON, ns = ...
local L = ns.L
local UI = ns.UI

ns.AddStrings("frFR", {
	["Community"] = "Entraide", -- the tab: "Communauté" does not fit on one row with the others
	-- the banner
	["Invite"] = "Inviter", ["Options"] = "Options", ["Cancel"] = "Annuler",
	["%d members"] = "%d membres", ["1 member"] = "1 membre", ["%d online"] = "%d en ligne", ["%d with the shop open"] = "%d boutique ouverte",
	["Customers you cannot serve go to members first, and theirs come to you."] = "Les clients que vous ne pouvez pas servir vont d'abord aux membres, et les leurs viennent à vous.",
	["In the list of communities: any seller with the addon can join."] = "Dans la liste des communautés : tout vendeur avec l'addon peut entrer.",
	["Kept off the list: only who knows the name can join."] = "Hors de la liste : seuls ceux qui connaissent le nom peuvent entrer.",
	["Start a community of sellers"] = "Fondez une communauté de vendeurs",
	["or join one: pick it under Communities below, or type its name."] = "ou rejoignez-en une : choisissez-la sous Communautés plus bas, ou tapez son nom.",
	["Members send each other the customers they cannot serve, see who is online and what each sells, and thank each other. A new community is in the list of communities unless you keep it off (Options)."] = "Les membres s'envoient les clients qu'ils ne peuvent pas servir, voient qui est en ligne et ce que chacun vend, et se remercient. Une nouvelle communauté est dans la liste des communautés, sauf si vous l'en retirez (Options).",
	["Create or join"] = "Fonder ou rejoindre",
	["Name:"] = "Nom :", ["Seller's name:"] = "Nom du vendeur :",
	["Send invitation"] = "Envoyer l'invitation",
	["%s invites you to %s"] = "%s vous invite dans %s", ["Join"] = "Rejoindre", ["No thanks"] = "Non merci",
	["Someone else, by name..."] = "Quelqu'un d'autre, par son nom...",
	["Invite a seller"] = "Inviter un vendeur",
	["Their addon asks them whether to join; the community's name goes to them alone. A seller without the addon gets nothing."] = "Son addon lui demande s'il veut entrer ; le nom de la communauté n'est envoyé qu'à lui. Un vendeur sans l'addon ne reçoit rien.",
	["Leave %s"] = "Quitter %s", ["Leave %s and join"] = "Quitter %s et rejoindre",
	["+ Join another"] = "+ En rejoindre une autre", ["Join another community"] = "Rejoindre une autre communauté",
	["You can be in up to %d communities. Customers you cannot serve go to the first one's members first, then to the next one's."] = "Vous pouvez être dans %d communautés au plus. Les clients que vous ne pouvez pas servir vont d'abord aux membres de la première, puis à ceux de la suivante.",
	["First choice for my customers"] = "Premier choix pour mes clients",
	["First choice for your customers."] = "Premier choix pour vos clients.", ["Choice %d for your customers."] = "Choix n°%d pour vos clients.",
	["Customers you cannot serve go to members of %s first, then to members here. Members here send you theirs."] = "Les clients que vous ne pouvez pas servir vont d'abord aux membres de %s, puis aux membres d'ici. Les membres d'ici vous envoient les leurs.",
	["You are in %d communities already: choose one to leave."] = "Vous êtes déjà dans %d communautés : choisissez celle à quitter.",
	["You are in %d communities already: choose one to leave on the Community tab."] = "Vous êtes déjà dans %d communautés : choisissez celle à quitter dans l'onglet Entraide.",
	["Choose"] = "Choisir",
	["Only members and favourites get my customers"] = "Seuls les membres et les favoris reçoivent mes clients",
	["Only favourites get my customers"] = "Seuls les favoris reçoivent mes clients",
	["Thank by itself when a sent customer pays"] = "Remercier tout seul quand un client envoyé paie",
	["Show %s in the list of communities"] = "Montrer %s dans la liste des communautés",
	["I teleport to customers in other cities"] = "Je me téléporte vers les clients des autres villes",
	["teleports"] = "se téléporte", ["%d teleport"] = "%d se téléportent", ["1 teleports"] = "1 se téléporte",
	["Teleports to customers in other cities."] = "Se téléporte vers les clients des autres villes.",
	-- the figures
	["Online now"] = "En ligne", ["%d of %d"] = "%d sur %d",
	["Customers passed on"] = "Clients passés", ["by members, last 7 days"] = "par les membres, 7 derniers jours",
	["Thanks received"] = "Remerciements reçus", ["by members, all told"] = "par les membres, en tout",
	["Services covered"] = "Services couverts", ["everything is sold"] = "tout est vendu", ["%d nobody sells yet"] = "%d que personne ne vend",
	-- the views
	["Members"] = "Membres", ["Activity"] = "Activité", ["Other sellers"] = "Autres vendeurs", ["Sellers"] = "Vendeurs",
	["Communities"] = "Communautés",
	["you"] = "vous", ["favourite"] = "favori", ["blocked"] = "bloqué",
	["shop open"] = "boutique ouverte", ["shop closed"] = "boutique fermée", ["seen %s ago"] = "vu il y a %s",
	["%d min"] = "%d min", ["%d h"] = "%d h", ["%d d"] = "%d j", ["now"] = "à l'instant",
	["helped %d this week"] = "%d aidés cette semaine", ["%d thanks"] = "%d mercis",
	["you sent %d · they sent %d"] = "envoyés %d · reçus %d",
	["Sells: %s"] = "Vend : %s", ["Sells nothing the addon knows yet."] = "Ne vend rien que l'addon connaisse encore.",
	["Click: whisper, pass a customer on, favourite, block."] = "Clic : chuchoter, passer un client, favori, bloquer.",
	["and %d more"] = "et %d de plus",
	["What we cover"] = "Ce que nous couvrons",
	["Nobody sells yet: %s. A seller who does would be worth inviting."] = "Personne ne vend encore : %s. Un vendeur qui le fait vaudrait une invitation.",
	["Online now: %s"] = "En ligne : %s", ["Offline: %s"] = "Hors ligne : %s",
	["Most helpful this week"] = "Les plus serviables cette semaine",
	["%d customers"] = "%d clients", ["1 customer"] = "1 client",
	["No customer passed on in the community this week yet. Each one shows here."] = "Aucun client passé dans la communauté cette semaine. Chacun s'affiche ici.",
	-- activity
	["Whispers you could not serve"] = "Chuchotements que vous n'avez pas pu servir",
	["last hour"] = "dernière heure",
	["Pass on"] = "Passer", ["passed on to %s"] = "passé à %s",
	["Choose a seller: their addon gets the customer on its Desk and invites or whispers them by its own settings. It takes it only if you are in their community or favourites."] = "Choisissez un vendeur : son addon reçoit le client sur son Comptoir et l'invite ou lui chuchote selon ses propres réglages. Il ne le prend que si vous êtes dans sa communauté ou ses favoris.",
	["No seller with BFF who sells this is online. Sellers show up here when their addon says hello, every five minutes."] = "Aucun vendeur avec BFF qui vend ceci n'est en ligne. Les vendeurs apparaissent ici quand leur addon dit bonjour, toutes les cinq minutes.",
	["here"] = "ici", ["closed"] = "fermée",
	["Recent activity"] = "Activité récente",
	["Nothing yet. Customers passed on, thanks and members joining show here."] = "Rien pour l'instant. Les clients passés, les remerciements et les nouveaux membres s'affichent ici.",
	["You passed %s to %s"] = "Vous avez passé %s à %s", ["%s passed you %s"] = "%s vous a passé %s",
	["%s served %s and thanked you"] = "%s a servi %s et vous remercie", ["%s thanked you for %s"] = "%s vous remercie pour %s",
	["You joined %s"] = "Vous avez rejoint %s", ["%s joined %s"] = "%s a rejoint %s",
	["You left %s"] = "Vous avez quitté %s", ["%s left %s"] = "%s a quitté %s",
	["%s invited you to %s"] = "%s vous a invité dans %s", ["You invited %s to %s"] = "Vous avez invité %s dans %s",
	["Thank"] = "Merci", ["thanked"] = "remercié", ["served"] = "servi", ["taken"] = "pris", ["not taken"] = "pas pris", ["thanked you"] = "vous remercie",
	["Sends a thank-you to %s's addon: one line in their chat, nothing in public."] = "Envoie un merci à l'addon de %s : une ligne dans son chat, rien en public.",
	-- the list of communities
	["Communities to join"] = "Communautés à rejoindre", ["Yours"] = "Les vôtres",
	["you are in it"] = "vous en êtes", ["kept off the list"] = "hors de la liste", ["Open"] = "Ouvrir",
	["Members: %s"] = "Membres : %s",
	["Join: customers members cannot serve can come to you, and yours go to them. You can leave at any time (Options)."] = "Rejoindre : les clients que les membres ne peuvent pas servir peuvent venir à vous, et les vôtres vont à eux. Vous pouvez partir à tout moment (Options).",
	["No community listed yet. A community shows here when one of its members' addon says hello on the hidden channel, every five minutes. Or start one above."] = "Aucune communauté dans la liste pour l'instant. Une communauté apparaît ici quand l'addon d'un de ses membres dit bonjour sur le canal caché, toutes les cinq minutes. Ou fondez-en une plus haut.",
	["No other community listed yet. One shows here when a member's addon says hello on the hidden channel, every five minutes."] = "Aucune autre communauté dans la liste pour l'instant. Une communauté apparaît ici quand l'addon d'un membre dit bonjour sur le canal caché, toutes les cinq minutes.",
	-- other sellers
	["Favourite"] = "Favori",
	["A favourite gets your customers before anyone but your community."] = "Un favori reçoit vos clients avant tout le monde sauf votre communauté.",
	["Whisper"] = "Chuchoter", ["Pass %s on to them"] = "Lui passer %s", ["Invite to %s"] = "Inviter dans %s",
	["Make favourite"] = "Mettre en favori", ["Remove from favourites"] = "Retirer des favoris",
	["Block"] = "Bloquer", ["Unblock"] = "Débloquer", ["Forget"] = "Oublier",
	["No other seller with BFF met yet. Sellers appear here when their addon says hello on the hidden channel, every five minutes."] = "Aucun autre vendeur avec BFF rencontré pour l'instant. Les vendeurs apparaissent ici quand leur addon dit bonjour sur le canal caché, toutes les cinq minutes.",
	["Add a favourite:"] = "Ajouter un favori :", ["Add"] = "Ajouter",
	["A seller's name, for one you know but have not met here yet. Favourites get your customers before anyone but your community."] = "Le nom d'un vendeur, pour quelqu'un que vous connaissez mais pas encore rencontré ici. Les favoris reçoivent vos clients avant tout le monde sauf votre communauté.",
	-- the invitation
	["%s invites you to the sellers' community \"%s\"."] = "%s vous invite dans la communauté de vendeurs « %s ».",
	["Members send each other the customers they cannot serve."] = "Les membres s'envoient les clients qu'ils ne peuvent pas servir.",
	-- off
	["Working with other sellers is off."] = "Le travail avec les autres vendeurs est désactivé.",
	["Turn it on"] = "L'activer",
	["Your addon and theirs talk on a hidden channel: what you sell, where you are, whether your shop is open, and the customers you pass to each other. Never prices, earnings or conversations."] = "Votre addon et le leur se parlent sur un canal caché : ce que vous vendez, où vous êtes, si votre boutique est ouverte, et les clients que vous vous passez. Jamais les prix, les gains ou les conversations.",
	["%d sellers with BFF heard from in the last 15 minutes. Referrals are a favour between sellers, nobody owes anything."] = "%d vendeurs avec BFF entendus ces 15 dernières minutes. Les recommandations sont un service entre vendeurs, personne ne doit rien.",
})

local N
local P = { pools = {}, used = {}, shown = {} }
ns.NetworkPage = P

local GREEN, GREY, RED, WHITE, GOLD, BLUE = "ff5fd36f", "ff9d9d9d", "ffff6b63", "ffffffff", "ffffd100", "ff69ccf0"
local STATUS = { open = "Interface\\FriendsFrame\\StatusIcon-Online", closed = "Interface\\FriendsFrame\\StatusIcon-Away",
	off = "Interface\\FriendsFrame\\StatusIcon-Offline" }
local CROP = { 0.08, 0.92, 0.08, 0.92 } -- an icon without its frame
local PEOPLE_MAX, OTHERS_MAX, EVENTS_MAX = 12, 14, 14

local function c(hex, text) return "|c" .. hex .. tostring(text) .. "|r" end
local function wall() return (time and time()) or 0 end
local function short(name) return ns.ShortName(name or "") or tostring(name or "") end
local function plural(n, one, many) return n == 1 and L[one] or L[many]:format(n) end
local function ago(sec)
	sec = math.max(0, sec or 0)
	if sec < 60 then return L["now"] end
	if sec < 3600 then return L["%d min"]:format(math.floor(sec / 60)) end
	if sec < 86400 then return L["%d h"]:format(math.floor(sec / 3600)) end
	return L["%d d"]:format(math.floor(sec / 86400))
end
local zones = {}
local function zoneName(id)
	if not id then return "?" end
	if zones[id] then return zones[id] end
	local name
	if tonumber(id) and C_Map and C_Map.GetMapInfo then
		local ok, info = pcall(C_Map.GetMapInfo, tonumber(id))
		if ok and type(info) == "table" and type(info.name) == "string" then name = info.name end
	end
	zones[id] = name or tostring(id)
	return zones[id]
end
local function classHex(class)
	local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if type(cc) ~= "table" then return WHITE end
	if type(cc.colorStr) == "string" then return cc.colorStr end
	return ("ff%02x%02x%02x"):format(math.floor((cc.r or 1) * 255), math.floor((cc.g or 1) * 255), math.floor((cc.b or 1) * 255))
end
-- A seller's name in their class colour (when their addon said it).
local function seller(name)
	local s = N.Seller(name or "")
	return c(classHex(s and s.class), short(name))
end

-- The emblem: an icon and a colour picked by the community's fingerprint, the same for every member.
local EMBLEMS = { "Spell_Arcane_PortalStormwind", "Trade_Engraving", "Trade_Alchemy", "Trade_BlackSmithing", "Trade_Tailoring",
	"Trade_Engineering", "INV_Misc_Bag_10", "INV_Misc_Book_09", "INV_Misc_Gift_01", "INV_Misc_Horn_01", "INV_Misc_Key_03",
	"INV_Misc_Rune_06", "INV_Scroll_03", "INV_Misc_Coin_02", "INV_Drink_07", "INV_Misc_Food_15" }
local HUES = { { 0.25, 0.78, 0.92 }, { 0.72, 0.45, 1 }, { 0.3, 0.85, 0.4 }, { 1, 0.55, 0.2 }, { 1, 0.35, 0.3 }, { 1, 0.82, 0 },
	{ 0.4, 0.55, 1 }, { 0.9, 0.4, 0.7 } }
function P.Emblem(tag)
	local n = tonumber(tag or "", 16) or 0
	return "Interface\\Icons\\" .. EMBLEMS[n % #EMBLEMS + 1], HUES[math.floor(n / #EMBLEMS) % #HUES + 1]
end

-- ---------------------------------------------------------------------------------------------
-- Pieces
local function text(parent, font, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	return fs
end
local function flat(parent, layer, r, g, b, a)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:SetColorTexture(r, g, b, a)
	return t
end
-- In the accent colour chosen in Settings > Look, and recoloured when it changes.
local function accent(region, alpha)
	if ns.Look then return ns.Look.Tint(region, alpha) end
	if region.SetColorTexture then region:SetColorTexture(1, 0.82, 0, alpha or 1) else region:SetTextColor(1, 0.82, 0, alpha or 1) end
	return region
end
local function tip(frame, get)
	frame:SetScript("OnEnter", function(self)
		local title, body = get(self)
		if not title then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(title)
		if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
-- A flat button: a plate, white text, lighter under the mouse; primary ones in the accent colour.
local function button(parent, label, onClick, primary)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(22)
	b.bg = flat(b, "BACKGROUND", 1, 1, 1, 0.09)
	b.bg:SetAllPoints()
	if primary then accent(b.bg, 0.32) end
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.12)
	b.label = text(b, "GameFontHighlightSmall", "CENTER")
	b.label:SetPoint("CENTER")
	b:SetScript("OnClick", onClick)
	if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end -- greyed out, it still says why
	function b.Label(self, t)
		self.label:SetText(t)
		self:SetWidth(math.max(self.minW or 0, (tonumber(self.label:GetStringWidth()) or 60) + 22))
	end
	function b.On(self, on)
		self:SetEnabled(on and true or false)
		self:SetAlpha(on and 1 or 0.45)
	end
	b:Label(label or "")
	return b
end

-- Pooled pieces, laid out again at every refresh.
local function take(kind, make)
	local pool = P.pools[kind] or {}
	P.pools[kind] = pool
	local i = (P.used[kind] or 0) + 1
	P.used[kind] = i
	local item = pool[i]
	if not item then
		item = make(i)
		pool[i] = item
	end
	item:Show()
	return item
end
local function release()
	for kind, pool in pairs(P.pools) do
		for _, item in ipairs(pool) do item:Hide() end
		P.used[kind] = 0
	end
end
local function place(item, y, W, x)
	item:ClearAllPoints()
	item:SetPoint("TOPLEFT", x or 0, y)
	item:SetWidth(W - (x or 0))
end
-- A title in the accent colour with a thin rule under it, and a grey word on the right. Returns the y below.
local function section(y, W, title, right)
	local h = take("head", function()
		local f = CreateFrame("Frame", nil, P.body)
		f:SetHeight(20)
		f.title = accent(text(f, "GameFontNormal"))
		f.title:SetPoint("TOPLEFT", 2, 0)
		f.right = text(f, "GameFontDisableSmall", "RIGHT")
		f.right:SetPoint("TOPRIGHT", -2, -2)
		f.rule = accent(f:CreateTexture(nil, "ARTWORK"), 0.35)
		f.rule:SetHeight(1)
		f.rule:SetPoint("TOPLEFT", 0, -17)
		f.rule:SetPoint("TOPRIGHT", 0, -17)
		return f
	end)
	place(h, y, W)
	h.title:SetText(title)
	h.right:SetText(right or "")
	return y - 26
end
-- A grey sentence across the page (wraps). Returns the y below.
local function line(y, W, msg)
	local f = take("line", function()
		local fr = CreateFrame("Frame", nil, P.body)
		fr.fs = fr:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		fr.fs:SetPoint("TOPLEFT", 4, 0)
		fr.fs:SetJustifyH("LEFT")
		fr.fs:SetWordWrap(true)
		return fr
	end)
	place(f, y, W)
	f:SetHeight(14)
	f.fs:SetWidth(W - 8)
	f.fs:SetText(msg)
	local h = tonumber(f.fs.GetStringHeight and f.fs:GetStringHeight()) or 12
	return y - math.max(12, h) - 8
end

-- ---------------------------------------------------------------------------------------------
-- What sellers sell
local function sold(s)
	local out = {}
	if type(s.sells) == "string" then
		for id in s.sells:gmatch("[^,]+") do
			out[#out + 1] = P.catBy[id] or { id = id, title = (id:gsub("^%l", string.upper)) }
		end
	end
	return out
end
local function soldText(s)
	local titles = {}
	for _, sv in ipairs(sold(s)) do titles[#titles + 1] = sv.title end
	return table.concat(titles, ", ")
end

-- The community shown: the one picked in the row, else the first. Also the whole list.
local function selected()
	local list = N.Circles()
	if P.sel then
		local tag = N.TagOf(P.sel)
		for _, cc in ipairs(list) do
			if cc.tag == tag then return cc, list end
		end
	end
	return list[1], list
end

-- ---------------------------------------------------------------------------------------------
-- Menus
-- Join the community of an invitation; with every place taken, a menu asks which one to leave for it.
local function accept(anchor, inv)
	local ok, why = N.AcceptInvite(inv)
	if ok then
		P.sel, P.view = inv.name, "members"
		return true
	end
	if why ~= "full" or not anchor then return false end
	local options = {}
	for _, cc in ipairs(N.Circles()) do
		options[#options + 1] = { text = L["Leave %s and join"]:format(cc.name), pick = function()
			if N.AcceptInvite(inv, cc.name) then P.sel, P.view = inv.name, "members" end
			UI.Refresh()
		end }
	end
	UI.OpenMenu(anchor, options)
	return false
end
-- Join a community from the list; with every place taken, a menu asks which one to leave for it.
local function joinListed(anchor, d)
	local ok, why = N.JoinCircle(d.name)
	if ok then
		P.sel, P.view = d.name, "members"
		UI.Refresh()
		return
	end
	if why ~= "full" then return end
	local options = {}
	for _, cc in ipairs(N.Circles()) do
		options[#options + 1] = { text = L["Leave %s and join"]:format(cc.name), pick = function()
			N.LeaveCircle(cc.name)
			if N.JoinCircle(d.name) then P.sel, P.view = d.name, "members" end
			UI.Refresh()
		end }
	end
	UI.OpenMenu(anchor, options)
end
P.JoinListed = joinListed
local function passMenu(anchor, m)
	local list = N.Candidates(m.service)
	if #list == 0 then return end
	local options = {}
	for _, cd in ipairs(list) do
		local marks = {}
		if cd.circle then marks[#marks + 1] = cd.circle end
		if cd.fav then marks[#marks + 1] = L["favourite"] end
		if cd.s and cd.s.travel then marks[#marks + 1] = L["teleports"] end
		if cd.here then marks[#marks + 1] = L["here"] end
		if cd.open == false then marks[#marks + 1] = L["closed"] end
		options[#options + 1] = { text = c(classHex(cd.s and cd.s.class), short(cd.name)) .. (#marks > 0 and ("  " .. c(GREY, table.concat(marks, ", "))) or ""),
			pick = function() N.ReferTo(cd.name, m) end }
	end
	UI.OpenMenu(anchor, options)
end
local function personMenu(anchor, e)
	local s, name = e.s, e.s.name
	local options = { { text = L["Whisper"], pick = function()
		if ChatFrame_SendTell then pcall(ChatFrame_SendTell, name)
		elseif ChatFrame_OpenChat then pcall(ChatFrame_OpenChat, "/w " .. name .. " ") end
	end } }
	if e.online and not s.block then
		for _, m in ipairs(N.Missed()) do
			if not m.to and N.SellsService(s, m.service) and #options < 4 then
				options[#options + 1] = { text = L["Pass %s on to them"]:format(short(m.customer)), pick = function() N.ReferTo(name, m) end }
			end
		end
	end
	for _, cc in ipairs(s.block and {} or N.Circles()) do
		if not N.IsMember(s, cc.name) then
			options[#options + 1] = { text = L["Invite to %s"]:format(cc.name), pick = function() N.Invite(name, cc.name) end }
		end
	end
	options[#options + 1] = { text = s.fav and L["Remove from favourites"] or L["Make favourite"], pick = function() N.SetFavourite(name, not s.fav) end }
	options[#options + 1] = { text = s.block and L["Unblock"] or L["Block"], pick = function() N.SetBlocked(name, not s.block) end }
	if not N.InCircle(s) then options[#options + 1] = { text = L["Forget"], pick = function() N.Forget(name) end } end
	UI.OpenMenu(anchor, options)
end
local function typeIn(mode)
	P.mode = mode
	UI.Refresh()
	if P.banner then P.banner.box:SetFocus() end
end
local function inviteMenu(anchor)
	local sel = selected()
	if not sel then return end
	local list = {}
	for key, s in pairs(N.Sellers()) do
		if not s.block and not N.IsMember(s, sel.name) and N.Online(s, key) and not ns.IsMe(s.name) then list[#list + 1] = s end
	end
	table.sort(list, function(a, b)
		if (a.fav and true or false) ~= (b.fav and true or false) then return a.fav == true end
		return short(a.name) < short(b.name)
	end)
	local options = {}
	for i = 1, math.min(8, #list) do
		local s = list[i]
		local what = soldText(s)
		options[#options + 1] = { text = c(classHex(s.class), short(s.name)) .. (what ~= "" and ("  " .. c(GREY, what)) or ""), pick = function() N.Invite(s.name, sel.name) end }
	end
	options[#options + 1] = { text = L["Someone else, by name..."], pick = function() typeIn("invite") end }
	UI.OpenMenu(anchor, options)
end
local function optionsMenu(anchor)
	local sel, list = selected()
	local options = {}
	if sel then
		if #list > 1 then
			options[#options + 1] = { text = L["First choice for my customers"], checked = sel.rank == 1,
				pick = function() N.FirstChoice(sel.name) UI.Refresh() end }
		end
		options[#options + 1] = { text = L["Show %s in the list of communities"]:format(sel.name), checked = sel.listed,
			pick = function() N.SetListed(sel.name, not sel.listed) UI.Refresh() end }
		options[#options + 1] = { text = L["Leave %s"]:format(sel.name), pick = function() N.LeaveCircle(sel.name) P.sel = nil UI.Refresh() end }
	end
	-- a mage can go to a customer in another city; most sellers cannot, so the others see who will
	if N.CanTravel() then
		options[#options + 1] = { text = L["I teleport to customers in other cities"], checked = N.Travels(),
			pick = function() N.SetTravels(not N.Travels()) UI.Refresh() end }
	end
	options[#options + 1] = { text = sel and L["Only members and favourites get my customers"] or L["Only favourites get my customers"],
		checked = ns.db.netMine and true or false, pick = function() ns.db.netMine = (not ns.db.netMine) or nil UI.Refresh() end }
	options[#options + 1] = { text = L["Thank by itself when a sent customer pays"], checked = ns.db.netThank ~= false,
		pick = function() if ns.db.netThank == false then ns.db.netThank = nil else ns.db.netThank = false end UI.Refresh() end }
	UI.OpenMenu(anchor, options)
end
local function submit()
	local b = P.banner
	local typed = (b.box:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if typed == "" then return end
	if P.mode == "invite" then
		local sel = selected()
		N.Invite(typed, sel and sel.name)
	else
		local ok, why = N.JoinCircle(typed)
		if ok or why == "already" then P.sel, P.view = typed, "members" end
	end
	P.mode = nil
	b.box:SetText("")
	b.box:ClearFocus()
	UI.Refresh()
end

-- ---------------------------------------------------------------------------------------------
-- Build
local VIEWS = { "members", "activity", "communities", "sellers" }
local function buildBanner(body)
	local b = CreateFrame("Frame", nil, body)
	P.banner = b
	b.bg = accent(b:CreateTexture(nil, "BACKGROUND"), 0.07)
	b.bg:SetAllPoints()
	b.bar = accent(b:CreateTexture(nil, "BORDER"), 0.9)
	b.bar:SetPoint("TOPLEFT")
	b.bar:SetPoint("BOTTOMLEFT")
	b.bar:SetWidth(3)
	b.plate = b:CreateTexture(nil, "BORDER")
	b.plate:SetSize(56, 56)
	b.plate:SetPoint("TOPLEFT", 14, -12)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(48, 48)
	b.icon:SetPoint("CENTER", b.plate, "CENTER")
	b.icon:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
	b.name = text(b, "GameFontHighlightLarge")
	b.name:SetPoint("TOPLEFT", 84, -13)
	b.sub = text(b, "GameFontHighlightSmall")
	b.sub:SetPoint("TOPLEFT", 84, -35)
	b.desc = text(b, "GameFontDisableSmall")
	b.desc:SetPoint("TOPLEFT", 84, -52)
	b.desc:SetWordWrap(true)
	b.more = button(b, L["Options"], function(self) optionsMenu(self) end)
	b.more:SetPoint("TOPRIGHT", -10, -12)
	b.invite = button(b, L["Invite"], function(self) inviteMenu(self) end, true)
	b.invite:SetPoint("RIGHT", b.more, "LEFT", -6, 0)
	tip(b.invite, function() return L["Invite a seller"], L["Their addon asks them whether to join; the community's name goes to them alone. A seller without the addon gets nothing."] end)
	-- one line to type in: a community's name (found, join, change) or a seller to invite
	b.ask = text(b, "GameFontNormalSmall")
	b.box = CreateFrame("EditBox", nil, b, "InputBoxTemplate")
	b.box:SetSize(180, 20)
	b.box:SetAutoFocus(false)
	b.box:SetMaxLetters(48)
	b.box:SetPoint("LEFT", b.ask, "RIGHT", 10, 0)
	b.box:SetScript("OnEnterPressed", submit)
	b.box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
		if P.mode then P.mode = nil UI.Refresh() end
	end)
	b.ok = button(b, "", submit, true)
	b.ok:SetPoint("LEFT", b.box, "RIGHT", 8, 0)
	b.cancel = button(b, L["Cancel"], function()
		P.mode = nil
		b.box:SetText("")
		b.box:ClearFocus()
		UI.Refresh()
	end)
	b.cancel:SetPoint("LEFT", b.ok, "RIGHT", 4, 0)
	-- invitations, while in no community: one line each
	b.invites = {}
	for i = 1, 3 do
		local r = CreateFrame("Frame", nil, b)
		r:SetHeight(24)
		r.bg = flat(r, "BACKGROUND", 0, 0, 0, 0.25)
		r.bg:SetAllPoints()
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(18, 18)
		r.icon:SetPoint("LEFT", 6, 0)
		r.icon:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
		r.text = text(r, "GameFontHighlightSmall")
		r.text:SetPoint("LEFT", 30, 0)
		r.no = button(r, L["No thanks"], function() N.DeclineInvite(r.inv) end)
		r.no:SetPoint("RIGHT", -4, 0)
		r.yes = button(r, L["Join"], function(self) if accept(self, r.inv) then UI.Refresh() end end, true)
		r.yes:SetPoint("RIGHT", r.no, "LEFT", -4, 0)
		b.invites[i] = r
	end
end

local function buildTiles(body)
	P.tiles = {}
	for i = 1, 4 do
		local box = CreateFrame("Frame", nil, body)
		box:SetHeight(54)
		box.bg = flat(box, "BACKGROUND", 1, 1, 1, 0.045)
		box.bg:SetAllPoints()
		box.top = accent(box:CreateTexture(nil, "BORDER"), 0.5)
		box.top:SetHeight(2)
		box.top:SetPoint("TOPLEFT")
		box.top:SetPoint("TOPRIGHT")
		box.label = text(box, "GameFontNormalSmall")
		box.label:SetPoint("TOPLEFT", 8, -7)
		box.label:SetPoint("RIGHT", -4, 0)
		box.value = text(box, "GameFontHighlightLarge")
		box.value:SetPoint("TOPLEFT", 8, -21)
		box.sub = text(box, "GameFontDisableSmall")
		box.sub:SetPoint("BOTTOMLEFT", 8, 5)
		box.sub:SetPoint("RIGHT", -4, 0)
		box:EnableMouse(true)
		tip(box, function(self) return self.tipTitle, self.tipText end)
		P.tiles[i] = box
	end
end

local function buildTabs(body)
	local bar = CreateFrame("Frame", nil, body)
	bar:SetHeight(26)
	bar.rule = flat(bar, "BORDER", 1, 1, 1, 0.1)
	bar.rule:SetHeight(1)
	bar.rule:SetPoint("BOTTOMLEFT")
	bar.rule:SetPoint("BOTTOMRIGHT")
	bar.buttons = {}
	for i, id in ipairs(VIEWS) do
		local t = CreateFrame("Button", nil, bar)
		t:SetHeight(26)
		t.id = id
		t.label = text(t, "GameFontNormal", "CENTER")
		t.label:SetPoint("CENTER", 0, 1)
		t.line = accent(t:CreateTexture(nil, "ARTWORK"), 1)
		t.line:SetHeight(2)
		t.line:SetPoint("BOTTOMLEFT")
		t.line:SetPoint("BOTTOMRIGHT")
		local hl = t:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.05)
		t:SetScript("OnClick", function(self) P.view = self.id UI.Refresh() end)
		bar.buttons[i] = t
	end
	P.tabs = bar
	-- the line under the other sellers: add a favourite by name
	local add = CreateFrame("Frame", nil, body)
	add:SetHeight(24)
	add.label = text(add, "GameFontDisableSmall")
	add.label:SetPoint("LEFT", 4, 0)
	add.label:SetText(L["Add a favourite:"])
	add.box = CreateFrame("EditBox", nil, add, "InputBoxTemplate")
	add.box:SetSize(160, 20)
	add.box:SetAutoFocus(false)
	add.box:SetMaxLetters(48)
	add.box:SetPoint("LEFT", add.label, "RIGHT", 12, 0)
	local function go()
		local name = (add.box:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
		if name ~= "" then N.SetFavourite(name, true) end
		add.box:SetText("")
		add.box:ClearFocus()
		UI.Refresh()
	end
	add.box:SetScript("OnEnterPressed", go)
	add.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	tip(add.box, function() return L["Add a favourite:"], L["A seller's name, for one you know but have not met here yet. Favourites get your customers before anyone but your community."] end)
	add.go = button(add, L["Add"], go)
	add.go:SetPoint("LEFT", add.box, "RIGHT", 8, 0)
	P.add = add
end

local function build(parent)
	N = ns.Net
	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	P.frame = f

	-- off: one line and a button
	P.off = CreateFrame("Frame", nil, f)
	P.off:SetAllPoints()
	local offText = P.off:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
	offText:SetPoint("TOP", 0, -70)
	offText:SetWidth(460)
	offText:SetText(L["Working with other sellers is off."])
	local offSub = P.off:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	offSub:SetPoint("TOP", offText, "BOTTOM", 0, -10)
	offSub:SetWidth(460)
	offSub:SetText(L["Your addon and theirs talk on a hidden channel: what you sell, where you are, whether your shop is open, and the customers you pass to each other. Never prices, earnings or conversations."])
	local turnOn = button(P.off, L["Turn it on"], function()
		ns.db.net = true
		N.Join()
		UI.Refresh()
	end, true)
	turnOn:SetPoint("TOP", offSub, "BOTTOM", 0, -14)

	local scroll = CreateFrame("ScrollFrame", "BFFCommunityScroll", f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 0, -2)
	scroll:SetPoint("BOTTOMRIGHT", -26, 0)
	local body = CreateFrame("Frame", nil, scroll)
	body:SetSize(600, 10)
	if scroll.SetScrollChild then scroll:SetScrollChild(body) end
	P.scroll, P.body = scroll, body
	buildBanner(body)
	buildTiles(body)
	buildTabs(body)
	return f
end

-- ---------------------------------------------------------------------------------------------
-- Draw: the row of our communities, in order (the first gets our customers first), and "+ Join another".
local function makeChoice()
	local f = CreateFrame("Button", nil, P.body)
	f:SetHeight(28)
	f.bg = flat(f, "BACKGROUND", 1, 1, 1, 0.05)
	f.bg:SetAllPoints()
	f.on = accent(f:CreateTexture(nil, "BORDER"), 0.18)
	f.on:SetAllPoints()
	f.line = accent(f:CreateTexture(nil, "ARTWORK"), 1)
	f.line:SetHeight(2)
	f.line:SetPoint("BOTTOMLEFT")
	f.line:SetPoint("BOTTOMRIGHT")
	local hl = f:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	f.plate = f:CreateTexture(nil, "ARTWORK")
	f.plate:SetSize(22, 22)
	f.plate:SetPoint("LEFT", 4, 0)
	f.icon = f:CreateTexture(nil, "OVERLAY")
	f.icon:SetSize(18, 18)
	f.icon:SetPoint("CENTER", f.plate, "CENTER")
	f.icon:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
	f.label = text(f, "GameFontHighlightSmall")
	f.label:SetPoint("LEFT", 32, 0)
	f:SetScript("OnClick", function(self)
		P.mode = nil
		if self.cc then P.sel = self.cc.name else typeIn("join") return end
		if P.view ~= "activity" and P.view ~= "sellers" and P.view ~= "communities" then P.view = "members" end
		UI.Refresh()
	end)
	tip(f, function(self) return self.tipTitle, self.tipText end)
	return f
end
local function drawChoices(W, sel, list)
	local x = 0
	local function chip(cc)
		local f = take("choice", makeChoice)
		f.cc = cc
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", x, 0)
		local on = cc and sel and cc.tag == sel.tag
		f.on:SetShown(on and true or false)
		f.line:SetShown(on and true or false)
		if cc then
			local icon, hue = P.Emblem(cc.tag)
			f.icon:SetTexture(icon)
			f.plate:SetColorTexture(hue[1], hue[2], hue[3], 0.6)
			f.icon:Show()
			f.plate:Show()
			f.label:ClearAllPoints()
			f.label:SetPoint("LEFT", 32, 0)
			f.label:SetText(cc.name)
			f.tipTitle = cc.name
			f.tipText = cc.rank == 1 and L["First choice for your customers."] or L["Choice %d for your customers."]:format(cc.rank)
		else
			f.icon:Hide()
			f.plate:Hide()
			f.label:ClearAllPoints()
			f.label:SetPoint("LEFT", 10, 0)
			f.label:SetText(c(GREY, L["+ Join another"]))
			f.tipTitle = L["Join another community"]
			f.tipText = L["You can be in up to %d communities. Customers you cannot serve go to the first one's members first, then to the next one's."]:format(N.MAX_CIRCLES)
		end
		local w = (tonumber(f.label:GetStringWidth()) or 60) + (cc and 44 or 20)
		f:SetWidth(w)
		x = x + w + 6
	end
	for _, cc in ipairs(list) do chip(cc) end
	if #list < N.MAX_CIRCLES then chip(nil) end
	return -34
end

-- Draw: the banner
local function drawBanner(y0, W, circle, members, sel)
	local b = P.banner
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", 0, y0)
	b:SetWidth(W)
	local editing = circle and (P.mode == "invite" or P.mode == "join")
	b.invite:SetShown(circle ~= nil)
	b.desc:SetWidth(W - 84 - 210)
	local h
	if circle then
		local icon, hue = P.Emblem(sel.tag)
		b.icon:SetTexture(icon)
		b.icon:SetDesaturated(false)
		b.plate:SetColorTexture(hue[1], hue[2], hue[3], 0.55)
		b.name:SetText(circle)
		local online, open = 0, 0
		for _, m in ipairs(members) do
			if m.online then
				online = online + 1
				if m.s.open then open = open + 1 end
			end
		end
		b.sub:SetText(plural(#members, "1 member", "%d members") .. c(GREY, "  ·  ") .. c(GREEN, L["%d online"]:format(online))
			.. c(GREY, "  ·  " .. L["%d with the shop open"]:format(open)))
		b.desc:SetText((sel.rank == 1 and L["Customers you cannot serve go to members first, and theirs come to you."]
			or L["Customers you cannot serve go to members of %s first, then to members here. Members here send you theirs."]:format(N.Circle()))
			.. " " .. (sel.listed and L["In the list of communities: any seller with the addon can join."] or L["Kept off the list: only who knows the name can join."]))
		b.desc:SetShown(not editing)
		h = 84
	else
		b.icon:SetTexture("Interface\\Icons\\INV_Misc_Horn_01")
		b.icon:SetDesaturated(true)
		b.plate:SetColorTexture(1, 1, 1, 0.08)
		b.name:SetText(L["Start a community of sellers"])
		b.sub:SetText(c(GREY, L["or join one: pick it under Communities below, or type its name."]))
		b.desc:SetText(L["Members send each other the customers they cannot serve, see who is online and what each sells, and thank each other. A new community is in the list of communities unless you keep it off (Options)."])
		b.desc:SetShown(true)
		h = 112
	end
	-- the line to type in
	local typing = not circle or editing
	b.ask:SetShown(typing)
	b.box:SetShown(typing)
	b.ok:SetShown(typing)
	b.cancel:SetShown(editing and true or false)
	if typing then
		b.ask:ClearAllPoints()
		b.ask:SetPoint("TOPLEFT", 84, circle and -56 or -88)
		b.ask:SetText(P.mode == "invite" and L["Seller's name:"] or L["Name:"])
		b.ok:Label(P.mode == "invite" and L["Send invitation"] or L["Create or join"])
		b.box:SetMaxLetters(P.mode == "invite" and 48 or 32)
	end
	-- invitations
	local invites = circle and {} or N.Invites()
	for i, r in ipairs(b.invites) do
		local inv = invites[i]
		r.inv = inv
		r:SetShown(inv ~= nil)
		if inv then
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 84, -h)
			r:SetPoint("RIGHT", -10, 0)
			r.icon:SetTexture((P.Emblem(N.TagOf(inv.name))))
			r.text:SetText(L["%s invites you to %s"]:format(seller(inv.from), c(GOLD, inv.name)))
			h = h + 28
		end
	end
	b:SetHeight(h)
	return y0 - h - 10
end

local function drawTiles(y, W, members, chips, gaps, coverable)
	local online, open, helped, kudos = 0, 0, 0, 0
	for _, m in ipairs(members) do
		if m.online then
			online = online + 1
			if m.s.open then open = open + 1 end
		end
		helped = helped + N.HelpedBy(m.s)
		kudos = kudos + (tonumber(m.s.kudos) or 0)
	end
	local gapNames = {}
	for _, sv in ipairs(gaps) do gapNames[#gapNames + 1] = sv.title end
	local tiles = {
		{ L["Online now"], L["%d of %d"]:format(online, #members), L["%d with the shop open"]:format(open) },
		{ L["Customers passed on"], tostring(helped), L["by members, last 7 days"] },
		{ L["Thanks received"], tostring(kudos), L["by members, all told"] },
		{ L["Services covered"], L["%d of %d"]:format(#chips, coverable), #gaps == 0 and L["everything is sold"] or L["%d nobody sells yet"]:format(#gaps),
			#gaps > 0 and L["Nobody sells yet: %s. A seller who does would be worth inviting."]:format(table.concat(gapNames, ", ")) or nil },
	}
	local tw = (W - 3 * 8) / 4
	for i, box in ipairs(P.tiles) do
		local t = tiles[i]
		box:Show()
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", (i - 1) * (tw + 8), y)
		box:SetWidth(tw)
		box.label:SetText(t[1])
		box.value:SetText(t[2])
		box.sub:SetText(t[3])
		box.tipTitle, box.tipText = t[4] and t[1] or nil, t[4]
	end
	return y - 54 - 12
end

local function drawTabs(y, W, circle, counts)
	local bar = P.tabs
	bar:ClearAllPoints()
	bar:SetPoint("TOPLEFT", 0, y)
	bar:SetWidth(W)
	if not circle and P.view == "members" then P.view = nil end
	P.view = P.view or (circle and "members" or "communities")
	local x = 0
	for _, t in ipairs(bar.buttons) do
		local shown = t.id ~= "members" or circle ~= nil
		t:SetShown(shown)
		if shown then
			local title = (t.id == "members" and L["Members"]) or (t.id == "activity" and L["Activity"])
				or (t.id == "communities" and L["Communities"]) or (circle and L["Other sellers"] or L["Sellers"])
			local n = counts[t.id]
			if t.id == "activity" then
				title = title .. (n > 0 and ("  " .. c(RED, "(" .. n .. ")")) or "")
			elseif n > 0 then
				title = title .. "  " .. c(GREY, n)
			end
			t.label:SetText(title)
			local on = P.view == t.id
			t.line:SetShown(on)
			if on then t.label:SetTextColor(1, 1, 1) else t.label:SetTextColor(0.62, 0.62, 0.62) end
			local w = (tonumber(t.label:GetStringWidth()) or 60) + 28
			t:SetWidth(w)
			t:ClearAllPoints()
			t:SetPoint("BOTTOMLEFT", x, 0)
			x = x + w + 4
		end
	end
	return y - 26 - 10
end

-- ---------------------------------------------------------------------------------------------
-- Draw: people (members and other sellers alike)
local function makePerson(i)
	local r = UI.Row(P.body, 34, i)
	r.status = r:CreateTexture(nil, "ARTWORK")
	r.status:SetSize(14, 14)
	r.status:SetPoint("LEFT", 8, 0)
	r.name = text(r, "GameFontHighlight")
	r.name:SetPoint("TOPLEFT", 28, -4)
	r.sub = text(r, "GameFontDisableSmall")
	r.sub:SetPoint("BOTTOMLEFT", 28, 5)
	r.icons = {}
	for k = 1, 6 do
		local t = r:CreateTexture(nil, "ARTWORK")
		t:SetSize(20, 20)
		t:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
		r.icons[k] = t
	end
	r.right1 = text(r, "GameFontHighlightSmall", "RIGHT")
	r.right2 = text(r, "GameFontDisableSmall", "RIGHT")
	r.star = CreateFrame("Button", nil, r)
	r.star:SetSize(16, 16)
	r.star:SetPoint("RIGHT", -10, 0)
	r.star.icon = r.star:CreateTexture(nil, "ARTWORK")
	r.star.icon:SetAllPoints()
	r.star.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
	r.star:SetScript("OnClick", function() if r.e then N.SetFavourite(r.e.s.name, not r.e.s.fav) end end)
	tip(r.star, function() return L["Favourite"], L["A favourite gets your customers before anyone but your community."] end)
	r:SetScript("OnMouseUp", function(self) if self.e and not self.e.me then personMenu(self, self.e) end end)
	return r
end
local function person(y, W, e, withStar)
	local r = take("person", makePerson)
	place(r, y, W)
	r.e = e
	local s = e.s
	r.status:SetTexture(not e.online and STATUS.off or (s.open and STATUS.open or STATUS.closed))
	local marks = {}
	if e.me then marks[#marks + 1] = L["you"] end
	if s.fav then marks[#marks + 1] = c(GOLD, L["favourite"]) end
	if s.travel then marks[#marks + 1] = c(BLUE, L["teleports"]) end
	if s.block then marks[#marks + 1] = c(RED, L["blocked"]) end
	r.name:SetText(c(e.online and classHex(s.class) or GREY, short(s.name)) .. (#marks > 0 and ("  " .. c(GREY, table.concat(marks, " · "))) or ""))
	r.sub:SetText(e.online and (zoneName(s.zone) .. "  ·  " .. (s.open and c(GREEN, L["shop open"]) or L["shop closed"]))
		or L["seen %s ago"]:format(ago(wall() - (s.seen or 0))))
	local x, k = math.floor(W * 0.38), 0
	for _, sv in ipairs(sold(s)) do
		if sv.icon and k < #r.icons then
			k = k + 1
			local t = r.icons[k]
			t:SetTexture(sv.icon)
			t:SetDesaturated(not e.online)
			t:SetAlpha(e.online and 1 or 0.6)
			t:ClearAllPoints()
			t:SetPoint("LEFT", x + (k - 1) * 24, 0)
			t:Show()
		end
	end
	for j = k + 1, #r.icons do r.icons[j]:Hide() end
	-- on the right: what they did for the community, and what passed between you
	local right = withStar and -34 or -10
	r.star:SetShown(withStar and not e.me)
	r.star.icon:SetDesaturated(not s.fav)
	r.star:SetAlpha(s.fav and 1 or 0.35)
	local helped, kudos = N.HelpedBy(s), tonumber(s.kudos) or 0
	local deeds = {}
	if helped > 0 then deeds[#deeds + 1] = L["helped %d this week"]:format(helped) end
	if kudos > 0 then deeds[#deeds + 1] = L["%d thanks"]:format(kudos) end
	r.right1:ClearAllPoints()
	r.right1:SetPoint("TOPRIGHT", right, -5)
	r.right1:SetText(table.concat(deeds, "  ·  "))
	r.right2:ClearAllPoints()
	r.right2:SetPoint("BOTTOMRIGHT", right, 5)
	r.right2:SetText(((s.sent or 0) + (s.got or 0)) > 0 and L["you sent %d · they sent %d"]:format(s.sent or 0, s.got or 0) or "")
	local what = soldText(s)
	r.tipTitle = short(s.name)
	r.tipText = (what ~= "" and L["Sells: %s"]:format(what) or L["Sells nothing the addon knows yet."])
		.. (s.travel and ("\n" .. L["Teleports to customers in other cities."]) or "")
		.. (e.me and "" or ("\n\n" .. L["Click: whisper, pass a customer on, favourite, block."]))
	return y - 34
end
local function byOnline(a, b)
	if a.online ~= b.online then return a.online end
	local ha, hb = N.HelpedBy(a.s), N.HelpedBy(b.s)
	if ha ~= hb then return ha > hb end
	return short(a.s.name) < short(b.s.name)
end

-- What the community covers: one chip per service, green while a member who sells it is online.
local function makeChip()
	local f = CreateFrame("Frame", nil, P.body)
	f:SetHeight(24)
	f.bg = flat(f, "BACKGROUND", 1, 1, 1, 0.06)
	f.bg:SetAllPoints()
	f.dot = f:CreateTexture(nil, "ARTWORK")
	f.dot:SetSize(12, 12)
	f.dot:SetPoint("LEFT", 6, 0)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(16, 16)
	f.icon:SetPoint("LEFT", 22, 0)
	f.icon:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
	f.label = text(f, "GameFontHighlightSmall")
	f.label:SetPoint("LEFT", 42, 0)
	f:EnableMouse(true)
	tip(f, function(self) return self.tipTitle, self.tipText end)
	return f
end
local function drawCoverage(y, W, chips, gaps)
	y = section(y, W, L["What we cover"])
	local x = 0
	for _, ch in ipairs(chips) do
		local f = take("chip", makeChip)
		f.label:SetText(ch.sv.title)
		local w = (tonumber(f.label:GetStringWidth()) or 60) + 52
		if x > 0 and x + w > W then x, y = 0, y - 30 end
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", x, y)
		f:SetWidth(w)
		f.dot:SetTexture(#ch.on > 0 and STATUS.open or STATUS.off)
		f.icon:SetTexture(ch.sv.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
		f.icon:SetDesaturated(#ch.on == 0)
		f.tipTitle = ch.sv.title
		local lines = {}
		if #ch.on > 0 then lines[#lines + 1] = L["Online now: %s"]:format(table.concat(ch.on, ", ")) end
		if #ch.off > 0 then lines[#lines + 1] = L["Offline: %s"]:format(table.concat(ch.off, ", ")) end
		f.tipText = table.concat(lines, "\n")
		x = x + w + 6
	end
	if #chips > 0 then y = y - 32 end
	if #gaps > 0 then
		local names = {}
		for _, sv in ipairs(gaps) do names[#names + 1] = sv.title end
		y = line(y, W, L["Nobody sells yet: %s. A seller who does would be worth inviting."]:format(table.concat(names, ", ")))
	end
	return y - 6
end

-- Who helped most this week: one bar each, by the customers they passed on.
local function makeBar()
	local f = CreateFrame("Frame", nil, P.body)
	f:SetHeight(20)
	f.rank = text(f, "GameFontDisableSmall", "RIGHT")
	f.rank:SetPoint("LEFT", 0, 0)
	f.rank:SetWidth(18)
	f.name = text(f, "GameFontHighlightSmall")
	f.name:SetPoint("LEFT", 26, 0)
	f.name:SetWidth(120)
	f.track = flat(f, "BACKGROUND", 1, 1, 1, 0.05)
	f.track:SetHeight(8)
	f.track:SetPoint("LEFT", 152, 0)
	f.bar = accent(f:CreateTexture(nil, "ARTWORK"), 0.85)
	f.bar:SetHeight(8)
	f.bar:SetPoint("LEFT", 152, 0)
	f.value = text(f, "GameFontHighlightSmall")
	return f
end
local function drawHelpers(y, W, members)
	y = section(y, W, L["Most helpful this week"])
	local list = {}
	for _, m in ipairs(members) do
		if N.HelpedBy(m.s) > 0 then list[#list + 1] = m end
	end
	table.sort(list, function(a, b)
		local ha, hb = N.HelpedBy(a.s), N.HelpedBy(b.s)
		if ha ~= hb then return ha > hb end
		return short(a.s.name) < short(b.s.name)
	end)
	P.shown.helpers = list
	if #list == 0 then return line(y, W, L["No customer passed on in the community this week yet. Each one shows here."]) end
	local top = N.HelpedBy(list[1].s)
	local track = math.max(60, W - 152 - 130)
	for i = 1, math.min(5, #list) do
		local m = list[i]
		local f = take("bar", makeBar)
		place(f, y, W)
		local n = N.HelpedBy(m.s)
		f.rank:SetText(i)
		f.name:SetText(c(classHex(m.s.class), short(m.s.name)) .. (m.me and c(GREY, "  " .. L["you"]) or ""))
		f.track:SetWidth(track)
		f.bar:SetWidth(math.max(2, math.floor(track * n / top)))
		f.value:ClearAllPoints()
		f.value:SetPoint("LEFT", 152 + track + 10, 0)
		local kudos = tonumber(m.s.kudos) or 0
		f.value:SetText(plural(n, "1 customer", "%d customers") .. (kudos > 0 and c(GREY, "  ·  " .. L["%d thanks"]:format(kudos)) or ""))
		y = y - 22
	end
	return y - 6
end

local function drawMembers(y, W, members, chips, gaps)
	table.sort(members, byOnline)
	P.shown.members = members
	for i = 1, math.min(PEOPLE_MAX, #members) do y = person(y, W, members[i], false) end
	if #members > PEOPLE_MAX then y = line(y - 4, W, L["and %d more"]:format(#members - PEOPLE_MAX)) end
	y = drawCoverage(y - 12, W, chips, gaps)
	return drawHelpers(y, W, members)
end

-- ---------------------------------------------------------------------------------------------
-- Draw: activity
local function makeMissed(i)
	local r = UI.Row(P.body, 28, i)
	r.when = text(r, "GameFontDisableSmall")
	r.when:SetPoint("LEFT", 8, 0)
	r.when:SetWidth(44)
	r.who = text(r, "GameFontHighlight")
	r.who:SetPoint("LEFT", 56, 0)
	r.who:SetWidth(120)
	r.pass = button(r, L["Pass on"], function(self) if r.m then passMenu(self, r.m) end end, true)
	r.pass:SetPoint("RIGHT", -6, 0)
	tip(r.pass, function(self) return L["Pass on"], self.tipText end)
	r.state = text(r, "GameFontDisableSmall", "RIGHT")
	r.state:SetPoint("RIGHT", r.pass, "LEFT", -10, 0)
	r.what = text(r, "GameFontHighlightSmall")
	r.what:SetPoint("LEFT", 180, 0)
	r.what:SetPoint("RIGHT", r.state, "LEFT", -8, 0)
	return r
end
local function makeEvent(i)
	local r = UI.Row(P.body, 28, i)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(18, 18)
	r.icon:SetPoint("LEFT", 8, 0)
	r.act = button(r, "", function(self) if r.action and r.action(self) then UI.Refresh() end end, true)
	r.act:SetPoint("RIGHT", -6, 0)
	tip(r.act, function(self) return self.tipTitle, self.tipText end)
	r.when = text(r, "GameFontDisableSmall", "RIGHT")
	r.text = text(r, "GameFontHighlightSmall")
	r.text:SetPoint("LEFT", 34, 0)
	r.text:SetPoint("RIGHT", r.when, "LEFT", -10, 0)
	return r
end
local ARROW_OUT, ARROW_IN = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up"
local FEED_TEXT = {
	joined = { "You joined %s", "%s joined %s" }, left = { "You left %s", "%s left %s" },
}
-- One line of what happened: icon, sentence, how long ago, and a button when there is something to do.
local function event(y, W, a)
	local r = take("event", makeEvent)
	place(r, y, W)
	local e = a.e
	local what = e.what and c(GREY, "  ·  " .. e.what) or ""
	local icon, crop, sentence, state, action, label, tipText = nil, false, "", nil, nil, nil, nil
	if a.kind == "out" then
		icon, sentence = ARROW_OUT, L["You passed %s to %s"]:format(c(WHITE, short(e.customer)), seller(e.seller)) .. what
		state = (e.thankedBack and c(GREEN, e.served and L["served"] or L["thanked you"])) or (e.taken and L["taken"])
			or (e.lost and c(RED, L["not taken"])) or nil
	elseif a.kind == "in" then
		icon, sentence = ARROW_IN, L["%s passed you %s"]:format(seller(e.seller), c(WHITE, short(e.customer))) .. what
		if e.thanked then state = c(GREEN, L["thanked"]) elseif e.served then state = c(GREEN, L["served"]) end
		if not e.thanked then
			action, label = function() return N.Thank(e) end, L["Thank"]
			tipText = L["Sends a thank-you to %s's addon: one line in their chat, nothing in public."]:format(short(e.seller))
		end
	elseif a.kind == "thanks" then
		icon, crop = "Interface\\Icons\\INV_Misc_Gift_01", true
		sentence = L[e.served and "%s served %s and thanked you" or "%s thanked you for %s"]:format(seller(e.who), c(WHITE, short(e.customer))) .. what
	elseif FEED_TEXT[a.kind] then
		icon, crop = (P.Emblem(N.TagOf(e.community or ""))), true
		local community = c(GOLD, e.community or "")
		sentence = e.me and L[FEED_TEXT[a.kind][1]]:format(community) or L[FEED_TEXT[a.kind][2]]:format(seller(e.who), community)
	elseif a.kind == "invite" then
		icon, crop = (P.Emblem(N.TagOf(e.community or ""))), true
		sentence = L["%s invited you to %s"]:format(seller(e.who), c(GOLD, e.community or ""))
		local inv = N.InviteFrom(e.who, e.community)
		if inv then
			action, label = function(anchor) return accept(anchor, inv) end, L["Join"]
			if #N.Circles() >= N.MAX_CIRCLES then tipText = L["You are in %d communities already: choose one to leave."]:format(N.MAX_CIRCLES) end
		end
	else -- invited
		icon, crop = "Interface\\Icons\\INV_Scroll_03", true
		sentence = L["You invited %s to %s"]:format(seller(e.who), c(GOLD, e.community or ""))
	end
	r.icon:SetTexture(icon)
	if crop then r.icon:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4]) else r.icon:SetTexCoord(0, 1, 0, 1) end
	r.icon:SetDesaturated(a.kind == "left")
	r.text:SetText(sentence)
	r.action = action
	r.act:SetShown(action ~= nil)
	r.act.tipTitle, r.act.tipText = label, tipText
	if action then r.act:Label(label) end
	r.when:ClearAllPoints()
	if action then r.when:SetPoint("RIGHT", r.act, "LEFT", -10, 0) else r.when:SetPoint("RIGHT", -10, 0) end
	r.when:SetText((state and (state .. c(GREY, "  ·  ")) or "") .. ago(wall() - (a.at or 0)))
	return y - 28
end
local function drawActivity(y, W)
	local missed = N.Missed()
	P.shown.missed = missed
	if #missed > 0 then
		y = section(y, W, L["Whispers you could not serve"], L["last hour"])
		for i = 1, math.min(6, #missed) do
			local m = missed[i]
			local r = take("missed", makeMissed)
			place(r, y, W)
			r.m = m
			r.when:SetText(date and date("%H:%M", m.at) or "")
			r.who:SetText(c(WHITE, short(m.customer)))
			r.what:SetText(m.what or "")
			r.state:SetText(m.to and c(GREEN, L["passed on to %s"]:format(short(m.to))) or "")
			local n = #N.Candidates(m.service)
			r.pass:On(n > 0)
			r.pass.tipText = n > 0 and L["Choose a seller: their addon gets the customer on its Desk and invites or whispers them by its own settings. It takes it only if you are in their community or favourites."]
				or L["No seller with BFF who sells this is online. Sellers show up here when their addon says hello, every five minutes."]
			y = y - 28
		end
		y = y - 14
	end
	y = section(y, W, L["Recent activity"])
	local list = N.Activity(EVENTS_MAX)
	P.shown.activity = list
	if #list == 0 then return line(y, W, L["Nothing yet. Customers passed on, thanks and members joining show here."]) end
	for _, a in ipairs(list) do y = event(y, W, a) end
	return y - 6
end

-- ---------------------------------------------------------------------------------------------
-- Draw: the list of communities. One row each: emblem, name, members and who is on, what they sell, and Join (ours:
-- Open). Every community a member lists, heard in the last week; ours under them.
local function makeCommunity(i)
	local r = UI.Row(P.body, 40, i)
	r.plate = r:CreateTexture(nil, "ARTWORK")
	r.plate:SetSize(28, 28)
	r.plate:SetPoint("LEFT", 8, 0)
	r.icon = r:CreateTexture(nil, "OVERLAY")
	r.icon:SetSize(24, 24)
	r.icon:SetPoint("CENTER", r.plate, "CENTER")
	r.icon:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
	r.name = text(r, "GameFontHighlight")
	r.name:SetPoint("TOPLEFT", 46, -5)
	r.sub = text(r, "GameFontDisableSmall")
	r.sub:SetPoint("BOTTOMLEFT", 46, 6)
	r.icons = {}
	for k = 1, 8 do
		local t = r:CreateTexture(nil, "ARTWORK")
		t:SetSize(20, 20)
		t:SetTexCoord(CROP[1], CROP[2], CROP[3], CROP[4])
		r.icons[k] = t
	end
	r.join = button(r, L["Join"], function(self)
		local d = self.row and self.row.d
		if not d then return end
		if d.rank then
			P.sel, P.view = d.name, "members"
			UI.Refresh()
		else
			joinListed(self, d)
		end
	end, true)
	r.join.row, r.join.minW = r, 70
	r.join:SetPoint("RIGHT", -10, 0)
	return r
end
local function community(y, W, d)
	local r = take("community", makeCommunity)
	place(r, y, W)
	r.d = d
	local icon, hue = P.Emblem(d.tag)
	r.icon:SetTexture(icon)
	r.plate:SetColorTexture(hue[1], hue[2], hue[3], 0.55)
	local marks = {}
	if d.rank then marks[#marks + 1] = c(GREEN, L["you are in it"]) end
	if d.rank and not d.listed then marks[#marks + 1] = L["kept off the list"] end
	r.name:SetText(c(GOLD, d.name) .. (#marks > 0 and ("  " .. c(GREY, table.concat(marks, " · "))) or ""))
	r.sub:SetText(plural(d.members, "1 member", "%d members") .. "  ·  " .. (d.online > 0 and c(GREEN, L["%d online"]:format(d.online)) or L["%d online"]:format(0))
		.. (d.open > 0 and ("  ·  " .. L["%d with the shop open"]:format(d.open)) or "")
		.. (d.travel > 0 and ("  ·  " .. c(BLUE, plural(d.travel, "1 teleports", "%d teleport"))) or ""))
	local x, k = math.floor(W * 0.45), 0
	local titles = {}
	for _, sv in ipairs(P.cat) do
		if d.services[sv.id] then
			titles[#titles + 1] = sv.title
			if sv.icon and k < #r.icons then
				k = k + 1
				local t = r.icons[k]
				t:SetTexture(sv.icon)
				t:ClearAllPoints()
				t:SetPoint("LEFT", x + (k - 1) * 24, 0)
				t:Show()
			end
		end
	end
	for j = k + 1, #r.icons do r.icons[j]:Hide() end
	r.join:Label(d.rank and L["Open"] or L["Join"])
	-- the tooltip: who is in it (online first), what they sell, what joining means
	table.sort(d.who, function(a, b)
		if a.online ~= b.online then return a.online end
		return short(a.s.name) < short(b.s.name)
	end)
	local names = {}
	for i = 1, math.min(10, #d.who) do
		local m = d.who[i]
		names[i] = c(m.online and classHex(m.s.class) or GREY, short(m.s.name))
	end
	if #d.who > 10 then names[#names + 1] = L["and %d more"]:format(#d.who - 10) end
	r.tipTitle = d.name
	r.tipText = L["Members: %s"]:format(table.concat(names, ", "))
		.. (#titles > 0 and ("\n" .. L["Sells: %s"]:format(table.concat(titles, ", "))) or "")
		.. (d.rank and "" or ("\n\n" .. L["Join: customers members cannot serve can come to you, and yours go to them. You can leave at any time (Options)."]))
	return y - 40
end
local function drawCommunities(y, W, list)
	local others, ours = {}, {}
	for _, d in ipairs(list) do table.insert(d.rank and ours or others, d) end
	P.shown.communities = list
	y = section(y, W, L["Communities to join"], #others > 0 and tostring(#others) or nil)
	if #others == 0 then
		y = line(y, W, #ours > 0 and L["No other community listed yet. One shows here when a member's addon says hello on the hidden channel, every five minutes."]
			or L["No community listed yet. A community shows here when one of its members' addon says hello on the hidden channel, every five minutes. Or start one above."])
	end
	for i = 1, math.min(OTHERS_MAX, #others) do y = community(y, W, others[i]) end
	if #others > OTHERS_MAX then y = line(y - 4, W, L["and %d more"]:format(#others - OTHERS_MAX)) end
	if #ours > 0 then
		y = section(y - 10, W, L["Yours"], N.MAX_CIRCLES and L["%d of %d"]:format(#ours, N.MAX_CIRCLES) or nil)
		for _, d in ipairs(ours) do y = community(y, W, d) end
	end
	return y - 10
end

-- ---------------------------------------------------------------------------------------------
-- Draw: other sellers
local function drawSellers(y, W)
	local list = {}
	for key, s in pairs(N.Sellers()) do
		if not ns.IsMe(s.name) and (s.block or not N.InCircle(s)) then
			list[#list + 1] = { key = key, s = s, online = N.Online(s, key) }
		end
	end
	table.sort(list, function(a, b)
		if (a.s.block and true or false) ~= (b.s.block and true or false) then return not a.s.block end
		if a.online ~= b.online then return a.online end
		if (a.s.fav and true or false) ~= (b.s.fav and true or false) then return a.s.fav == true end
		if (a.s.seen or 0) ~= (b.s.seen or 0) then return (a.s.seen or 0) > (b.s.seen or 0) end
		return short(a.s.name) < short(b.s.name)
	end)
	P.shown.sellers = list
	if #list == 0 then
		y = line(y, W, L["No other seller with BFF met yet. Sellers appear here when their addon says hello on the hidden channel, every five minutes."])
	end
	for i = 1, math.min(OTHERS_MAX, #list) do y = person(y, W, list[i], true) end
	if #list > OTHERS_MAX then y = line(y - 4, W, L["and %d more"]:format(#list - OTHERS_MAX)) end
	P.add:Show()
	P.add:ClearAllPoints()
	P.add:SetPoint("TOPLEFT", 0, y - 8)
	P.add:SetWidth(W)
	return y - 40
end

-- ---------------------------------------------------------------------------------------------
-- What the members sell, against everything the addon knows of: chips (sold), gaps (worth a word, sold by
-- nobody), and how many could be covered.
local function coverage(members)
	local cover = {}
	for _, m in ipairs(members) do
		if type(m.s.sells) == "string" then
			for id in m.s.sells:gmatch("[^,]+") do
				cover[id] = cover[id] or { on = {}, off = {} }
				table.insert(m.online and cover[id].on or cover[id].off, short(m.s.name))
			end
		end
	end
	local chips, gaps, coverable = {}, {}, 0
	for _, sv in ipairs(P.cat) do
		if cover[sv.id] then chips[#chips + 1] = { sv = sv, on = cover[sv.id].on, off = cover[sv.id].off }
		elseif sv.gap then gaps[#gaps + 1] = sv end
		if sv.gap or cover[sv.id] then coverable = coverable + 1 end
	end
	local extra = {}
	for id in pairs(cover) do
		if not P.catBy[id] then extra[#extra + 1] = id end
	end
	table.sort(extra)
	for _, id in ipairs(extra) do
		chips[#chips + 1] = { sv = { id = id, title = (id:gsub("^%l", string.upper)) }, on = cover[id].on, off = cover[id].off }
		coverable = coverable + 1
	end
	return chips, gaps, coverable
end
-- Things to do, for the number on the Activity button: invitations, whispers not passed on, customers received
-- and not thanked (two days).
local function todo()
	local n = #N.Invites()
	for _, m in ipairs(N.Missed()) do
		if not m.to then n = n + 1 end
	end
	for _, e in ipairs(N.Referrals()) do
		if wall() - (e.at or 0) > 2 * 86400 then break end
		if e.dir == "in" and not e.thanked then n = n + 1 end
	end
	return n
end

local function refresh()
	if not P.frame then return end
	N = ns.Net
	local on = N.Enabled()
	P.off:SetShown(not on)
	P.scroll:SetShown(on)
	if not on then return end
	local W = math.max(400, (tonumber(P.frame:GetWidth()) or 640) - 30)
	P.body:SetWidth(W)
	release()
	P.add:Hide()
	P.cat, P.catBy = N.Catalogue()
	P.shown = {}

	local sel, list = selected()
	local circle = sel and sel.name
	if not circle and (P.mode == "invite" or P.mode == "join") then P.mode = nil end
	local members = N.Members(circle)
	local chips, gaps, coverable = coverage(members)
	local others = 0
	for _, s in pairs(N.Sellers()) do
		if not ns.IsMe(s.name) and (s.block or not N.InCircle(s)) then others = others + 1 end
	end

	local y = drawBanner(circle and drawChoices(W, sel, list) or 0, W, circle, members, sel)
	for _, box in ipairs(P.tiles) do box:Hide() end
	if circle then y = drawTiles(y, W, members, chips, gaps, coverable) end
	local dir = N.Directory()
	local joinable = 0
	for _, d in ipairs(dir) do
		if not d.rank then joinable = joinable + 1 end
	end
	y = drawTabs(y, W, circle, { members = #members, activity = todo(), communities = joinable, sellers = others })
	if P.view == "members" then y = drawMembers(y, W, members, chips, gaps)
	elseif P.view == "activity" then y = drawActivity(y, W)
	elseif P.view == "communities" then y = drawCommunities(y, W, dir)
	else y = drawSellers(y, W) end
	P.body:SetHeight(-y + 10)
end
function P.SetView(id)
	P.view = id
	UI.Refresh()
end

local function status()
	if not (ns.Net and ns.Net.Enabled()) then return "" end
	return L["%d sellers with BFF heard from in the last 15 minutes. Referrals are a favour between sellers, nobody owes anything."]:format(ns.Net.OnlineCount())
end

UI.AddPage({ minH = 500, id = "network", order = 84, title = L["Community"], build = build, refresh = refresh, status = status })

-- An invitation arrives: the game's own question box asks (the line in chat and the Activity view say it too).
-- With every place taken, it offers to open the tab, where the Join button asks which one to leave.
if StaticPopupDialogs then
	StaticPopupDialogs.BFF_COMMUNITY_INVITE = {
		text = "%s", button1 = L["Join"], button2 = L["No thanks"],
		OnAccept = function(_, inv) if accept(nil, inv) then UI.Refresh() end end,
		OnCancel = function(_, inv, reason) if reason == "clicked" then ns.Net.DeclineInvite(inv) end end,
		timeout = 120, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
	}
	StaticPopupDialogs.BFF_COMMUNITY_INVITE_FULL = {
		text = "%s", button1 = L["Choose"], button2 = L["No thanks"],
		OnAccept = function()
			P.view = "activity"
			UI.ShowPage("network")
		end,
		OnCancel = function(_, inv, reason) if reason == "clicked" then ns.Net.DeclineInvite(inv) end end,
		timeout = 120, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
	}
end
ns.Listen("NET_INVITE", function(inv)
	if not (StaticPopup_Show and StaticPopupDialogs and StaticPopupDialogs.BFF_COMMUNITY_INVITE) then return end
	local full = #ns.Net.Circles() >= ns.Net.MAX_CIRCLES
	local msg = L["%s invites you to the sellers' community \"%s\"."]:format(short(inv.from), inv.name) .. "\n\n"
		.. L["Members send each other the customers they cannot serve."]
		.. (full and ("\n\n" .. L["You are in %d communities already: choose one to leave on the Community tab."]:format(ns.Net.MAX_CIRCLES)) or "")
	pcall(StaticPopup_Show, full and "BFF_COMMUNITY_INVITE_FULL" or "BFF_COMMUNITY_INVITE", msg, nil, inv)
end)
