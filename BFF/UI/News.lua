-- What's new: opens once after an update (the version in the .toc against db.seenVersion), a short list of
-- changes, and a tick to never show it again. /bff news opens it by hand.
local ADDON, ns = ...
local L = ns.L
local N = {}
ns.News = N

-- Newest first. A few short lines per version; the texts are fetched when the window opens.
N.CHANGES = {
	{ "0.9.7", {
		"If the Enchanting book won't open, whisper !ench. Each slot list shows an example you can send to add an enchant, like !add boots 7 agi.",
		"After each add, the reply shows your cart count, checkout command and other available slots. You can pick the next slot without scrolling back.",
		"Whisper !ench to switch slots before adding anything or to keep browsing after !cart. Both !add chest 4 stats and !add chest 4 all stats now work.",
	} },
	{ "0.9.6", {
		"BFF reads portal and enchant requests faster and sends invitations sooner. Your existing invitation rules still apply.",
		"With signatures enabled, enchant messages now say Enchanter's BFF and portal messages say Mage's BFF. Each customer still sees at most one signature per day.",
		"Type /bfftime start to measure how long BFF takes to send an invite after reading public chat. Type /bfftime to see the results, including FPS and network latency when available.",
		"Use /bfftime stop to pause or /bfftime reset to clear the results. The timer keeps only numbers and clears them on reload.",
	} },
	{ "0.9.5", {
		"Open Market > Material deals or type /bff mats to find Trade buyers for spare materials and sellers for shortages, even with your shop closed.",
		"Set stock targets, include your enchanting shopping list and keep customer materials aside. Enable local alerts or filter for prices better than Auctionator's last scan.",
		"Matches stay local for 15 minutes. Whisper opens a conversation for you to type. The assistant never posts, invites or trades.",
		"BFF recognizes more spellings of Fiery Weapon and short chest enchant requests like +4 stats.",
		"BFF recognizes more Darnassus portal requests, mixed English and French lockbox requests and Azerothium Legplates crafts. It filters out more portal ads and market chatter.",
		"If customers must bring materials, BFF skips public offers to buy the finished item alone. Shops that supply the item still see those buyers.",
	} },
	{ "0.9.4", {
		"Optional audit mode. /bff audit stream turns on WoW's local chat log, including private messages. Use /bff audit off to stop logging started by BFF.",
		"Use /bff audit for live public message counts by channel. BFF reports the total every 500 messages and keeps only counters while streaming.",
		"A separate local collector can archive public messages and check them for requests. The usual /bff audit on sample still works on its own.",
	} },
	{ "0.9.3", {
		"BFF recognizes short enchant requests like 'LF +5 agi necklace' and 'LF boots +7 stam' when the slot and bonus match a recipe.",
		"BFF ignores more free offers, Arcanum purchases and requests to disenchant items.",
		"BFF recognizes more portal and lockbox requests, including buyers who offer a tip for opening a box.",
		"Crafters can spot requests for 'alchy' and 'LHH' (Lionheart Helm). BFF filters out more buff requests and profession chatter.",
	} },
	{ "0.9.2", {
		"Whisper !ench for a shorter menu. Enchant replies link the materials and explain how to add enchants and review the cart.",
		"Use /bff audit on to review up to 5,000 public chat messages, including requests that BFF missed.",
		"Share a community and refer customers across Mage's BFF and Enchanter's BFF.",
	} },
	{ "0.9.1", {
		"Sharing your Enchanting book from a conversation window or with 'BFF: send my book' now starts with 'Whisper !ench to browse or click [book]' when whisper browsing is on. A very long book link goes on its own line right after.",
		"Adverts from other enchanters such as 'Free [Enchanting] tips what you want' are no longer read as requests. A buyer asking for a free enchant or offering a tip still is.",
		"No sound for a request the addon already answered for you, with a 'sorry, can't do' or the closest enchant you have. A request that needs you still chimes, also when that automatic reply is switched off.",
	} },
	{ "0.9.0", {
		"Chat and book searches understand 'agy' for Agility and 'clok' for cloak. A request for several Agility enchants now keeps each bonus with its piece of gear.",
		"!ench sends two whispers explaining how to browse and build a cart. Try !chest int 8 followed by !add, then !add fiery 2 for two casts. Use !cart for the enchants and !mats for the combined materials.",
		"!checkout puts the whole cart on one order and uses your usual invite settings. Browsing and editing the cart never invite anyone.",
		"Shopper's BFF 0.3.0 keeps the book open while buyers add enchants. They can change quantities, check out and keep one shopping list for the entire order.",
	} },
	{ "0.8.1", {
		"Whisper browsing with !ench is now on by default when you sell enchants. Turn it off under Enchanting > Prices and options > 'Let customers browse with !ench'. If you already turned it off, it stays off.",
	} },
	{ "0.8.0", {
		"Customers can browse your enchants by whisper: !ench lists your slots, !boots or !agi narrows it down, !boots agi 7 gives the recipe and its materials, !popular your five most asked. A search never places an order and never counts as a request.",
		"Try it on yourself first: 'Preview whisper replies' and 'Preview all slots' under Enchanting > Prices and options, or /bff enchtest. Nothing is sent.",
		"The book icon in a conversation window: a right-click sends one section of your book (Bracers, Chest, ...) as recipe links; a left-click still sends the whole book. Works for every profession. Open each profession window once after updating so its sections are saved.",
		"Customers who run Shopper's BFF 0.2.0 get a searchable copy of your book, with prices and materials, when you send your Enchanting book or they whisper !ench.",
		"The X of a conversation window now closes it during combat too. The order stays on your list.",
		"Fixed: with 'Quote both ways: their materials, or mine', the 'my mats' price is the one the order will really cost (customer discounts included), and a customer who takes 'your mats, tips welcome' is no longer charged your materials fee.",
	} },
	{ "0.7.4", {
		"Fixed: 'inf' and 'lsr' are read as Inferior and Lesser. 'LF enchanter inf stam chest' used to be offered the strongest stamina enchant you have.",
		"Whispers asking a price, like 'how much for +3 stats chest', are read as a request for that enchant, with or without a question mark.",
		"More spellings are understood: crusade, crusdaer, firy, feiry, fairy, life stealing, and '4' for 'for' ('what mats 4 inf stam chest'). 'WTB boots of agility' is an item and no longer counts as an enchant order.",
	} },
	{ "0.7.3", {
		"Conversation windows now start with the message the request was taken from: what the customer asked in Trade, General, /say or /yell shows among their lines, marked with where it was heard, e.g. (Trade), once they are yours. The same words are shown once, and it never counts as a new message.",
	} },
	{ "0.7.2", {
		"Faster: the addon reads a chat line and sends the invitation in about 40% less time than before (0.06 to 0.14 ms for a typical request, measured outside the game), with the very same answers. It also asks the game far less often which city you are in.",
		"Market panel: a new line, 'Invites, last 7 days', says how many invitations were sent, how many joined, how many were already in a group and how many declined.",
		"Log (/bff log): times to the millisecond, a line when someone you invited is already in a group, and a Copy button that puts the lines in a box to copy with Ctrl+C.",
	} },
	{ "0.7.1", {
		"Fixed: the mark button in conversation windows showed the game's 'blocked action' message instead of setting the raid icon. It now works. With 'Mark the customer when I open the trade' on, the icon goes on with the next-step button of their window or your one-key press, when that step is opening the trade.",
		"Fixed: after updating while the game was running, a /reload left the conversation windows with errors until the game was restarted. They now work, without the mark button, until the next restart.",
		"A raid icon you set on a customer comes off by itself after a minute, with your next press of the one-key bar or of a next-step button that is not a cast. The game takes an icon off only on a press of yours.",
	} },
	{ "0.7.0", {
		"Market panel: what is asked most now comes in two lists, what you have (green) and what you don't have (red). Worth a look before you buy a formula.",
		"Market panel, when to open: a grid of the seven days by 24 hours, each day shaded against its own busiest hour. Click a day and the bars show that day alone.",
		"A raid icon on your customer: a new icon button in every conversation window, small and large, marks someone of your group so you find them in a crowd. Settings > Automation > 'Mark the customer when I open the trade' puts it on with the press that opens the trade. The game allows it only on a press of yours.",
		"The Market counts more: requests for a service you switched off are counted, and what other sellers with the addon hear in other cities is kept apart, shown as thin blue lines, never added to your own numbers.",
		"Fixed: the Market panel opened behind the main window, and portals were listed in it as 'an enchant'.",
	} },
	{ "0.6.4", {
		"A whisper such as 'yooo i would like fiery weapon and movement speed on boots (8%) got mats' was left unanswered. 'Would like' and 'I'd like' now ask, a drawn-out greeting ('yooo', 'heyyy') is a greeting, and an enchant by its name with a second one on its piece is an order.",
		"When a customer names a number you don't have next to something you do, the invitation says so: 'I can do the weapon Crusader, not the bracer +7 strength (I have bracer +9 strength)'.",
	} },
	{ "0.6.3", {
		"\"Can I get 2 fiery\" is two Fiery Weapons, not a Fiery Weapon +2: a number before an enchant that has no number is how many they want.",
	} },
	{ "0.6.2", {
		"Faster again: from a line in chat to the invitation now takes about a third of the time it took, and a line of ordinary city chat a fifth. The word lists are indexed, so a line is looked up word by word and no longer searched once per word the addon knows. Nothing is read differently: tens of thousands of lines were read both ways, with the same answer every time.",
		"An enchant written the way the game names it ('Enchant Cloak - Agility') is that very recipe. With only Lesser Agility in your book the customer is told so and offered that one; before, the weaker one was taken without a word.",
		"The small conversation window has the icons of the large one, beside Dismiss: send your enchanting book, send the materials of their order.",
		"New icon in conversation windows, small and large: what is still missing of their order goes to the auction house (Auctionator) in one click.",
		"The shopping list saved in Auctionator for a customer is removed when you close their conversation, dismiss them or finish their order.",
		"Choose the sound of a new request: Settings > General, twenty of the game's sounds, heard as you pick. 'No sound' is there too.",
		"If you teleport to customers in other cities (Community tab): someone of your group who is elsewhere makes 'Go to Ironforge' your first step. For a mage who knows the teleport, the click casts it.",
		"A request in General, said or yelled beside you is from your city: nothing is asked of the game about where they are.",
		"Your recipe book is read more carefully: a recipe is yours only when the game says you learned it, and nothing is read while another addon or a linked book is changing what the profession window shows. Enchants that got into your book by mistake are taken out the next time you open your Enchanting window.",
		"Right-click a player's name or portrait: 'BFF: open chat' opens their conversation window.",
		"'Resistance cloak' is the all-resistances enchant, no longer answered with a fire resistance one. Another mage's 'I can port you to SW' and talk such as 'what enchant is best, crusader or fiery?' are not orders.",
	} },
	{ "0.6.1", {
		"One thing a customer clearly asks for, and you have, is enough to invite them, whatever else in the message is a guess. 'Can you do 8 stam on chest and stam on boots?' was listed and left alone.",
		"A piece and a stat without a number ('stam on boots') is an order for the strongest you have, and the invitation links it. 'Stam to chest and boots' is two orders.",
		"New setting for when only a guess fits (they want +6 stats on chest, you have +4): ask them whether that is the one, invite and ask, or do nothing. Settings > What I sell. A yes gets them invited.",
		"Fixed: somebody who declined your invitation, was in another group, or let it run out, and then whispered you again, was not invited again.",
		"While you are away (AFK) their window says so. When you are back, whoever whispered you in the last three minutes is dealt with.",
		"The website has the whole guide as one text for AI assistants: give yours the address wow-bff.com and ask it anything about the addon.",
	} },
	{ "0.6.0", {
		"Faster: the invitation goes out before anything else the addon does with a request.",
		"New conversation windows: small ones in one block, green for customers in your group and purple for the others, with the next step, Open trade, their order and Dismiss. The button in the corner makes one large; there a small list picks whisper or party chat. Sizes and order are in Settings > Look.",
		"New: a Materials tab in those windows. What the customer brings, what has arrived, what is missing, auction prices, and a search through Auctionator. Customers can whisper 'link mats' to get the list.",
		"New: a customer who is in another city is listed, not invited, and your click on Invite looks them up with /who. 'Invite anyway' is in Settings > Automation.",
		"Whispers are read far better: an enchant by its own name, without the piece and misspelt ('can you do supewrior impact?'), 'yo fiery, im at if', dex for agility, back for the cloak, wrist for the bracers. When several pieces can have it, the customer is asked which one.",
		"A customer who names an enchant you don't have, after you asked which one they need, now gets an answer with the closest one you have.",
		"Names of items are no requests: Fiery War Axe, Crusader's Chain Helm, Globe of Water. Neither is what another seller's BFF says to you.",
		"Materials for something they did not order: the addon finds the recipe that takes exactly those, or asks what they are for.",
		"Somebody who left your group is left alone for five minutes, unless they whisper you or ask for something else. Not the group leader? The leader is asked to invite your customers. Both are in Settings > Automation.",
		"The first whisper to a customer ends with '(via Mage's BFF addon)', once a day per customer, also with your own texts. One tick switches it off: Settings > Automation > Name the addon once a day per customer.",
		"Of the trade warnings only one is left: a customer who lowers the money they offer. Fixed: the game's 'BFF has been blocked' window.",
	} },
	{ "0.5.1", {
		"A city after \"at\" or \"near\" is where the customer is, not a portal they want: \"can I get fiery? I am at SW\" asks for the enchant only.",
	} },
	{ "0.5.0", {
		"New: the Community tab (it replaces the referrals view of Earnings). Sellers with BFF form communities: customers one of you cannot serve go to the others first. Up to three per character, in your order. Members, what you cover together, who helped most, activity, invitations, and thanks sent by themselves when a customer someone sent you pays.",
		"A mage can say they teleport to customers in other cities (Community tab, Options): other sellers see 'teleports' by their name, and how many members of a community do.",
		"A list of communities to join, under Communities in that tab. A community is listed unless you keep it off (Options): only its name goes out, for others to find it.",
		"Professions work like Enchanting: what the customer brings and what is still missing, Ask for mats, the scam guard, the materials and book icons of a conversation window, recipe links, and the closest recipe you have when they ask for one you don't.",
		"Craft requests are read better: long ones, 'legs' or 'gloves' for the piece, 'devilsaur legs and gloves' as two, 'je fournis les compos'; a crafter's own advert is not a request.",
		"Materials for more than they ordered (two sets for one Fiery Weapon, ten potions' worth for five) put more on the order: the enchant again, or more makes. A line in your chat says so; remove it in their window if it was a tip.",
		"A whisper like 'superior stam chest' or 'can i get superior stam for chest, advanced mining for gloves?' is an order, without the word enchant.",
		"A customer you took who is in another group, or whose invitation ran out, gets Invite back on their Desk row and in their window (marked 'In another group'). Inviting again whispers nothing.",
	} },
	{ "0.4.17", {
		"Fixed: with more than one customer in your group, only the first to pay got 'thank you!' (the same went for the price line when two joined close together). Each customer now gets their own line, with their name in front when another customer is in the group: 'Anna: thank you!'.",
		"Conversation windows show your party lines: a line said for one customer, or that names them, goes to them only; your answer goes to the one who just spoke; anything else shows in everyone's window in grey, marked (to the group). Someone who is not in your group never gets them. Their lines and yours are now easy to tell apart: gold on the left, blue on the right.",
		"Fixed: 'too few materials from ...' after an enchant, when they had already given you the materials in an earlier trade.",
		"A speech-bubble icon on each enchant of a conversation window sends that enchant's recipe link to the customer.",
		"Not the group leader? Clicking Invite asks the leader to invite them.",
		"Materials are written the short way: '2x[Strange Dust] 1x[Lesser Magic Essence]'.",
		"Earnings opens on the business analysis. Gains are green and losses red, as in any profit and loss report.",
		"Fixed: Open trade no longer pushes Remove out of the conversation window.",
	} },
	{ "0.4.16", {
		"Another crafter's 'LFW [Tailoring] [Enchanting] ...' is never read as a request, even whispered to you: what it lists is what they sell. 'LFW', 'looking for work', 'looking for customers' and 'cherche du travail' set the whole message aside, for every service.",
	} },
	{ "0.4.15", {
		"Important fix: a request that names no piece is no longer matched to the one enchant of yours with that stat. 'Any spell power enchants?' was taken as your necklace +6 and invited for, even when they then said '+65 on 2H'. A stat that several pieces carry is now only a guess, a guess is never invited for on its own, and a later message that names the piece replaces it.",
		"Enchant links in a whisper are always read as exact, however long the links make the message. The one answer names every enchant you don't have and offers the closest you have; a yes makes it their order.",
		"A whisper asking 'do you have ...' or 'u got ...' is a request: 'do you have +65 sp' is Spellblasting (+65 spell power, two-hander). A number no enchant has gets a plain 'can't do'.",
		"'I'm in SW' is where they are, not a portal they want.",
		"Read better: '+15 frost damage' is Winter's Might, 'mana per 5s' is mana regeneration, French 'hâte mineure' is haste; 'yes', 'yess' and 'y' answer the closest-enchant offer.",
	} },
	{ "0.4.14", {
		"In a trade for an enchant: once the materials are in your bags (they came in an earlier trade, or they are yours), the button of the conversation window says 'Enchant: ...' as soon as the trade opens. It picks what they ordered for the item they put in the bottom slot (a weapon enchant for a weapon), says so when the item fits nothing they ordered, and after the cast says to accept the trade.",
		"A whisper like 'want +10 int on chest' is read as an order without the word enchant. When you do not have that enchant but have one close to it, the one answer offers it as a link with its stat: 'the closest I have is [...] (+8 int), want that one?'. A yes from them makes it their order. The text is in /bff texts.",
		"When the addon only answers 'can't do' (an enchant you don't have, a portal you can't open), no conversation window opens. It opens when they write back.",
	} },
	{ "0.4.13", {
		"Important fix for enchanters: the game no longer freezes for a moment when you open your Enchanting book, link it in chat with a macro, or finish a trade. The addon used to read your whole book again each time (700 recipes with WoW Forever's); it now reads only what changed.",
	} },
	{ "0.4.12", {
		"Fixed: a whisper naming one of WoW Forever's own enchants without the word enchant, such as 'need Insight pls', was missed. Insight, Recovery, Revelation, Lotus Claw, Spellblasting, Dismantle, Living Stats, Law of Nature and the Grand enchants are now known by their name, like Crusader.",
		"Several enchants ordered: right-click the materials icon of the conversation window to send the materials of one enchant only.",
	} },
	{ "0.4.11", {
		"Two small icons at the end of the typing line of a conversation window, for enchanters: the book sends the link of your Enchanting book to that customer, the shard sends the materials for what they ordered (only what is still missing once part of it arrived). Party chat when they are in your group, a whisper otherwise.",
		"An order that would still give you a skill point is marked with a small orange arrow, where it used to say (skill up).",
	} },
	{ "0.4.10", {
		"On or off per character: each character is asked once, at its first login, whether BFF should run there. Off means it does nothing on that character. A mage you already set up stays on without being asked.",
		"The same switch is in Settings: Use BFF on this character. Switching reloads the interface. On a character where it is off, /bff brings the question back.",
	} },
	{ "0.4.9", {
		"Fixed: with 'close the shop when I leave the city' ticked, a portal or teleport from one city to another closed the shop. Leaving now counts only when you are still outside a city a few seconds later.",
		"The customer gets the enchant as a clickable link in the invite whisper and in party chat, where it used to be plain words.",
		"The question 'which enchant do you need?' now carries the link of your Enchanting book. If you changed that text yourself, add {book} to it in /bff texts.",
	} },
	{ "0.4.8", {
		"Enchanting with the Enchanting book closed: the enchant buttons beside the trade window, in the conversation and on the one-key bar no longer need the book open.",
		"Two enchants asked in two messages are two orders: the second no longer replaces the first. The same goes for crafted items. Portals, water and food still take the last message as a change of mind.",
	} },
	{ "0.4.7", {
		"The shop never opens by itself any more. Closed in a major city for 5 minutes: one line in chat reminds you, without a sound. The setting is under Settings > What I sell; untick it for no reminder.",
	} },
	{ "0.4.6", {
		"Enchanting in the trade window: once the customer puts their item in the bottom slot, the next-action button of their conversation becomes 'Enchant: what they ordered'. Click it, then click their item. With several enchants ordered, each row can be clicked.",
		"A closed shop is silent: no sound and no pop-up. To be told anyway: Settings > Listening > Tell me about requests while the shop is closed.",
		"No sound or pop-up for a public request you cannot serve, such as an enchant you do not have. The pop-up now says why the addon left a request to you (you are AFK, they declined a moment ago...).",
	} },
	{ "0.4.5", {
		"Fixed: an error that stopped conversation windows from opening on a whisper or an invite (0.4.4). Update and all is well.",
	} },
	{ "0.4.4", {
		"New: sellers with the addon help each other. Someone whispers you for a thing you cannot do: a seller in your zone who can gets the request, and whispers the buyer 'Mara told me you need a portal to Darnassus'. Nothing shows in chat, nobody owes anything. Earnings > Referrals lists who passed whom. Switch: Settings > Automation > Work with other BFF sellers.",
		"The Market panel shows what other sellers with the addon heard in other zones in the last hour. Only counts are shared: never prices, earnings, conversations or your customers.",
		"An Open trade button next to the name in a conversation: open the trade while the portal is casting.",
	} },
	{ "0.4.3", {
		"Share my setup now carries everything: prices, messages, adverts, every switch and preset, and what each module has set (the mage's own prices, enchanting fees and stars, profession prices). Customers and earnings are never part of it.",
		"The Share my setup button is at the top of Settings > Presets.",
		"A setup text made by a newer version says so and asks you to update, instead of 'the text is damaged'. A friend needs 0.4.3 or higher to import a setup made with it.",
	} },
	{ "0.4.2", {
		"Presets are edited in place: type your own name, switch each service on or off with its icon, and choose the automation level. Editing the preset in use changes your setup at once.",
		"A new preset no longer needs a name: it is called after what is on, such as 'Portals + Enchants'.",
		"Share my setup (Settings > Presets) makes one text with your prices, messages, switches, pauses and every preset. A friend pastes it under Settings > Data and clicks Import.",
	} },
	{ "0.4.1", {
		"Prices are typed in three fields: gold, silver and copper. No more '20s' or '1g'.",
		"Settings > What I sell: for each service, choose what happens on a request in public chat: invite and whisper, whisper only, invite only, or nothing. For portals, enchants and crafts the choice is for requests that do not say which one, such as 'LF enchanter'.",
		"Someone who declines your invitation, or whom you whispered and who never came, is left alone for 2 minutes. Both times are in Settings > Automation.",
		"Enchanting knows all 179 enchants of WoW Forever, with the right numbers, necklaces and off-hand items included.",
		"Enchant requests: misspelt words are understood ('agily'), a ring or helm no longer matches your bracer enchant, and an enchant you do not have (Boots - Speed) invites nobody. When the strength is not named, the invite links the enchant you have.",
		"Pressing an enchant without the materials tells the customer what is missing, with item links.",
		"Find me no longer raises a 'blocked action' error. The marker is set by the Find button of the portal bar or the Find me key; set that key again in Key Bindings.",
		"A misspelt city such as 'stomwind' is understood.",
		"The conversation window has a Remove button next to the name while that player is in your group.",
		"Stations are now called Presets, and each one shows what it holds.",
	} },
	{ "0.4.0", {
		"Earnings has a new view, Business analysis: income, costs, profit and margin for the last 7, 30 or 120 days, with a profit and loss graph day by day.",
		"It also lists the profit of each service, your best sellers, the best weekdays and hours, returning customers and what unpaid orders cost you.",
		"Profit per hour with the shop open is counted from this version on.",
	} },
	{ "0.3.4", {
		"Inside a dungeon or raid, group chat that the game keeps unreadable no longer raises an error.",
	} },
	{ "0.3.3", {
		"Another seller's advert, such as 'portals to IF and SW - tip what you can', is no longer listed as a request.",
	} },
	{ "0.3.2", {
		"A new Adverts tab: build each advert from a few choices, keep several, and mark which ones are active. 'Button for my bars' makes a macro.",
		"Prices by place: a Low, Normal or High level in a major city and outside it (Settings, under your prices).",
		"The shop can open when you walk into a major city and close when you leave. Both are off until ticked.",
		"A shop OPEN/CLOSED button stays on screen. Chat windows stack down the right side.",
		"A shared portal is opened straight away and paid afterwards. Collecting first is a tick in Settings > Automation.",
		"A customer who already has an order is not sent the general offer again; a counter-offer such as 'can i do 30s' is left for you to answer.",
		"Inside a dungeon or raid, group chat no longer creates requests.",
	} },
	{ "0.3.0", {
		"Each character has its own setup: what it sells, its prices and how much the addon does alone. Customers and earnings stay shared.",
		"Settings are sorted in short sections, with a search box. A gear on a tab opens its section.",
		"Stations: save a setup such as 'Portal stand' and bring it back in one click.",
		"A first-run setup in three steps. /bff setup shows it again.",
		"/bff log shows what the addon did: invites, whispers, group chat, trades.",
		"Look: accent colour, window size, opacity, locked position. The window can hide in combat.",
		"Share a setup: export your prices and messages as a text, import a friend's.",
		"The interface language can be chosen in Settings > Language.",
	} },
}

function N.Version()
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if get then
		local ok, v = pcall(get, ADDON, "Version")
		if ok and type(v) == "string" and v ~= "" then return v end
	end
	return ns.VERSION
end
if ns.edition then N.CHANGES = { { N.Version(), ns.edition.changes } } end
-- True when this version has not been seen yet and the player did not ask to never see the window.
function N.Due()
	local db = ns.db
	return not db.newsOff and db.seenVersion ~= nil and db.seenVersion ~= N.Version()
end
function N.Seen() ns.db.seenVersion = N.Version() end

local frame
local function build()
	local f = CreateFrame("Frame", "BFFNews", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(640, 460)
	f:SetPoint("CENTER", 0, 60)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	f.bffTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.bffTitle:SetPoint("TOP", 0, -18)
	-- the list scrolls (wheel or bar) when it is longer than the window
	local scroll = CreateFrame("ScrollFrame", "BFFNewsScroll", f, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 20, -48)
	scroll:SetPoint("BOTTOMRIGHT", -40, 48)
	local body = CreateFrame("Frame", nil, scroll)
	body:SetSize(576, 10)
	if scroll.SetScrollChild then scroll:SetScrollChild(body) end
	f.scroll, f.body = scroll, body
	f.text = body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.text:SetPoint("TOPLEFT", 4, -2)
	f.text:SetWidth(568)
	if f.text.SetWordWrap then f.text:SetWordWrap(true) end
	f.text:SetJustifyH("LEFT")
	f.text:SetJustifyV("TOP")
	f.text:SetSpacing(4)
	f.never = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	f.never:SetSize(24, 24)
	f.never:SetPoint("BOTTOMLEFT", 18, 14)
	f.never:SetScript("OnClick", function(self) ns.db.newsOff = self:GetChecked() and true or nil end)
	local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("LEFT", f.never, "RIGHT", 2, 0)
	label:SetText(L["Do not show this again after updates"])
	f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.ok:SetSize(110, 22)
	f.ok:SetPoint("BOTTOMRIGHT", -18, 16)
	f.ok:SetText(L["Got it"])
	f.ok:SetScript("OnClick", function() f:Hide() end)
	f:SetScript("OnHide", N.Seen)
	if UISpecialFrames then table.insert(UISpecialFrames, "BFFNews") end
	if ns.Look then ns.Look.Apply(f) end
	frame = f
end

function N.Open()
	if not frame then build() end
	local lines = {}
	for _, v in ipairs(N.CHANGES) do
		lines[#lines + 1] = "|cffffd100" .. v[1] .. "|r"
		for _, c in ipairs(v[2]) do lines[#lines + 1] = "  -  " .. L[c] end
		lines[#lines + 1] = ""
	end
	frame.bffTitle:SetText(L["%s %s: what's new"]:format(ns.edition and ns.productName or "BFF", N.Version()))
	frame.text:SetText(table.concat(lines, "\n"))
	local h = frame.text.GetStringHeight and frame.text:GetStringHeight() or 0
	if not h or h < 20 then h = #lines * 18 end
	frame.body:SetHeight(h + 8)
	if frame.scroll.SetVerticalScroll then frame.scroll:SetVerticalScroll(0) end
	frame.never:SetChecked(ns.db.newsOff and true or false)
	frame:Show()
	N.Seen()
end

ns.Listen("READY", function()
	local db = ns.db
	-- a fresh install has nothing "new" to read: it gets the first-run setup instead
	if db.seenVersion == nil and db.ui.style == nil and not db.setupDone then N.Seen() return end
	if db.seenVersion == nil then db.seenVersion = "0" end -- an install from before this window existed
	if not N.Due() then
		if db.newsOff then N.Seen() end
		return
	end
	if C_Timer and C_Timer.After then C_Timer.After(6, function() if N.Due() then N.Open() end end) else N.Open() end
end)

ns.AddStrings("frFR", {
	["If the Enchanting book won't open, whisper !ench. Each slot list shows an example you can send to add an enchant, like !add boots 7 agi."] = "Si le livre d’enchantement ne s’ouvre pas, chuchotez !ench. Chaque liste propose une commande pour ajouter un enchantement, par exemple !ajouter bottes 7 agi.",
	["After each add, the reply shows your cart count, checkout command and other available slots. You can pick the next slot without scrolling back."] = "Après chaque ajout, la réponse indique le nombre d’enchantements dans le panier, la commande de validation et les autres pièces disponibles. Choisissez la suivante sans remonter la discussion.",
	["Whisper !ench to switch slots before adding anything or to keep browsing after !cart. Both !add chest 4 stats and !add chest 4 all stats now work."] = "Tapez !ench pour changer de pièce avant un ajout ou reprendre la recherche après !panier. Les commandes anglaises !add chest 4 stats et !add chest 4 all stats fonctionnent toutes les deux.",
	["BFF reads portal and enchant requests faster and sends invitations sooner. Your existing invitation rules still apply."] = "BFF analyse plus vite les demandes de portail et d’enchantement et envoie les invitations plus tôt. Vos règles d’invitation restent les mêmes.",
	["With signatures enabled, enchant messages now say Enchanter's BFF and portal messages say Mage's BFF. Each customer still sees at most one signature per day."] = "Si les signatures sont activées, les messages d’enchantement indiquent désormais Enchanter's BFF et ceux de portail, Mage's BFF. Chaque client voit toujours au maximum une signature par jour.",
	["Type /bfftime start to measure how long BFF takes to send an invite after reading public chat. Type /bfftime to see the results, including FPS and network latency when available."] = "Tapez /bfftime start pour mesurer le délai entre la lecture d’un message public et l’envoi de l’invitation par BFF. Tapez /bfftime pour afficher les résultats, dont les images par seconde et la latence réseau si disponibles.",
	["Use /bfftime stop to pause or /bfftime reset to clear the results. The timer keeps only numbers and clears them on reload."] = "Tapez /bfftime stop pour suspendre la mesure ou /bfftime reset pour effacer les résultats. Le chronomètre ne conserve que des chiffres et les efface au rechargement de l’interface.",
	["BFF finds matching recipes faster and sends invitations sooner. Your existing invitation rules still apply."] = "BFF trouve plus vite les recettes demandées et envoie les invitations plus tôt. Vos règles d’invitation restent les mêmes.",
	["Type /bffenchtime start to measure how long BFF takes to send an invite after reading public chat. Type /bffenchtime to see the results, including FPS and network latency when available."] = "Tapez /bffenchtime start pour mesurer le délai entre la lecture d’un message public et l’envoi de l’invitation par BFF. Tapez /bffenchtime pour afficher les résultats, dont les images par seconde et la latence réseau si disponibles.",
	["Use /bffenchtime stop to pause or /bffenchtime reset to clear the results. The timer keeps only numbers and clears them on reload."] = "Tapez /bffenchtime stop pour suspendre la mesure ou /bffenchtime reset pour effacer les résultats. Le chronomètre ne conserve que des chiffres et les efface au rechargement de l’interface.",
	["Open Market > Material deals or type /bff mats to find Trade buyers for spare materials and sellers for shortages, even with your shop closed."] = "Ouvrez Marché > Offres de composants ou tapez /bff mats pour trouver des acheteurs pour vos surplus et des vendeurs pour vos manques, même boutique fermée.",
	["Set stock targets, include your enchanting shopping list and keep customer materials aside. Enable local alerts or filter for prices better than Auctionator's last scan."] = "Fixez un stock souhaité en tenant compte de votre liste d’achats d’enchantement et des composants des clients. Activez les alertes locales ou filtrez les prix plus intéressants que le dernier relevé Auctionator.",
	["Matches stay local for 15 minutes. Whisper opens a conversation for you to type. The assistant never posts, invites or trades."] = "Les offres restent locales pendant 15 minutes. Chuchoter ouvre une discussion à remplir. L’assistant n’envoie ni annonce, ni invitation, ni échange.",
	["BFF recognizes more spellings of Fiery Weapon and short chest enchant requests like +4 stats."] = "BFF reconnaît davantage de variantes d’Arme flamboyante et les demandes courtes comme +4 caractéristiques sur le torse.",
	["BFF recognizes more Darnassus portal requests, mixed English and French lockbox requests and Azerothium Legplates crafts. It filters out more portal ads and market chatter."] = "BFF reconnaît mieux les demandes de portail vers Darnassus, les demandes d’ouverture de coffres mêlant français et anglais et les commandes de Cuissards en azerothium. BFF écarte davantage d’annonces de portails et de discussions sur le marché.",
	["If customers must bring materials, BFF skips public offers to buy the finished item alone. Shops that supply the item still see those buyers."] = "Si le client doit fournir les composants, BFF ignore les demandes publiques d’achat du seul objet fini. Les boutiques qui fournissent l’objet voient toujours ces acheteurs.",
	["Optional audit mode. /bff audit stream turns on WoW's local chat log, including private messages. Use /bff audit off to stop logging started by BFF."] = "Mode facultatif. /bff audit stream active le journal local de WoW, y compris les messages privés. /bff audit off arrête l’enregistrement lancé par BFF.",
	["Use /bff audit for live public message counts by channel. BFF reports the total every 500 messages and keeps only counters while streaming."] = "Tapez /bff audit pour voir le nombre de messages publics par canal. BFF affiche le total tous les 500 messages et ne garde que les compteurs dans ce mode.",
	["A separate local collector can archive public messages and check them for requests. The usual /bff audit on sample still works on its own."] = "Un outil local séparé peut archiver les messages publics et y rechercher les demandes. La commande habituelle /bff audit on fonctionne toujours seule.",
	["BFF recognizes short enchant requests like 'LF +5 agi necklace' and 'LF boots +7 stam' when the slot and bonus match a recipe."] = "BFF reconnaît les demandes courtes comme « cherche +5 agi collier » et « cherche bottes +7 endu » quand l’emplacement et le bonus correspondent à une formule.",
	["BFF ignores more free offers, Arcanum purchases and requests to disenchant items."] = "BFF ignore davantage d’offres gratuites, d’achats d’arcanums et de demandes de désenchantement.",
	["BFF recognizes more portal and lockbox requests, including buyers who offer a tip for opening a box."] = "BFF reconnaît davantage de demandes de portail ou de crochetage, y compris celles des clients qui proposent un pourboire pour ouvrir un coffre.",
	["Crafters can spot requests for 'alchy' and 'LHH' (Lionheart Helm). BFF filters out more buff requests and profession chatter."] = "Les artisans repèrent les demandes avec « alchy » (alchimiste) et « LHH » (Heaume Cœur-de-lion). BFF filtre davantage de demandes d’améliorations et de discussions sur les métiers.",
	["Whisper !ench for a shorter menu. Enchant replies link the materials and explain how to add enchants and review the cart."] = "Chuchotez !ench pour un menu plus court. Les réponses affichent les liens des composants et expliquent comment ajouter des enchantements et consulter le panier.",
	["Use /bff audit on to review up to 5,000 public chat messages, including requests that BFF missed."] = "Tapez /bff audit on pour examiner jusqu'à 5 000 messages publics, y compris les demandes manquées par BFF.",
	["Share a community and refer customers across Mage's BFF and Enchanter's BFF."] = "Partagez une communauté et envoyez des clients entre Mage's BFF et Enchanter's BFF.",
	["Sharing your Enchanting book from a conversation window or with 'BFF: send my book' now starts with 'Whisper !ench to browse or click [book]' when whisper browsing is on. A very long book link goes on its own line right after."] = "Quand vous partagez votre livre d'Enchantement depuis une fenêtre de discussion ou avec « BFF : envoyer mon livre », le message commence par « Chuchotez !ench pour parcourir le livre ou cliquez sur [livre] » si la recherche par chuchotement est activée. Un lien de livre très long part sur sa propre ligne juste après.",
	["Adverts from other enchanters such as 'Free [Enchanting] tips what you want' are no longer read as requests. A buyer asking for a free enchant or offering a tip still is."] = "Les annonces d'autres enchanteurs comme « Free [Enchanting] tips what you want » ne sont plus lues comme des demandes. Un acheteur qui demande un enchantement gratuit ou propose un pourboire l'est toujours.",
	["No sound for a request the addon already answered for you, with a 'sorry, can't do' or the closest enchant you have. A request that needs you still chimes, also when that automatic reply is switched off."] = "Plus de son pour une demande à laquelle l'addon a déjà répondu à votre place, par un « désolé, je ne peux pas » ou l'enchantement le plus proche que vous avez. Une demande qui a besoin de vous sonne toujours, même quand cette réponse automatique est désactivée.",
	["Chat and book searches understand 'agy' for Agility and 'clok' for cloak. A request for several Agility enchants now keeps each bonus with its piece of gear."] = "La discussion et les recherches dans le livre reconnaissent « agy » pour agilité et « clok » pour cape. Chaque bonus reste associé à la bonne pièce dans une demande de plusieurs enchantements d'agilité.",
	["!ench sends two whispers explaining how to browse and build a cart. Try !chest int 8 followed by !add, then !add fiery 2 for two casts. Use !cart for the enchants and !mats for the combined materials."] = "!ench envoie deux chuchotements pour expliquer la recherche et le panier. Essayez !plastron intel 8, puis !ajouter et !ajouter arme flamboyante 2 pour deux exemplaires. Tapez !panier pour voir les enchantements et !compos pour le total des composants.",
	["!checkout puts the whole cart on one order and uses your usual invite settings. Browsing and editing the cart never invite anyone."] = "!commander regroupe le panier en une commande et respecte vos réglages d'invitation. La recherche et les changements du panier ne déclenchent aucune invitation.",
	["Shopper's BFF 0.3.0 keeps the book open while buyers add enchants. They can change quantities, check out and keep one shopping list for the entire order."] = "Shopper's BFF 0.3.0 laisse le livre ouvert pendant les ajouts au panier. Les clients peuvent modifier les quantités, passer commande et garder une liste de courses pour toute la commande.",
	["Whisper browsing with !ench is now on by default when you sell enchants. Turn it off under Enchanting > Prices and options > 'Let customers browse with !ench'. If you already turned it off, it stays off."] = "La recherche par !ench est désormais activée par défaut quand vous vendez des enchantements. Pour la désactiver, décochez « Parcourir mes enchants avec !ench » dans Enchantement > Prix et options. Si vous l'avez déjà désactivée, elle le reste.",
	["Customers can browse your enchants by whisper: !ench lists your slots, !boots or !agi narrows it down, !boots agi 7 gives the recipe and its materials, !popular your five most asked. A search never places an order and never counts as a request."] = "Vos clients peuvent parcourir vos enchantements par chuchotement : !ench liste vos pièces, !bottes ou !agi resserre la recherche, !bottes agi 7 donne la recette et ses compos, !populaire vos cinq plus demandés. Une recherche ne crée jamais de commande et ne compte jamais comme une demande.",
	["Try it on yourself first: 'Preview whisper replies' and 'Preview all slots' under Enchanting > Prices and options, or /bff enchtest. Nothing is sent."] = "Essayez d'abord sur vous-même : « Tester les réponses privées » et « Toutes les pièces » dans Enchantement > Prix et options, ou /bff enchtest. Rien n'est envoyé.",
	["The book icon in a conversation window: a right-click sends one section of your book (Bracers, Chest, ...) as recipe links; a left-click still sends the whole book. Works for every profession. Open each profession window once after updating so its sections are saved."] = "L'icône du livre dans une fenêtre de discussion : un clic droit envoie une rubrique de votre livre (Brassards, Plastron...) en liens de recettes ; un clic gauche envoie toujours le livre entier. Pour tous les métiers. Ouvrez une fois chaque fenêtre de métier après la mise à jour pour enregistrer ses rubriques.",
	["Customers who run Shopper's BFF 0.2.0 get a searchable copy of your book, with prices and materials, when you send your Enchanting book or they whisper !ench."] = "Les clients qui utilisent Shopper's BFF 0.2.0 reçoivent une copie de votre livre où chercher, avec les prix et les compos, quand vous envoyez votre livre d'Enchantement ou qu'ils vous chuchotent !ench.",
	["The X of a conversation window now closes it during combat too. The order stays on your list."] = "Le X d'une fenêtre de discussion la ferme aussi en combat. La commande reste sur votre liste.",
	["Fixed: with 'Quote both ways: their materials, or mine', the 'my mats' price is the one the order will really cost (customer discounts included), and a customer who takes 'your mats, tips welcome' is no longer charged your materials fee."] = "Corrigé : avec « Donner les deux prix », le prix « mes compos » est celui que la commande coûtera vraiment (remises client comprises), et un client qui choisit « vos compos, pourboire bienvenu » ne paie plus votre supplément pour les compos.",
	["Faster again: from a line in chat to the invitation now takes about a third of the time it took, and a line of ordinary city chat a fifth. The word lists are indexed, so a line is looked up word by word and no longer searched once per word the addon knows. Nothing is read differently: tens of thousands of lines were read both ways, with the same answer every time."] = "Encore plus rapide : d'une ligne de discussion à l'invitation, il faut environ un tiers du temps d'avant, et un cinquième pour une ligne ordinaire du canal de la ville. Les listes de mots sont indexées : une ligne est lue mot par mot, et non plus cherchée une fois par mot que l'addon connaît. Rien n'est lu autrement : des dizaines de milliers de lignes ont été lues des deux façons, avec la même réponse à chaque fois.",
	["An enchant written the way the game names it ('Enchant Cloak - Agility') is that very recipe. With only Lesser Agility in your book the customer is told so and offered that one; before, the weaker one was taken without a word."] = "Un enchantement écrit comme le jeu le nomme (« Enchant Cloak - Agility ») est cette recette-là. Si votre livre n'a que la version inférieure, le client en est informé et elle lui est proposée ; avant, la plus faible était prise sans un mot.",
	["The small conversation window has the icons of the large one, beside Dismiss: send your enchanting book, send the materials of their order."] = "La petite fenêtre de discussion a les icônes de la grande, à côté d'Écarter : envoyer votre livre d'enchantement, envoyer les compos de sa commande.",
	["New icon in conversation windows, small and large: what is still missing of their order goes to the auction house (Auctionator) in one click."] = "Nouvelle icône dans les fenêtres de discussion, petites et grandes : ce qui manque encore à sa commande part à l'hôtel des ventes (Auctionator) en un clic.",
	["The shopping list saved in Auctionator for a customer is removed when you close their conversation, dismiss them or finish their order."] = "La liste d'achats enregistrée dans Auctionator pour un client est retirée quand vous fermez sa discussion, l'écartez ou terminez sa commande.",
	["Choose the sound of a new request: Settings > General, twenty of the game's sounds, heard as you pick. 'No sound' is there too."] = "Choisissez le son d'une nouvelle demande : Réglages > Général, vingt sons du jeu, entendus dès que vous les choisissez. « Aucun son » y est aussi.",
	["If you teleport to customers in other cities (Community tab): someone of your group who is elsewhere makes 'Go to Ironforge' your first step. For a mage who knows the teleport, the click casts it."] = "Si vous vous téléportez chez les clients d'autres villes (onglet Communauté) : un membre du groupe qui est ailleurs fait de « Aller à Forgefer » votre première étape. Pour un mage qui connaît la téléportation, le clic la lance.",
	["A request in General, said or yelled beside you is from your city: nothing is asked of the game about where they are."] = "Une demande dans Général, dite ou criée près de vous vient de votre ville : rien n'est demandé au jeu sur l'endroit où se trouve le client.",
	["Fixed: 'inf' and 'lsr' are read as Inferior and Lesser. 'LF enchanter inf stam chest' used to be offered the strongest stamina enchant you have."] = "Corrigé : « inf » et « lsr » sont lus comme Inferior et Lesser (« inf » dans une phrase en français : inférieur). « LF enchanter inf stam chest » se voyait proposer votre enchantement d'endurance le plus fort.",
	["Whispers asking a price, like 'how much for +3 stats chest', are read as a request for that enchant, with or without a question mark."] = "Les chuchotements qui demandent un prix, comme « how much for +3 stats chest » ou « combien pour agi sur les bottes », sont lus comme une demande pour cet enchantement, avec ou sans point d'interrogation.",
	["More spellings are understood: crusade, crusdaer, firy, feiry, fairy, life stealing, and '4' for 'for' ('what mats 4 inf stam chest'). 'WTB boots of agility' is an item and no longer counts as an enchant order."] = "Plus de graphies comprises : crusade, crusdaer, firy, feiry, fairy, life stealing, et « 4 » pour « for » (« what mats 4 inf stam chest »). « WTB boots of agility » est un objet et ne compte plus comme une commande d'enchantement.",
	["Conversation windows now start with the message the request was taken from: what the customer asked in Trade, General, /say or /yell shows among their lines, marked with where it was heard, e.g. (Trade), once they are yours. The same words are shown once, and it never counts as a new message."] = "Les fenêtres de discussion commencent maintenant par le message d'où vient la demande : ce que le client a demandé dans Commerce, Général, /dire ou /crier s'affiche parmi ses lignes, marqué de l'endroit où il a été entendu, par ex. (Commerce), dès qu'il est à vous. Les mêmes mots ne s'affichent qu'une fois, et cela ne compte jamais comme un nouveau message.",
	["Faster: the addon reads a chat line and sends the invitation in about 40% less time than before (0.06 to 0.14 ms for a typical request, measured outside the game), with the very same answers. It also asks the game far less often which city you are in."] = "Plus rapide : l'addon lit une ligne de discussion et envoie l'invitation en environ 40 % de temps en moins (0,06 à 0,14 ms pour une demande courante, mesuré hors du jeu), avec exactement les mêmes réponses. Il demande aussi bien moins souvent au jeu dans quelle ville vous êtes.",
	["Market panel: a new line, 'Invites, last 7 days', says how many invitations were sent, how many joined, how many were already in a group and how many declined."] = "Panneau du marché : une nouvelle ligne, « Invitations, 7 derniers jours », dit combien d'invitations sont parties, combien ont été acceptées, combien de joueurs étaient déjà dans un groupe et combien ont refusé.",
	["Log (/bff log): times to the millisecond, a line when someone you invited is already in a group, and a Copy button that puts the lines in a box to copy with Ctrl+C."] = "Journal (/bff log) : l'heure à la milliseconde, une ligne quand un joueur invité est déjà dans un groupe, et un bouton Copier qui met les lignes dans une zone de texte à copier avec Ctrl+C.",
	["A raid icon you set on a customer comes off by itself after a minute, with your next press of the one-key bar or of a next-step button that is not a cast. The game takes an icon off only on a press of yours."] = "Une icône de raid placée sur un client s'enlève d'elle-même après une minute, avec votre prochaine pression sur la barre à une touche ou sur un bouton d'étape suivante qui n'est pas un sort. Le jeu ne retire une icône que sur une action de votre part.",
	["Fixed: the mark button in conversation windows showed the game's 'blocked action' message instead of setting the raid icon. It now works. With 'Mark the customer when I open the trade' on, the icon goes on with the next-step button of their window or your one-key press, when that step is opening the trade."] = "Corrigé : le bouton de marque des fenêtres de conversation affichait le message « action bloquée » du jeu au lieu de placer l'icône de raid. Il fonctionne maintenant. Avec « Marquer le client quand j'ouvre l'échange », l'icône se place avec le bouton de l'étape suivante de sa fenêtre ou votre touche unique, quand cette étape est d'ouvrir l'échange.",
	["Fixed: after updating while the game was running, a /reload left the conversation windows with errors until the game was restarted. They now work, without the mark button, until the next restart."] = "Corrigé : après une mise à jour pendant que le jeu tournait, un /reload laissait les fenêtres de conversation en erreur jusqu'au redémarrage du jeu. Elles fonctionnent maintenant, sans le bouton de marque, jusqu'au prochain redémarrage.",
	["Market panel: what is asked most now comes in two lists, what you have (green) and what you don't have (red). Worth a look before you buy a formula."] = "Panneau du marché : le plus demandé vient maintenant en deux listes, ce que vous avez (vert) et ce que vous n'avez pas (rouge). À regarder avant d'acheter une formule.",
	["Market panel, when to open: a grid of the seven days by 24 hours, each day shaded against its own busiest hour. Click a day and the bars show that day alone."] = "Panneau du marché, quand ouvrir : une grille des sept jours sur 24 heures, chaque jour nuancé par rapport à sa propre heure la plus chargée. Cliquez sur un jour et les barres montrent ce jour seul.",
	["A raid icon on your customer: a new icon button in every conversation window, small and large, marks someone of your group so you find them in a crowd. Settings > Automation > 'Mark the customer when I open the trade' puts it on with the press that opens the trade. The game allows it only on a press of yours."] = "Une icône de raid sur votre client : un nouveau bouton icône dans chaque fenêtre de conversation, petite et grande, marque une personne de votre groupe pour la retrouver dans la foule. Réglages > Automatisation > « Marquer le client quand j'ouvre l'échange » la place avec la pression qui ouvre l'échange. Le jeu ne le permet que sur une action de votre part.",
	["The Market counts more: requests for a service you switched off are counted, and what other sellers with the addon hear in other cities is kept apart, shown as thin blue lines, never added to your own numbers."] = "Le marché compte davantage : les demandes pour un service que vous avez désactivé sont comptées, et ce que les autres vendeurs équipés de l'addon entendent dans les autres villes est gardé à part, affiché en fines lignes bleues, jamais ajouté à vos propres chiffres.",
	["Fixed: the Market panel opened behind the main window, and portals were listed in it as 'an enchant'."] = "Corrigé : le panneau du marché s'ouvrait derrière la fenêtre principale, et les portails y étaient listés comme « un enchantement ».",
	["A whisper such as 'yooo i would like fiery weapon and movement speed on boots (8%) got mats' was left unanswered. 'Would like' and 'I'd like' now ask, a drawn-out greeting ('yooo', 'heyyy') is a greeting, and an enchant by its name with a second one on its piece is an order."] = "Un chuchotement comme « yooo i would like fiery weapon and movement speed on boots (8%) got mats » restait sans réponse. « Would like », « I'd like » et « j'aimerais » sont des demandes, une salutation étirée (« yooo », « heyyy ») est une salutation, et un enchantement par son nom avec un second sur sa pièce est une commande.",
	["When a customer names a number you don't have next to something you do, the invitation says so: 'I can do the weapon Crusader, not the bracer +7 strength (I have bracer +9 strength)'."] = "Quand un client donne un nombre que vous n'avez pas à côté d'une chose que vous avez, l'invitation le dit : « je peux faire arme Croisé, pas brassards +7 force (j'ai brassards +9 force) ».",
	["\"Can I get 2 fiery\" is two Fiery Weapons, not a Fiery Weapon +2: a number before an enchant that has no number is how many they want."] = "« Can I get 2 fiery » veut dire deux Arme flamboyante, pas une Arme flamboyante +2 : un nombre devant un enchantement sans nombre est une quantité.",
	["Your recipe book is read more carefully: a recipe is yours only when the game says you learned it, and nothing is read while another addon or a linked book is changing what the profession window shows. Enchants that got into your book by mistake are taken out the next time you open your Enchanting window."] = "Votre livre de recettes est lu avec plus de soin : une recette n'est la vôtre que si le jeu dit que vous l'avez apprise, et rien n'est lu pendant qu'un autre addon ou un livre lié change ce que montre la fenêtre de métier. Les enchantements entrés par erreur dans votre livre en sont retirés à la prochaine ouverture de votre fenêtre d'Enchantement.",
	["Right-click a player's name or portrait: 'BFF: open chat' opens their conversation window."] = "Clic droit sur le nom ou le portrait d'un joueur : « BFF : ouvrir la discussion » ouvre sa fenêtre de conversation.",
	["'Resistance cloak' is the all-resistances enchant, no longer answered with a fire resistance one. Another mage's 'I can port you to SW' and talk such as 'what enchant is best, crusader or fiery?' are not orders."] = "« Resistance cloak » est l'enchantement toutes résistances, et non plus une résistance au feu. « I can port you to SW » d'un autre mage et une discussion comme « what enchant is best, crusader or fiery? » ne sont pas des commandes.",
	["One thing a customer clearly asks for, and you have, is enough to invite them, whatever else in the message is a guess. 'Can you do 8 stam on chest and stam on boots?' was listed and left alone."] = "Une seule chose que le client demande clairement, et que vous avez, suffit pour l'inviter, même si le reste du message est deviné. « Can you do 8 stam on chest and stam on boots? » était listé et laissé de côté.",
	["A piece and a stat without a number ('stam on boots') is an order for the strongest you have, and the invitation links it. 'Stam to chest and boots' is two orders."] = "Une pièce et une caractéristique sans nombre (« stam on boots ») est une commande pour le plus fort que vous avez, et l'invitation contient son lien. « Stam to chest and boots », ce sont deux commandes.",
	["New setting for when only a guess fits (they want +6 stats on chest, you have +4): ask them whether that is the one, invite and ask, or do nothing. Settings > What I sell. A yes gets them invited."] = "Nouveau réglage quand il n'y a qu'une supposition (ils veulent +6 stats sur le torse, vous avez +4) : demander si c'est bien celui-là, inviter et demander, ou ne rien faire. Réglages > Ce que je vends. Un oui et ils sont invités.",
	["Fixed: somebody who declined your invitation, was in another group, or let it run out, and then whispered you again, was not invited again."] = "Corrigé : quelqu'un qui avait refusé votre invitation, était dans un autre groupe ou l'avait laissée expirer, puis vous chuchotait de nouveau, n'était pas réinvité.",
	["While you are away (AFK) their window says so. When you are back, whoever whispered you in the last three minutes is dealt with."] = "Pendant que vous êtes absent (ABS), sa fenêtre le dit. À votre retour, ceux qui vous ont chuchoté dans les trois dernières minutes sont pris en charge.",
	["The website has the whole guide as one text for AI assistants: give yours the address wow-bff.com and ask it anything about the addon."] = "Le site contient le guide complet en un seul texte pour les assistants IA : donnez au vôtre l'adresse wow-bff.com et posez-lui toutes vos questions sur l'addon.",
	["Faster: the invitation goes out before anything else the addon does with a request."] = "Plus rapide : l'invitation part avant tout le reste.",
	["New conversation windows: small ones in one block, green for customers in your group and purple for the others, with the next step, Open trade, their order and Dismiss. The button in the corner makes one large; there a small list picks whisper or party chat. Sizes and order are in Settings > Look."] = "Nouvelles fenêtres de discussion : petites, en un seul bloc, vertes pour les clients de votre groupe et violettes pour les autres, avec l'étape suivante, Échanger, la commande et Écarter. Le bouton dans le coin en agrandit une ; une petite liste y choisit chuchotement ou groupe. Tailles et ordre dans Réglages > Apparence.",
	["New: a Materials tab in those windows. What the customer brings, what has arrived, what is missing, auction prices, and a search through Auctionator. Customers can whisper 'link mats' to get the list."] = "Nouveau : un onglet Composants dans ces fenêtres. Ce que le client apporte, ce qui est arrivé, ce qui manque, les prix de l'hôtel des ventes et une recherche avec Auctionator. Un client peut chuchoter « liste compos » pour recevoir la liste.",
	["New: a customer who is in another city is listed, not invited, and your click on Invite looks them up with /who. 'Invite anyway' is in Settings > Automation."] = "Nouveau : un client dans une autre ville est listé, pas invité, et votre clic sur Inviter le cherche avec /who. « Inviter quand même » se trouve dans Réglages > Automatisation.",
	["Whispers are read far better: an enchant by its own name, without the piece and misspelt ('can you do supewrior impact?'), 'yo fiery, im at if', dex for agility, back for the cloak, wrist for the bracers. When several pieces can have it, the customer is asked which one."] = "Les chuchotements sont bien mieux lus : un enchantement par son seul nom, sans la pièce et mal orthographié (« can you do supewrior impact? »), « yo fiery, im at if », dex pour l'agilité, back pour la cape, wrist pour les brassards. Quand plusieurs pièces peuvent l'avoir, la question est posée au client.",
	["A customer who names an enchant you don't have, after you asked which one they need, now gets an answer with the closest one you have."] = "Un client qui nomme un enchantement que vous n'avez pas, après la question « lequel ? », reçoit maintenant une réponse avec le plus proche que vous ayez.",
	["Names of items are no requests: Fiery War Axe, Crusader's Chain Helm, Globe of Water. Neither is what another seller's BFF says to you."] = "Les noms d'objets ne sont pas des demandes : Fiery War Axe, Crusader's Chain Helm, Globe of Water. Ni ce que le BFF d'un autre vendeur vous dit.",
	["Materials for something they did not order: the addon finds the recipe that takes exactly those, or asks what they are for."] = "Des composants pour une chose non commandée : l'addon trouve la recette qui prend exactement ceux-là, ou demande à quoi ils servent.",
	["Somebody who left your group is left alone for five minutes, unless they whisper you or ask for something else. Not the group leader? The leader is asked to invite your customers. Both are in Settings > Automation."] = "Quelqu'un qui a quitté votre groupe est laissé tranquille cinq minutes, sauf s'il vous chuchote ou demande autre chose. Pas chef de groupe ? Il est demandé au chef d'inviter vos clients. Les deux se règlent dans Réglages > Automatisation.",
	["The first whisper to a customer ends with '(via Mage's BFF addon)', once a day per customer, also with your own texts. One tick switches it off: Settings > Automation > Name the addon once a day per customer."] = "Le premier chuchotement à un client finit par « (via l'addon Mage's BFF) », une fois par jour et par client, aussi avec vos propres textes. Une case le désactive : Réglages > Automatisation > Nommer l'addon une fois par jour et par client.",
	["Of the trade warnings only one is left: a customer who lowers the money they offer. Fixed: the game's 'BFF has been blocked' window."] = "Des avertissements d'échange, il n'en reste qu'un : un client qui baisse l'argent proposé. Corrigé : la fenêtre du jeu « BFF a été bloqué ».",
	["A city after \"at\" or \"near\" is where the customer is, not a portal they want: \"can I get fiery? I am at SW\" asks for the enchant only."] = "Une ville après « at » ou « near » est l'endroit où se trouve le client, pas un portail qu'il veut : « can I get fiery? I am at SW » ne demande que l'enchantement.",
	["A mage can say they teleport to customers in other cities (Community tab, Options): other sellers see 'teleports' by their name, and how many members of a community do."] = "Un mage peut dire qu'il se téléporte vers les clients des autres villes (onglet Entraide, Options) : les autres vendeurs voient « se téléporte » à côté de son nom, et combien de membres d'une communauté le font.",
	["New: the Community tab (it replaces the referrals view of Earnings). Sellers with BFF form communities: customers one of you cannot serve go to the others first. Up to three per character, in your order. Members, what you cover together, who helped most, activity, invitations, and thanks sent by themselves when a customer someone sent you pays."] = "Nouveau : l'onglet Entraide (il remplace la vue des recommandations des Recettes). Les vendeurs avec BFF forment des communautés : les clients que l'un ne peut pas servir vont d'abord aux autres. Jusqu'à trois par personnage, dans votre ordre. Les membres, ce que vous couvrez ensemble, les plus serviables, l'activité, les invitations, et des remerciements envoyés tout seuls quand un client qu'on vous a envoyé paie.",
	["A list of communities to join, under Communities in that tab. A community is listed unless you keep it off (Options): only its name goes out, for others to find it."] = "Une liste des communautés à rejoindre, sous Communautés dans cet onglet. Une communauté y figure sauf si vous l'en retirez (Options) : seul son nom passe, pour que d'autres la trouvent.",
	["Professions work like Enchanting: what the customer brings and what is still missing, Ask for mats, the scam guard, the materials and book icons of a conversation window, recipe links, and the closest recipe you have when they ask for one you don't."] = "Les métiers fonctionnent comme l'Enchantement : ce que le client apporte et ce qui manque encore, Demander les compos, la protection contre les arnaques, les icônes compos et livre d'une fenêtre de discussion, les liens de recette, et la recette la plus proche que vous avez quand on vous en demande une que vous n'avez pas.",
	["Craft requests are read better: long ones, 'legs' or 'gloves' for the piece, 'devilsaur legs and gloves' as two, 'je fournis les compos'; a crafter's own advert is not a request."] = "Les demandes d'artisanat sont mieux lues : les longues, « legs » ou « gloves » pour la pièce, « devilsaur legs and gloves » comme deux demandes, « je fournis les compos » ; l'annonce d'un artisan n'est pas une demande.",
	["Materials for more than they ordered (two sets for one Fiery Weapon, ten potions' worth for five) put more on the order: the enchant again, or more makes. A line in your chat says so; remove it in their window if it was a tip."] = "Des composants pour plus que commandé (deux jeux pour une Arme flamboyante, de quoi faire dix potions pour cinq) ajoutent à la commande : l'enchantement une fois de plus, ou plus de fabrications. Une ligne dans votre chat le dit ; retirez-le dans sa fenêtre si c'était un pourboire.",
	["A whisper like 'superior stam chest' or 'can i get superior stam for chest, advanced mining for gloves?' is an order, without the word enchant."] = "Un chuchotement comme « superior stam chest » ou « can i get superior stam for chest, advanced mining for gloves? » est une commande, sans le mot enchant.",
	["A customer you took who is in another group, or whose invitation ran out, gets Invite back on their Desk row and in their window (marked 'In another group'). Inviting again whispers nothing."] = "Un client pris qui est dans un autre groupe, ou dont l'invitation a expiré, retrouve Inviter sur sa ligne du Comptoir et dans sa fenêtre (marqué « Dans un autre groupe »). Le réinviter ne chuchote rien.",
	["Fixed: with more than one customer in your group, only the first to pay got 'thank you!' (the same went for the price line when two joined close together). Each customer now gets their own line, with their name in front when another customer is in the group: 'Anna: thank you!'."] = "Corrigé : avec plus d'un client dans votre groupe, seul le premier à payer recevait « merci ! » (de même pour la ligne du prix quand deux arrivaient presque ensemble). Chaque client a maintenant sa propre ligne, avec son nom devant quand un autre client est dans le groupe : « Anna: merci ! ».",
	["Conversation windows show your party lines: a line said for one customer, or that names them, goes to them only; your answer goes to the one who just spoke; anything else shows in everyone's window in grey, marked (to the group). Someone who is not in your group never gets them. Their lines and yours are now easy to tell apart: gold on the left, blue on the right."] = "Les fenêtres de conversation montrent vos lignes de groupe : une ligne dite pour un client, ou qui le nomme, ne va qu'à lui ; votre réponse va à celui qui vient de parler ; le reste s'affiche dans la fenêtre de chacun, en gris, marqué (à tout le groupe). Quelqu'un qui n'est pas dans votre groupe ne les reçoit jamais. Ses lignes et les vôtres se distinguent maintenant d'un coup d'œil : doré à gauche, bleu à droite.",
	["Fixed: 'too few materials from ...' after an enchant, when they had already given you the materials in an earlier trade."] = "Corrigé : « trop peu de composants de ... » après un enchantement, alors que le client vous avait déjà remis les composants dans un échange précédent.",
	["A speech-bubble icon on each enchant of a conversation window sends that enchant's recipe link to the customer."] = "Une icône de bulle sur chaque enchantement d'une fenêtre de conversation envoie au client le lien de la recette.",
	["Not the group leader? Clicking Invite asks the leader to invite them."] = "Vous n'êtes pas chef de groupe ? Cliquer sur Inviter demande au chef de l'inviter.",
	["Materials are written the short way: '2x[Strange Dust] 1x[Lesser Magic Essence]'."] = "Les composants s'écrivent en court : « 2x[Poussière étrange] 1x[Essence magique inférieure] ».",
	["Earnings opens on the business analysis. Gains are green and losses red, as in any profit and loss report."] = "Recettes s'ouvre sur l'analyse de l'activité. Les gains sont en vert et les pertes en rouge, comme dans tout compte de résultat.",
	["Fixed: Open trade no longer pushes Remove out of the conversation window."] = "Corrigé : Échanger ne pousse plus Retirer hors de la fenêtre de conversation.",
	["Another crafter's 'LFW [Tailoring] [Enchanting] ...' is never read as a request, even whispered to you: what it lists is what they sell. 'LFW', 'looking for work', 'looking for customers' and 'cherche du travail' set the whole message aside, for every service."] = "Le « LFW [Couture] [Enchantement] ... » d'un autre artisan n'est jamais lu comme une demande, même chuchoté : ce qu'il liste, c'est ce qu'il vend. « LFW », « looking for work », « looking for customers » et « cherche du travail » écartent tout le message, pour chaque service.",
	["Important fix: a request that names no piece is no longer matched to the one enchant of yours with that stat. 'Any spell power enchants?' was taken as your necklace +6 and invited for, even when they then said '+65 on 2H'. A stat that several pieces carry is now only a guess, a guess is never invited for on its own, and a later message that names the piece replaces it."] = "Correctif important : une demande qui ne nomme aucune pièce n'est plus associée au seul enchantement que vous avez avec cette caractéristique. « Any spell power enchants? » était pris pour votre collier +6 et invité, même quand ils précisaient ensuite « +65 sur 2M ». Une caractéristique présente sur plusieurs pièces n'est plus qu'une supposition, une supposition n'est jamais invitée d'elle-même, et un message suivant qui nomme la pièce la remplace.",
	["Enchant links in a whisper are always read as exact, however long the links make the message. The one answer names every enchant you don't have and offers the closest you have; a yes makes it their order."] = "Les liens d'enchantement dans un chuchotement sont toujours lus comme exacts, quelle que soit la longueur qu'ils donnent au message. L'unique réponse nomme chaque enchantement que vous n'avez pas et propose le plus proche que vous avez ; un oui en fait leur commande.",
	["A whisper asking 'do you have ...' or 'u got ...' is a request: 'do you have +65 sp' is Spellblasting (+65 spell power, two-hander). A number no enchant has gets a plain 'can't do'."] = "Un chuchotement qui demande « do you have ... », « u got ... » ou « tu as ... » est une demande : « do you have +65 sp » est Explosion de sort (+65 puissance des sorts, arme à deux mains). Un nombre qu'aucun enchantement n'a reçoit un simple « je ne peux pas ».",
	["'I'm in SW' is where they are, not a portal they want."] = "« I'm in SW » est l'endroit où ils sont, pas un portail qu'ils veulent.",
	["Read better: '+15 frost damage' is Winter's Might, 'mana per 5s' is mana regeneration, French 'hâte mineure' is haste; 'yes', 'yess' and 'y' answer the closest-enchant offer."] = "Mieux lus : « +15 frost damage » est Puissance de l'hiver, « mana per 5s » est la régénération de mana, « hâte mineure » est la hâte ; « yes », « yess » et « y » répondent à l'offre de l'enchantement le plus proche.",
	["In a trade for an enchant: once the materials are in your bags (they came in an earlier trade, or they are yours), the button of the conversation window says 'Enchant: ...' as soon as the trade opens. It picks what they ordered for the item they put in the bottom slot (a weapon enchant for a weapon), says so when the item fits nothing they ordered, and after the cast says to accept the trade."] = "Dans un échange pour un enchantement : dès que les compos sont dans vos sacs (arrivées lors d'un échange précédent, ou les vôtres), le bouton de la fenêtre de conversation indique « Enchanter : ... » à l'ouverture de l'échange. Il choisit ce qu'ils ont commandé pour l'objet posé dans l'emplacement du bas (un enchantement d'arme pour une arme), le dit quand l'objet ne correspond à rien de leur commande, et après le sort indique d'accepter l'échange.",
	["A whisper like 'want +10 int on chest' is read as an order without the word enchant. When you do not have that enchant but have one close to it, the one answer offers it as a link with its stat: 'the closest I have is [...] (+8 int), want that one?'. A yes from them makes it their order. The text is in /bff texts."] = "Un chuchotement comme « want +10 int on chest » est lu comme une commande sans le mot enchantement. Quand vous n'avez pas cet enchantement mais un proche, l'unique réponse le propose en lien avec sa caractéristique : « le plus proche que j'ai : [...] (+8 intel), ça te va ? ». Un oui de leur part en fait leur commande. Le texte est dans /bff texts.",
	["When the addon only answers 'can't do' (an enchant you don't have, a portal you can't open), no conversation window opens. It opens when they write back."] = "Quand l'addon répond seulement « je ne peux pas » (un enchantement que vous n'avez pas, un portail que vous ne pouvez pas ouvrir), aucune fenêtre de conversation ne s'ouvre. Elle s'ouvre quand ils répondent.",
	["Important fix for enchanters: the game no longer freezes for a moment when you open your Enchanting book, link it in chat with a macro, or finish a trade. The addon used to read your whole book again each time (700 recipes with WoW Forever's); it now reads only what changed."] = "Correctif important pour les enchanteurs : le jeu ne se fige plus un instant quand vous ouvrez votre livre d'Enchantement, le liez dans le chat avec une macro ou terminez un échange. L'addon relisait tout votre livre à chaque fois (700 recettes avec celles de WoW Forever) ; il ne lit plus que ce qui a changé.",
	["Fixed: a whisper naming one of WoW Forever's own enchants without the word enchant, such as 'need Insight pls', was missed. Insight, Recovery, Revelation, Lotus Claw, Spellblasting, Dismantle, Living Stats, Law of Nature and the Grand enchants are now known by their name, like Crusader."] = "Corrigé : un chuchotement qui nommait un enchantement propre à WoW Forever sans le mot enchantement, comme « need Insight pls », passait inaperçu. Clairvoyance (Insight), Récupération, Révélation, Griffe du lotus, Explosion de sort, Démantèlement, Caractéristiques vivantes, Loi de la nature et les enchantements Grand sont maintenant reconnus par leur nom, comme Croisé.",
	["Several enchants ordered: right-click the materials icon of the conversation window to send the materials of one enchant only."] = "Plusieurs enchantements commandés : un clic droit sur l'icône des compos de la fenêtre de conversation envoie les compos d'un seul enchantement.",
	["New: sellers with the addon help each other. Someone whispers you for a thing you cannot do: a seller in your zone who can gets the request, and whispers the buyer 'Mara told me you need a portal to Darnassus'. Nothing shows in chat, nobody owes anything. Earnings > Referrals lists who passed whom. Switch: Settings > Automation > Work with other BFF sellers."] = "Nouveau : les vendeurs qui ont l'addon s'entraident. On vous chuchote une demande que vous ne pouvez pas faire : un vendeur de votre zone qui le peut reçoit la demande, et chuchote à l'acheteur « Mara m'a dit que tu cherches un portail pour Darnassus ». Rien n'apparaît dans le chat, personne ne doit rien. Recettes > Recommandations liste qui a passé qui. Interrupteur : Réglages > Automatisation > Travailler avec les autres vendeurs BFF.",
	["The Market panel shows what other sellers with the addon heard in other zones in the last hour. Only counts are shared: never prices, earnings, conversations or your customers."] = "Le panneau Marché montre ce que les autres vendeurs avec l'addon ont entendu dans les autres zones pendant la dernière heure. Seuls des nombres sont partagés : jamais les prix, les recettes, les conversations ni vos clients.",
	["Fixed: an error that stopped conversation windows from opening on a whisper or an invite (0.4.4). Update and all is well."] = "Corrigé : une erreur qui empêchait les fenêtres de conversation de s'ouvrir sur un chuchotement ou une invitation (0.4.4). Mettez à jour et tout va bien.",
	["Enchanting in the trade window: once the customer puts their item in the bottom slot, the next-action button of their conversation becomes 'Enchant: what they ordered'. Click it, then click their item. With several enchants ordered, each row can be clicked."] = "Enchanter dans la fenêtre d'échange : dès que le client place son objet dans l'emplacement du bas, le bouton d'action de sa conversation devient « Enchanter : ce qu'il a commandé ». Cliquez-le, puis cliquez son objet. Avec plusieurs enchantements commandés, chaque ligne est cliquable.",
	["A closed shop is silent: no sound and no pop-up. To be told anyway: Settings > Listening > Tell me about requests while the shop is closed."] = "Une boutique fermée reste silencieuse : ni son ni fenêtre. Pour être prévenu quand même : Réglages > Écoute > Me signaler les demandes quand la boutique est fermée.",
	["No sound or pop-up for a public request you cannot serve, such as an enchant you do not have. The pop-up now says why the addon left a request to you (you are AFK, they declined a moment ago...)."] = "Ni son ni fenêtre pour une demande publique que vous ne pouvez pas servir, comme un enchantement que vous n'avez pas. La fenêtre dit maintenant pourquoi l'addon vous laisse décider (vous êtes AFK, invitation refusée il y a un instant...).",
	["Two small icons at the end of the typing line of a conversation window, for enchanters: the book sends the link of your Enchanting book to that customer, the shard sends the materials for what they ordered (only what is still missing once part of it arrived). Party chat when they are in your group, a whisper otherwise."] = "Deux petites icônes au bout de la ligne de saisie d'une fenêtre de conversation, pour les enchanteurs : le livre envoie le lien de votre livre d'Enchantement à ce client, l'éclat envoie les compos de ce qu'il a commandé (seulement ce qui manque encore si une partie est arrivée). Dans le chat de groupe s'il est dans votre groupe, en chuchotement sinon.",
	["An order that would still give you a skill point is marked with a small orange arrow, where it used to say (skill up)."] = "Une commande qui vous donnerait encore un point de compétence est marquée d'une petite flèche orange, là où il était écrit (gain de compétence).",
	["On or off per character: each character is asked once, at its first login, whether BFF should run there. Off means it does nothing on that character. A mage you already set up stays on without being asked."] = "Activé ou désactivé par personnage : chaque personnage se voit demander une fois, à sa première connexion, si BFF doit y fonctionner. Désactivé, il ne fait rien sur ce personnage. Un mage déjà configuré reste activé sans question.",
	["The same switch is in Settings: Use BFF on this character. Switching reloads the interface. On a character where it is off, /bff brings the question back."] = "Le même réglage est dans les Réglages : Utiliser BFF sur ce personnage. Le changer recharge l'interface. Sur un personnage où il est désactivé, /bff repose la question.",
	["Fixed: with 'close the shop when I leave the city' ticked, a portal or teleport from one city to another closed the shop. Leaving now counts only when you are still outside a city a few seconds later."] = "Corrigé : avec « fermer la boutique quand je quitte la ville » coché, un portail ou une téléportation d'une ville à une autre fermait la boutique. Le départ ne compte plus que si vous êtes encore hors d'une ville quelques secondes plus tard.",
	["The customer gets the enchant as a clickable link in the invite whisper and in party chat, where it used to be plain words."] = "Le client reçoit l'enchantement sous forme de lien cliquable dans le chuchotement d'invitation et dans le chat de groupe, là où il n'y avait que des mots.",
	["The question 'which enchant do you need?' now carries the link of your Enchanting book. If you changed that text yourself, add {book} to it in /bff texts."] = "La question « quel enchantement veux-tu ? » contient maintenant le lien de votre livre d'Enchantement. Si vous avez modifié ce texte vous-même, ajoutez-y {book} dans /bff texts.",
	["Enchanting with the Enchanting book closed: the enchant buttons beside the trade window, in the conversation and on the one-key bar no longer need the book open."] = "Enchanter avec le livre d'Enchantement fermé : les boutons d'enchantement à côté de la fenêtre d'échange, dans la conversation et sur la barre à une touche n'ont plus besoin du livre ouvert.",
	["Two enchants asked in two messages are two orders: the second no longer replaces the first. The same goes for crafted items. Portals, water and food still take the last message as a change of mind."] = "Deux enchantements demandés dans deux messages font deux commandes : le second ne remplace plus le premier. Il en va de même pour les objets fabriqués. Pour les portails, l'eau et la nourriture, le dernier message reste un changement d'avis.",
	["The shop never opens by itself any more. Closed in a major city for 5 minutes: one line in chat reminds you, without a sound. The setting is under Settings > What I sell; untick it for no reminder."] = "La boutique ne s'ouvre plus jamais seule. Fermée dans une capitale pendant 5 minutes : une ligne dans le chat vous le rappelle, sans son. Le réglage est dans Réglages > Ce que je vends ; décochez-le pour ne pas avoir de rappel.",
	["An Open trade button next to the name in a conversation: open the trade while the portal is casting."] = "Un bouton Échanger à côté du nom dans une conversation : ouvrez l'échange pendant que le portail s'incante.",
	["Share my setup now carries everything: prices, messages, adverts, every switch and preset, and what each module has set (the mage's own prices, enchanting fees and stars, profession prices). Customers and earnings are never part of it."] = "Partager ma configuration emporte maintenant tout : prix, messages, annonces, tous les interrupteurs et préréglages, et les réglages de chaque module (les prix propres du mage, les frais et étoiles d'enchantement, les prix des métiers). Les clients et les recettes n'en font jamais partie.",
	["The Share my setup button is at the top of Settings > Presets."] = "Le bouton Partager ma configuration est en haut de Réglages > Préréglages.",
	["A setup text made by a newer version says so and asks you to update, instead of 'the text is damaged'. A friend needs 0.4.3 or higher to import a setup made with it."] = "Un texte de configuration fait par une version plus récente le dit et vous demande de mettre à jour, au lieu de « le texte est abîmé ». Un ami a besoin de la 0.4.3 ou plus pour importer une configuration faite avec elle.",
	["Presets are edited in place: type your own name, switch each service on or off with its icon, and choose the automation level. Editing the preset in use changes your setup at once."] = "Les préréglages se modifient sur place : tapez le nom de votre choix, activez ou désactivez chaque service avec son icône et choisissez le niveau d'automatisation. Modifier le préréglage utilisé change votre configuration aussitôt.",
	["A new preset no longer needs a name: it is called after what is on, such as 'Portals + Enchants'."] = "Un nouveau préréglage n'a plus besoin de nom : il porte celui de ce qui est activé, comme « Portails + Enchantements ».",
	["Share my setup (Settings > Presets) makes one text with your prices, messages, switches, pauses and every preset. A friend pastes it under Settings > Data and clicks Import."] = "Partager ma configuration (Réglages > Préréglages) crée un texte avec vos prix, messages, interrupteurs, pauses et tous vos préréglages. Un ami le colle dans Réglages > Données et clique sur Importer.",
	["Prices are typed in three fields: gold, silver and copper. No more '20s' or '1g'."] = "Les prix se tapent dans trois champs : or, argent et cuivre. Plus de « 20s » ni de « 1g ».",
	["Settings > What I sell: for each service, choose what happens on a request in public chat: invite and whisper, whisper only, invite only, or nothing. For portals, enchants and crafts the choice is for requests that do not say which one, such as 'LF enchanter'."] = "Réglages > Ce que je vends : pour chaque service, choisissez ce qui se passe sur une demande en canal public : inviter et chuchoter, chuchoter seulement, inviter seulement, ou rien. Pour les portails, les enchantements et les fabrications, le choix vaut pour les demandes qui ne disent pas lequel, comme « cherche enchanteur ».",
	["Someone who declines your invitation, or whom you whispered and who never came, is left alone for 2 minutes. Both times are in Settings > Automation."] = "Quelqu'un qui refuse votre invitation, ou à qui vous avez chuchoté et qui n'est jamais venu, est laissé tranquille pendant 2 minutes. Les deux durées sont dans Réglages > Automatisation.",
	["Enchanting knows all 179 enchants of WoW Forever, with the right numbers, necklaces and off-hand items included."] = "L'enchantement connaît les 179 enchantements de WoW Forever, avec les bonnes valeurs, colliers et objets de main gauche compris.",
	["Enchant requests: misspelt words are understood ('agily'), a ring or helm no longer matches your bracer enchant, and an enchant you do not have (Boots - Speed) invites nobody. When the strength is not named, the invite links the enchant you have."] = "Demandes d'enchantement : les mots mal orthographiés sont compris, un anneau ou un casque ne correspond plus à votre enchantement de brassards, et un enchantement que vous n'avez pas (Bottes - Vitesse) n'invite personne. Quand la puissance n'est pas précisée, l'invitation contient le lien de l'enchantement que vous avez.",
	["Pressing an enchant without the materials tells the customer what is missing, with item links."] = "Appuyer sur un enchantement sans les composants dit au client ce qu'il manque, avec les liens des objets.",
	["Find me no longer raises a 'blocked action' error. The marker is set by the Find button of the portal bar or the Find me key; set that key again in Key Bindings."] = "« Me trouver » ne provoque plus l'erreur « action bloquée ». Le marqueur est posé par le bouton de la barre de portails ou par la touche ; réassignez cette touche dans les Raccourcis.",
	["A misspelt city such as 'stomwind' is understood."] = "Une ville mal orthographiée comme « stomwind » est comprise.",
	["The conversation window has a Remove button next to the name while that player is in your group."] = "La fenêtre de conversation a un bouton Retirer à côté du nom tant que ce joueur est dans votre groupe.",
	["Stations are now called Presets, and each one shows what it holds."] = "Les postes s'appellent maintenant des préréglages, et chacun montre ce qu'il contient.",
	["Earnings has a new view, Business analysis: income, costs, profit and margin for the last 7, 30 or 120 days, with a profit and loss graph day by day."] = "Les Recettes ont une nouvelle vue, Analyse de l'activité : recettes, coûts, bénéfice et marge sur les 7, 30 ou 120 derniers jours, avec un graphique des bénéfices et pertes jour par jour.",
	["It also lists the profit of each service, your best sellers, the best weekdays and hours, returning customers and what unpaid orders cost you."] = "Elle liste aussi le bénéfice de chaque service, vos meilleures ventes, les meilleurs jours et heures, les clients revenus et ce que les commandes impayées vous ont coûté.",
	["Profit per hour with the shop open is counted from this version on."] = "Le bénéfice par heure d'ouverture de la boutique est compté à partir de cette version.",
	["Inside a dungeon or raid, group chat that the game keeps unreadable no longer raises an error."] = "Dans un donjon ou un raid, les messages de groupe que le jeu garde illisibles ne provoquent plus d'erreur.",
	["Another seller's advert, such as 'portals to IF and SW - tip what you can', is no longer listed as a request."] = "L'annonce d'un autre vendeur, comme « portals to IF and SW - tip what you can », n'est plus listée comme une demande.",
	["A new Adverts tab: build each advert from a few choices, keep several, and mark which ones are active. 'Button for my bars' makes a macro."] = "Un nouvel onglet Annonces : composez chaque annonce en quelques choix, gardez-en plusieurs et marquez celles qui sont actives. « Bouton pour mes barres » crée une macro.",
	["Prices by place: a Low, Normal or High level in a major city and outside it (Settings, under your prices)."] = "Prix selon le lieu : un niveau Bas, Normal ou Haut dans une capitale et hors d'une capitale (Réglages, sous vos prix).",
	["The shop can open when you walk into a major city and close when you leave. Both are off until ticked."] = "La boutique peut s'ouvrir quand vous entrez dans une capitale et se fermer quand vous la quittez. Les deux sont désactivés tant qu'ils ne sont pas cochés.",
	["A shop OPEN/CLOSED button stays on screen. Chat windows stack down the right side."] = "Un bouton boutique OUVERTE/FERMÉE reste à l'écran. Les fenêtres de discussion s'empilent sur le côté droit.",
	["A shared portal is opened straight away and paid afterwards. Collecting first is a tick in Settings > Automation."] = "Un portail partagé est ouvert tout de suite et payé ensuite. Encaisser d'abord est une case dans Réglages > Automatisation.",
	["A customer who already has an order is not sent the general offer again; a counter-offer such as 'can i do 30s' is left for you to answer."] = "Un client qui a déjà une commande ne reçoit plus l'offre générale ; une contre-proposition comme « can i do 30s » vous est laissée.",
	["Inside a dungeon or raid, group chat no longer creates requests."] = "Dans un donjon ou un raid, le chat de groupe ne crée plus de demandes.",
	["Do not show this again after updates"] = "Ne plus afficher après les mises à jour",
	["Got it"] = "Compris",
	["%s %s: what's new"] = "%s %s : les nouveautés",
	["Each character has its own setup: what it sells, its prices and how much the addon does alone. Customers and earnings stay shared."] = "Chaque personnage a sa propre configuration : ce qu'il vend, ses prix et ce que l'addon fait seul. Les clients et les gains restent communs.",
	["Settings are sorted in short sections, with a search box. A gear on a tab opens its section."] = "Les réglages sont rangés en sections courtes, avec une recherche. Un engrenage sur un onglet ouvre sa section.",
	["Stations: save a setup such as 'Portal stand' and bring it back in one click."] = "Postes : enregistrez une configuration comme « Stand de portails » et retrouvez-la en un clic.",
	["A first-run setup in three steps. /bff setup shows it again."] = "Une première configuration en trois étapes. /bff setup la rouvre.",
	["/bff log shows what the addon did: invites, whispers, group chat, trades."] = "/bff log montre ce que l'addon a fait : invitations, chuchotements, messages de groupe, échanges.",
	["Look: accent colour, window size, opacity, locked position. The window can hide in combat."] = "Apparence : couleur d'accent, taille, opacité, position verrouillée. La fenêtre peut se cacher en combat.",
	["Share a setup: export your prices and messages as a text, import a friend's."] = "Partager une configuration : exportez vos prix et messages en texte, importez ceux d'un ami.",
	["The interface language can be chosen in Settings > Language."] = "La langue de l'interface se choisit dans Réglages > Langue.",
})
