# Builds site/features.html from the entry data below. Run: python3 gen_features.py
import html, sys

import os
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "site", "features.html")
LABEL = {"when": "When it happens", "does": "What the addon does", "ex": "Example", "where": "Where to change it",
         "default": "Default", "limits": "Limits"}
CLS = {"limits": ' class="limits"', "default": ' class="default"'}

def ui(s): return '<span class="ui">%s</span>' % s
def chat(*lines):
    return '<div class="chat">' + "".join("<p>%s</p>" % l for l in lines) + "</div>"

S = []  # sections: (id, title, tag, tagclass, intro, [entries])
def section(id, title, tag, tcls, intro): S.append((id, title, tag, tcls, intro, []))
def entry(id, title, what, *rows): S[-1][5].append((id, title, what, rows))

# ------------------------------------------------------------------------------------------------ Desk and queue
section("desk", "Desk and queue", "BFF", "t-core",
        "How a line in chat becomes a customer, how customers are ordered, and how you serve them with one key.")

entry("desk-window", "The window and its tabs",
      "One window holds everything, with a tab for each part of the addon.",
      ("does", "<p>Opens one window with these tabs: " + ", ".join(ui(x) for x in ["Desk", "Customers", "Earnings", "Adverts", "Settings"]) +
       ". Each module you can use adds its own tab after the Desk: " + ", ".join(ui(x) for x in ["Mage", "Enchanting", "Professions"]) +
       ", and for mages " + ui("Mage guide") + ".</p><p>The window is dragged by its title and resized by the grip in its bottom right corner. Both are remembered.</p>"),
      ("where", "<p><code>/bff</code> opens or closes the window. So does a left click on the minimap button; a right click on it opens Settings, and dragging moves it round the minimap. You can also bind a key: " + ui("Open or close the window") + " under Options &gt; Keybindings &gt; BFF.</p>"
                "<p>The minimap button shows a small number when requests are waiting. Hide it with Settings &gt; General &gt; " + ui("Show the minimap button") + ".</p>"
                "<p><code>/bff reset</code> puts the window back in the middle at its usual size.</p>"),
      ("default", "Minimap button shown."))

entry("desk-listening", "Listening to chat",
      "Chooses which chat channels the addon reads for requests.",
      ("when", "Every time a line is said in a channel you listen to."),
      ("does", "Reads the line and, if it asks for something you sell, puts it on the Desk as a request. Whispers and your group's chat are read more loosely than public channels: there the line does not need an asking word such as \"LF\" or \"WTB\"."),
      ("ex", chat("[Trade] Anna: <code>LF port to SW</code>") + "<p>Anna appears on the Desk under " + ui("Asking in chat") + " with a portal to Stormwind.</p>"),
      ("where", "<p>Settings &gt; Listening, one tick box per source:</p><ul>" + "".join("<li>%s</li>" % ui(x) for x in [
          "I listen to the Trade channel", "I listen to the General channel", "I listen to whispers", "I listen to my group",
          "I listen to Say and Yell", "I listen to the other channels"]) + "</ul><p>The last two are under " + ui("More options") + ".</p>"),
      ("default", "All six on."),
      ("limits", "A public line longer than 140 characters is never read as a request: lines that long are adverts or group posts. A link counts as its visible name, not its hidden code."))

entry("desk-audit", "Public chat audit and live counts",
      "Track requests in Trade, General, Say, Yell and other public channels, even with your shop closed.",
      ("does", "Use <code>/bff audit on</code> to sample up to 5,000 public messages. For continuous counts, <code>/bff audit stream</code> enables WoW’s chat log. Use <code>/bff audit</code> to see counts by channel and <code>/bff audit off</code> to stop."),
      ("limits", "WoW’s log also contains private chats. Keep it on your computer. A separate local collector archives recognized public messages."))

entry("desk-reading", "How a chat line is read",
      "Turns one chat line into what the player wants, and says how sure the reading is.",
      ("does", "<p>The core knows the words every service shares (asking, selling, \"inv\", prices, thanks, a level such as \"lvl 45\"). Each module adds the words of its own services. A line can come out as:</p>"
               "<ul><li>one or more things the player wants (see <a href=\"#c-line\">line</a>);</li><li>a request for an invite;</li><li>a question about the price;</li>"
               "<li>in a whisper: \"what do you sell\", \"where are you\" or \"can you do X\";</li><li>thanks;</li><li>\"no longer needs it\", from a player who already has a request with you.</li></ul>"
               "<p>A reading is either sure or weak. Weak means a guess: a guessed item, a line with no asking word, a long chatty message, or a line that also talks like a seller. A weak request is listed on the Desk with a \"?\" and the addon never invites or whispers for it on its own. The one exception: they clearly want an enchant or a craft and only which one is a guess (see <a href=\"#desk-guess\">when only a guess fits</a>).</p>"),
      ("ex", "<p>Type <code>/bff test LF port to SW</code>. The addon prints how it reads that line, once as a public line and once as a whisper: what is wanted, whether you can do it, \"(not sure)\" for a weak reading, and the language it detected.</p>"),
      ("where", "<code>/bff test &lt;message&gt;</code> shows the reading of any line without sending anything."),
      ("limits", "The addon reads English and French wording. Other languages are covered only by the words you add yourself (see <a href=\"#desk-words\">your own words</a>)."))

entry("desk-words", "Your own trigger and ignore words",
      "Adds words in any language or alphabet that make a line count as a request, or stop it from ever being one.",
      ("does", "<p>Two lists. A public line containing a trigger word counts as asking. A line containing an ignore word is never a request. Words are matched as whole words, in any alphabet.</p>"),
      ("where", "The Texts window (<code>/bff texts</code>), section " + ui("Words") + ": " + ui("A public line with one of these counts as asking:") + " and " + ui("A line with one of these is never a request:") + ". Separate words with commas."),
      ("limits", "50 words per list."))

entry("desk-verdict", "The verdict: can you do it?",
      "Every thing a customer asks for is judged against what your character can do right now.",
      ("when", "When a request arrives, and again whenever something changes: a rune was used, a spell was learned, the customer named a city."),
      ("does", "<p>Shows one of these next to each line:</p><table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">Yes</th><td>You can do it now.</td></tr>"
               "<tr><th scope=\"row\">No reagent</th><td>You know the spell but have no rune.</td></tr>"
               "<tr><th scope=\"row\">Need materials</th><td>You know the recipe but the materials are missing.</td></tr>"
               "<tr><th scope=\"row\">Visit your trainer</th><td>You are high enough to learn it but have not yet.</td></tr>"
               "<tr><th scope=\"row\">At level <i>N</i></th><td>You get it at that level.</td></tr>"
               "<tr><th scope=\"row\">Other faction</th><td>It is the other faction's city.</td></tr>"
               "<tr><th scope=\"row\">Nobody can</th><td>It does not exist in the game.</td></tr>"
               "<tr><th scope=\"row\">?</th><td>Not known to the addon.</td></tr></tbody></table>"
               "<p>Only lines with the verdict Yes are served. If someone whispers for something you cannot do, they get one short answer with the reason and no invite.</p>"),
      ("ex", chat("Otto whispers: <code>port to darn pls</code>", "<span class=\"c-me\">To Otto: <code>sorry Otto, can't do a portal to Darnassus: I get it at level 50</code></span>",
                  "<span class=\"c-note\">The text is the template <code>sorry {name}, can't do {service}: {reason}</code>; the level comes from your character.</span>")),
      ("where", "The answer text is " + ui("When someone whispers for something I can't do") + " in the Texts window."))

entry("desk-ticket", "One ticket per customer",
      "Everything one player asks for is kept together as a single order.",
      ("when", "When a player's first request arrives, and each time they write again."),
      ("does", "<ul><li>A message asking for several things becomes one ticket with several lines.</li>"
               "<li>A follow-up message updates the open order. A new wish for the same service replaces the open one: \"sw\" and then \"actually IF\" is one portal, not two.</li>"
               "<li>Something a customer says in your group, such as \"and 2 stacks of water\", is added to their order.</li>"
               "<li>\"thx, got one\" or \"nvm\" from a player who was only asking closes their request without a word.</li>"
               "<li>A request nobody took is removed after ten minutes. A served ticket leaves the list five minutes after it finished, once the customer has left your group.</li></ul>"),
      ("ex", chat("[Trade] Anna: <code>Port to IF, 2 water and bracer str</code>") +
             "<p>One customer, three lines: a portal to Ironforge, two stacks of water and a strength enchant on bracers. The mage module serves the water first and the portal last, because the customer leaves through it.</p>"),
      ("limits", "\"nvm\" only cancels a request you have not taken yet. An order you already accepted is left alone."))

entry("desk-stages", "Stages",
      "Each ticket is at one stage, and the stage decides whether the customer can be served now.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">Asking</th><td>Seen in chat, nothing agreed yet. Listed under " + ui("Asking in chat") + ".</td></tr>"
               "<tr><th scope=\"row\">Coming</th><td>Invited or told to come, not next to you yet.</td></tr>"
               "<tr><th scope=\"row\">Waiting</th><td>You need something from them first: materials, a city name, or the payment up front.</td></tr>"
               "<tr><th scope=\"row\">Ready</th><td>You can serve them now.</td></tr>"
               "<tr><th scope=\"row\">Working</th><td>Being served.</td></tr>"
               "<tr><th scope=\"row\">Payment</th><td>Served, payment still open.</td></tr>"
               "<tr><th scope=\"row\">Done</th><td>Served and settled.</td></tr></tbody></table>"
               "<p>Only a ready ticket can be picked as the next one to serve. A customer who is still on the way, or fetching materials, never blocks the people behind them.</p>"
               "<p>The Desk tab groups rows as " + ui("Serving now") + ", " + ui("Waiting their turn") + " and " + ui("Asking in chat") + ".</p>"))

entry("desk-order", "Serving order",
      "Decides who is served next, with rules you can set and an order you can always override by hand.",
      ("does", "<p>Ready tickets are ordered like this:</p><ol><li>the customer you marked " + ui("Serve next") + " (one at a time);</li>"
               "<li>anyone who has been ready longer than your waiting limit;</li><li>customers with a priority tag;</li>"
               "<li>quick jobs before long ones, if that rule is on;</li><li>order of arrival, or the order you set by dragging.</li></ol>"
               "<p>Tickets you put on " + ui("Hold") + " come last and keep their order.</p>"),
      ("ex", "With " + ui("Quick jobs first") + " on, a portal is served before a six-enchant order that arrived earlier."),
      ("where", "<p>On a Desk row: " + ui("Serve next") + ", " + ui("Hold") + " / " + ui("Resume") + ", or drag the row up or down. The order you drag wins over the rules.</p>"
                "<p>Settings &gt; Queue: " + ui("Quick jobs first") + ", " + ui("Nobody waits longer than") + " (no limit, 2, 3, 5, 10 or 15 min), " + ui("Customers I tagged 'regular' go first") + ".</p>"),
      ("default", "Quick jobs first: off. Waiting limit: no limit. Regulars first: on."))

entry("desk-noshow", "Customers who never arrive",
      "Stops an invited customer who does not show up from holding up the queue.",
      ("when", "An invited customer has not reached you after five minutes."),
      ("does", "Puts the ticket on hold: they keep their order and the others go ahead. After another five minutes without them, the ticket is removed. The action log notes \"did not show up: set aside\"."),
      ("ex", chat("<span class=\"c-me\">To Anna: <code>Anna, I've moved on to the next customer - whisper me when you're here</code></span>",
                  "<span class=\"c-note\">Sent only if you ticked this message.</span>")),
      ("where", "The whisper is " + ui("When an invited customer never arrived and was parked (off unless ticked)") + " in the Texts window."),
      ("default", "Parking: always. Whisper: off."))

entry("desk-bar", "The one-key bar",
      "A small movable bar that shows the next thing to do and does it when you press one key.",
      ("does", "<p>The first line is what your key will do. The lines under it are what comes after; click any of them to do it out of turn. The order is:</p>"
               "<ol><li>what can be done right now: a portal whose travellers have all paid, a conjure, handing an order over;</li>"
               "<li>collecting money for a shared portal, and other payments;</li><li>portals still waiting for someone's payment, with an " + ui("Open anyway") + " button;</li>"
               "<li>housekeeping: removing served customers from the group, keeping stock.</li></ol>"
               "<p>With nothing to do it says " + ui("Listening for customers") + " or " + ui("Shop closed") + ". Spells are cast through the game's own secure buttons.</p>"),
      ("ex", "The bar reads \"Open trade with Anna\". You press your key: the trade window opens with Anna. The next line moves up."),
      ("where", "<p>Bind the key under Options &gt; Keybindings &gt; BFF: " + ui("Do the next thing (portal, conjure, trade)") + ". Without a key, click the button.</p>"
                "<p>Drag the bar to move it. Right-click it for " + ui("Full size") + ", " + ui("Small (one line)") + ", " + ui("Shrink while there is nothing to do") + ", " + ui("Stay on screen when the shop is closed") + " and " + ui("Hide this bar") + ". <code>/bff bar</code> shows or hides it.</p>"
                "<p>The same options are in Settings: " + ui("Show the one-key bar") + " (General), " + ui("Small one-key bar (one line)") + ", " + ui("Shrink the bar while there is nothing to do") + " and " + ui("Keep the bar on screen when the shop is closed") + " (Look).</p>"),
      ("default", "Shown, full size, shrinks when idle, hidden while the shop is closed."),
      ("limits", "The addon never casts, trades or removes anyone by itself. The game only allows these from a key press or a click, so each step needs one."))

entry("desk-shop", "Shop open or closed",
      "One switch that decides whether the addon acts for you or only watches.",
      ("does", "<p>Open: the addon works at your <a href=\"#set-automation\">automation level</a>. Closed: requests are still listed on the Desk, but nothing is whispered and nobody is invited.</p>"
               "<p>A small button stays on screen and says whether the shop is open: green OPEN or red CLOSED. Click it to open or close, drag it to move it, right-click it for the window.</p>"),
      ("where", "<p>The shop button, <code>/bff open</code> and <code>/bff close</code>, or the " + ui("Shop: open") + " button on the Desk.</p><p>Hide or show the button with Settings &gt; Look &gt; " + ui("Show the shop open/closed button") + " or <code>/bff shop</code>.</p>"),
      ("default", "Shop open. Button shown."))

entry("desk-away", "Away from keyboard",
      "Keeps the addon quiet while the game marks you as away.",
      ("when", "The game flags your character as AFK."),
      ("does", "Keeps listing requests but does nothing on its own: no invite, no whisper. The customer's window says \"You are AFK: not invited\". When you are back, whoever whispered you in the last three minutes is dealt with at once; requests from public chat are not, because somebody else has them by then."))

entry("desk-services", "A switch and a price per service",
      "Turns each thing you sell on or off without changing anything else.",
      ("does", "Each service has its own switch. Off: requests for it are still listed, but nobody is answered or invited for it, and it leaves your advert."),
      ("ex", "Untick Water to stop answering water requests while you keep selling portals."),
      ("where", "<p>The Desk tab has a row of your services with an ON / OFF switch each; click the price to change it.</p><p>Settings &gt; What I sell has the full row per service: " + ui("I sell: &hellip;") + ", " + ui("How this is priced") + ", " + ui("Amount") + ", " + ui("pay first") + " and " + ui("Say the price my way:") + ". See <a href=\"#cust-pricing\">pricing modes</a>.</p>"),
      ("default", "Every service of an active module is on, priced " + ui("Tips only") + ". Enchants start on the customer's materials."))

entry("desk-alert", "Sound and pop-up for a new request",
      "Tells you about a new request when the window is closed.",
      ("when", "A new request arrives."),
      ("does", "Plays the sound you chose: one of twenty of the game's own, heard as you pick it, or none. No sound when the addon has already answered the request for you with a \"can't do\" or the closest enchant you have. If the main window is closed, shows a small card with who it is, what they wrote, what was understood, and three buttons: " + ui("Invite") + ", " + ui("Chat") + ", " + ui("Dismiss") + ". The card goes away on its own after 12 seconds."),
      ("where", "Settings &gt; General: " + ui("Sound on a new request") + " and " + ui("Pop up new requests") + "."),
      ("default", "Both on."))

entry("desk-group", "Invites and the group",
      "Invites customers, and clears served customers out of your group to make room.",
      ("when", "A request you can serve arrives (automation level 2 or 3), or you click " + ui("Invite") + "."),
      ("does", "<p>Invites the player and tells them what they get and the price. After a customer is served, they stay in the group for a set time so they can take the portal. Then the one-key bar offers " + ui("Remove served customers from the group") + "; your next key press does it. When someone else leads the group, the bar offers " + ui("Leave the group: everyone is served") + " instead.</p>"
               "<p>If the group is full, the customer is whispered that they will be invited in a moment.</p>"
               "<p>A customer you took who is not in your group with no invitation waiting (they were in another group, the invitation ran out, or they left) gets " + ui("Invite") + " back in place of " + ui("Serve next") + ", on their Desk row and in their chat window. The stage reads " + ui("In another group") + " when the game said so. Inviting again whispers nothing.</p>"),
      ("where", "Settings &gt; Automation: " + ui("Whisper the customer when inviting them") + ", " + ui("Remove served customers from my group") + ", " + ui("Served customers stay in my group for") + " (10 sec to 5 min)."),
      ("default", "Whisper on invite: on. Remove served customers: on, after 45 sec."),
      ("limits", "Automatic invites need you to lead the group. When you are not the leader, clicking " + ui("Invite") + " asks the leader to invite them (the game passes it on as a suggestion) and the addon prints \"Asked the group leader to invite Anna.\" Removing a player always needs your key press. Turning a full party into a raid is <a href=\"#wip\">not yet tried in the game</a>."))

entry("desk-mark", "A raid icon on your customer",
      "Puts a raid icon over a customer's head, so you find the one to trade with in a crowd.",
      ("when", "A customer is in your group. You click the icon button in their conversation window, or do the next step for them with the setting on."),
      ("does", "<ul>"
               "<li><b>The icon button</b> is in both sizes of a conversation window, left of the send icons, for anyone in your group. Grey star: not marked. A click marks them, another click takes it off. Once marked, the button shows the icon they carry.</li>"
               "<li><b>" + ui("Mark the customer when I open the trade") + "</b>: when the next step for them is opening the trade, your click on the next-step button of their window, or your one-key press, also sets the icon. Press once to mark them, walk over, press again to trade.</li>"
               "<li><b>It comes off by itself after a minute</b>, with your next press of the one-key bar or of a next-step button that is not a cast. It is gone at once when they leave your group.</li>"
               "<li>Each customer gets the next free icon of star, circle, diamond, triangle, moon and square. Never the cross or the skull, and never the icon " + ui("Find me") + " puts over your own head.</li>"
               "</ul>"),
      ("where", "Settings &gt; Automation: " + ui("Mark the customer when I open the trade") + "."),
      ("default", "Off. The button is always there."),
      ("limits", "The game lets an addon set a raid icon only on a click or key press of yours, so nobody is marked the moment they join, and an icon is taken off on a press as well, not by a timer. In a raid only the leader and the assistants can mark. Six customers can carry an icon at once."))

entry("desk-where", "Where the customer is",
      "Does not invite somebody who is in another city, whatever they asked for: a portal, an enchant, a craft.",
      ("when", "A request arrives, you click " + ui("Invite") + ", or a customer joins your group."),
      ("does", "<p>Four ways to know, in this order:</p><ul>"
               "<li><b>Their words.</b> \"LF enchanter in IF\", \"port from IF to Darn\", or a portal to the very city you stand in: listed on the Desk, not invited.</li>"
               "<li><b>The game, by itself.</b> It says where your friends are. It also knows this for people you were in a group with lately, once its own Recent Allies list has been opened.</li>"
               "<li><b>The game's /who.</b> Your click on " + ui("Invite") + " looks them up, the same question as a shift-click on a name in chat. If they are elsewhere you are told, and a second click invites them anyway.</li>"
               "<li><b>In the group.</b> Somebody who joins from another city is asked once, in party chat, to come to you. Their order waits and goes on by itself when they arrive.</li></ul>"
               "<p>Somebody who whispers you from another city gets one line that says where you are, and is invited when they write that they are here.</p>"),
      ("ex", chat("[Trade] Anna: <code>LF portal from IF to Darn</code>") + "<p>You are in Stormwind: the request is listed with \"in Ironforge\", nobody is invited.</p>"),
      ("where", "Settings &gt; Automation &gt; " + ui("A customer who is in another city") + ": " + ui("Do not invite") + ", " + ui("Only after my click") + " (nobody is invited by itself unless they are known to be here) or " + ui("Invite anyway") + ". The two lines are in the Texts window."),
      ("default", "Do not invite."),
      ("limits", "The game allows /who only on a click of yours, so a stranger who does not say where they are is checked when they join, or when you click Invite. Mages who said they teleport to customers are not stopped: for them, someone of the group who is in another city makes <b>Go to Ironforge</b> the first step, and the click casts the teleport when they know it. A request in General, said or yelled beside you is from your city, and nothing is looked up for it."))

entry("desk-first", "The invitation comes first",
      "Sends the invitation before anything else, and only for something you have.",
      ("when", "A request appears in public chat."),
      ("does", "<p>In this order:</p><ol><li>Read the line. An item that shares its name with an enchant, a city or water is not a request: Fiery War Axe, Crusader's Chain Helm, Globe of Water.</li><li>Do you have it?</li><li>Are they in your city, when that setting is on.</li><li>May they be contacted: not blocked, did not just decline or leave.</li><li><b>The invitation.</b></li><li>Everything else: the whisper, the windows, the sound, the log.</li></ol>"),
      ("ex", "<p>" + chat("[Trade] Anna: <code>LF enchanter</code>") + " is invited at once. " + chat("[Trade] Bob: <code>LF enchanter mongoose</code>") + " names something the addon cannot read, so Bob is asked which enchant they need.</p>"),
      ("where", "Settings &gt; What I sell &gt; " + ui("When they do not say which one") + ": " + ui("invite and whisper") + " is the fastest. With " + ui("whisper only") + " they are invited after they answer."),
      ("default", "Invite and whisper."),
      ("limits", "The log (<code>/bff log</code>) says how many milliseconds passed between their message and the invitation."))

entry("desk-guess", "When only a guess fits",
      "Asks whether your nearest enchant or craft is the one they need, or does what you set.",
      ("when", "Somebody asks for something you do not have to the letter, and the addon can only guess which of yours they mean."),
      ("does", "<p>One whisper asks, with the link of the recipe. A \"yes\" gets them invited and puts it on their order.</p><p>When one thing they ask for is clear and you have it, they are invited at once, whatever else in the message is a guess. The invitation names only the clear one; the guess waits on the order with a \"?\".</p>"),
      ("ex", chat("[Trade] Anna: <code>LF enchanter 6 stats chest</code>") + "<p>You have Chest - Greater Stats (+4). Anna is asked: \"is [Enchant Chest - Greater Stats] the one you need?\"</p>" + chat("Bob whispers: <code>8 stam on chest and 6 stats on chest?</code>") + "<p>The stamina is clear: Bob is invited.</p>"),
      ("where", "Settings &gt; What I sell &gt; " + ui("When I can only guess which one") + ": " + ui("whisper only") + ", " + ui("invite and whisper") + " or " + ui("do nothing") + ". One choice for each service."),
      ("default", "Whisper only."),
      ("limits", "Something that may be an item of the same name (\"WTB fiery sword\" in trade chat) is listed and nothing is said."))

entry("desk-leader", "When someone else leads the group",
      "Asks the group leader to invite your customers.",
      ("when", "You are in a group you do not lead, and somebody asks for something you have."),
      ("does", "<p>The game asks the leader whether to invite them. The customer is not whispered before they join, since the leader may say no; the price is said in party chat once they are in. Each customer is suggested once.</p>"),
      ("ex", "<p>You are in Anna's group and Bob asks for a portal: Anna sees a question to invite Bob.</p>"),
      ("where", "Settings &gt; Automation &gt; " + ui("Not the group leader: ask the leader to invite my customers") + "."),
      ("default", "On, while your shop is open. Off: only when you click Invite."),
      ("limits", "Not when the group is full, and not inside a dungeon or raid."))

entry("desk-left", "A customer who left",
      "Leaves somebody alone who was in your group and left.",
      ("when", "Somebody who joined you leaves the group, and their request shows up in chat again."),
      ("does", "<p>No invitation and no whisper for what they had already asked for. It does not matter whether you could not do it, you dismissed it, or they changed their mind. The request is only listed on the Desk, with the reason, without a sound or a pop-up.</p><p>They are a customer again as soon as they ask for something else or whisper you. " + ui("Invite") + " on the Desk works as always.</p>"),
      ("ex", "<p>Anna joins for Crusader, which you do not have, and leaves. Her next " + chat("[Trade] Anna: <code>LF enchanter crusader</code>") + " is left alone. " + chat("[Trade] Anna: <code>LF enchanter fiery</code>") + " is invited.</p>"),
      ("default", "Five minutes."),
      ("where", "Settings &gt; Automation &gt; " + ui("After they leave my group, leave them alone for") + ", from no pause to an hour."),
      ("limits", "Only for people who were in your group while the addon was running."))

entry("desk-missed", "A portal the customer missed",
      "Puts a cast back on your list when a customer was covered by it but did not take it.",
      ("when", "A portal closes (it stays open one minute) and a customer it was meant for is still standing next to you."),
      ("does", "<p>A customer who joins while your portal is still open is covered by it: no second cast is asked for. When the portal closes, the addon checks who it covered. Anyone still in the group and still visible next to you did not take it. Their portal line opens again, the one-key bar asks for the cast again, and what they already paid stays on their order.</p>"),
      ("ex", "<p>Otto stands there until your portal closes. The addon prints one of:</p>" +
             chat("<code>Otto did not take a portal to Stormwind before it closed: it is back on your list. They are not charged again.</code>",
                  "<code>Otto did not take a portal to Stormwind before it closed: it is back on your list, and 20s was added to what they owe.</code>")),
      ("where", "Settings &gt; Queue &gt; " + ui("Charge again when a customer misses what I cast for them") + "."),
      ("default", "Off: the second portal is on you."),
      ("limits", "If the game cannot tell whether the customer is still near you, the addon assumes they took the portal and does nothing. A customer who left the group counts as gone."))

# ------------------------------------------------------------------------------------------------ Chats
section("chats", "Chats", "BFF", "t-core",
        "What the addon says for you, where it says it, and the windows that keep each customer's conversation in one place.")

entry("chats-windows", "Chat windows",
      "A small window per customer with their conversation, their order and the buttons to act on it.",
      ("when", "You click " + ui("Chat") + " on a Desk row, a pop-up or a customer card. With " + ui("From chats") + " chosen, a window also opens on its own when a customer is invited or whispers you."),
      ("does", "<p>Each customer gets a separate window. All of them stand in one block, one under the other, on the right side of the screen. Drag any of them and the whole block goes where you drop it, and stays there.</p>"
               "<p><b>Green</b> windows are customers in your group, <b>purple</b> ones are not in it (yet). The green ones always come first, and within each colour the same service stands together. Nothing moves while your mouse is on the windows, while you type, or during a fight.</p>"
               "<p>A window starts <b>small</b>: their name and where their order stands, the next step as one big button, " + ui("Open trade") + ", what they want, and the last thing they said. " + ui("Dismiss") + " in its corner takes the order off your list and closes the window, also for someone in your group; nothing is said to them, and shift-click never shows that player again. The X only closes the window, also during a fight. About five of them fit under each other. The button in the corner makes it <b>large</b>. Customers there is no room for are one line each under the windows; a click on a line opens it.</p>"
               "<p>A large window shows:</p><ul>"
               "<li>their name, and \"is next\" for the one served next;</li>"
               "<li>where their order stands, and what they owe or have paid;</li>"
               "<li>the conversation, newest at the bottom: their lines on the left with a gold edge, yours to the right with a blue edge. When the request was heard in a channel, in /say or in /yell, that message is among their lines, marked with where it was heard, e.g. (Trade); the same words show once and it never counts as a new message. Your group-chat lines go to the customer they were for: a line the addon said for them, a line that names them, or your answer when they were the only one in the group to speak in the last minute. Any other group line of yours shows in the window of everyone in your group, in grey and marked (to the group). Someone who is not in your group never gets your group lines;</li>"
               "<li>the same buttons as their Desk row: " + ui("Invite") + ", " + ui("Dismiss") + ", " + ui("Serve next") + ", " + ui("Hold") + ", and " + ui("+ Enchant") + " when the Enchanting module is active;</li>"
               "<li>a large button that does the next thing for this customer (invite, cast, open the trade, or put their order in it), with " + ui("Open trade") + " beside it;</li>"
               "<li>one row per thing they want, marked \"next\" or \"to do\". Clicking a row does that thing now, whatever the queue would have done first. The cross takes it off the order. A row with a \"?\" is a guess: the tick accepts it, the cross dismisses it. The speech-bubble icon on an enchant or craft row sends that recipe's link to the customer;</li>"
               "<li>two tabs, " + ui("Chat") + " and " + ui("Materials") + ". Materials lists what they bring and what comes from your bags, with what has arrived, what is missing and the auction price when Auctionator is installed. " + ui("Auctionator") + " searches the auction house for all of it, or, away from the auction house, saves it as a shopping list and searches when you next open the auction house. " + ui("Send to customer") + " sends them the list. The tab is there for every customer;</li>"
               "<li>their visits and total from their card;</li>"
               "<li>your quick replies, and a box to type in. The small list before the box says where it goes, " + ui("Whisper") + " or " + ui("Party") + ", and changes it for this customer. At its right end, small send icons: the link of your Enchanting book, the link of your profession book (the profession of their order first). Right-click a book icon to send one section of the book (Bracers, Chest, Potions...) as recipe links, or another profession's whole book; open each profession window once so its sections are saved, and the materials of their order as item links, only what is still missing once part arrived (right-click for one order of several);</li>"
               "<li>two small buttons for " + ui("Smaller chat windows") + " and " + ui("Larger chat windows") + ", and a corner to drag for a wider or taller window (right-click it for the usual size).</li></ul>"
               "<p>A window closes when its customer, having been in your group, leaves it, when you dismiss their request, and when they never came and the request ran out. It does not close while you are typing to them, and a conversation you opened yourself with someone who asked for nothing stays. The conversation can be opened again from their card.</p>"
               "<p>Conversations are kept between sessions, so tomorrow you still see what a customer ordered today.</p>"),
      ("ex", "Anna asked for water and a portal. Her window lists two rows. You click the portal row to open the portal before handing over the water."),
      ("where", "<p>Settings &gt; Look:</p><ul>"
                "<li>" + ui("Customer conversations") + ": " + ui("Separate windows") + " or " + ui("One window with tabs") + " (a single larger window with a strip of names, four at most);</li>"
                "<li>" + ui("A conversation window starts") + ": " + ui("Small") + " or " + ui("Large") + ";</li>"
                "<li>" + ui("Conversations open at once") + ": " + ui("One customer at a time") + " (whoever is next has the window, everyone else is a line), " + ui("As many as fit") + ", or " + ui("All, side by side") + ";</li>"
                "<li>" + ui("Order of the conversations") + ": " + ui("Same service together") + " or " + ui("Served next first") + " (with their number in the queue);</li>"
                "<li>" + ui("What I type to a customer in my group") + ": " + ui("Goes to party chat") + " or " + ui("Is whispered") + ";</li>"
                "<li>" + ui("Chat window size") + " (80% to 200%) and " + ui("Chat text size") + " (Small, Medium, Large);</li>"
                "<li>" + ui("Open customer chats during combat") + ";</li>"
                "<li>" + ui("Keep a customer's chat tab after they leave the group") + ".</li></ul>"
                "<p>Settings &gt; Data &gt; " + ui("Keep conversations between sessions") + ".</p>"),
      ("default", "Separate windows, small, as many as fit, the same service together, party chat for customers in your group, 100%, Medium text. Not opened during combat: a window that wanted to open during a fight opens when the fight ends. Closed when the customer leaves the group. Conversations kept between sessions."),
      ("limits", "At most 40 conversations of 60 lines each are kept. Deleting customer data in Settings &gt; Data deletes the conversations too."))

entry("chats-mode", "From the Desk or from chats",
      "Chooses whether conversation windows open on their own.",
      ("does", "<table class=\"vals\"><tbody><tr><th scope=\"row\">From the Desk</th><td>One list of everyone: serving, waiting, asking. Nothing opens on its own; you click " + ui("Chat") + " on a row when you want the conversation.</td></tr>"
               "<tr><th scope=\"row\">From chats</th><td>A conversation window opens for each customer when they are invited or whisper you. Their order, the buttons to act on it and the enchant list are in that window.</td></tr></tbody></table>"),
      ("where", "The third screen of the setup, or Settings &gt; General &gt; " + ui("How I like to work") + "."),
      ("default", "From the Desk."))

entry("chats-one-whisper", "One whisper per visit",
      "Limits what the addon whispers to a customer to a single message.",
      ("when", "The addon accepts a customer."),
      ("does", "<p>Sends one whisper: the invite, or the one answer that replaces it. Everything after that is said in party chat, and only once the customer is in your group. If they are not in the group, it is not said at all. A customer who is already in your group is answered in party chat and never whispered.</p>"
               "<p>The exception is a question of theirs: when the addon asked which enchant and they name one you do not have, they are told so, with the closest one you have. Each thing is refused once, three at most in a visit.</p>"
               "<p>If the invite whisper is switched off, the customer is invited without a word and gets the price once in party chat when they join.</p>"),
      ("ex", chat("<span class=\"c-me\">To Anna: <code>hey Anna, inviting you for a portal to Stormwind - tips welcome</code></span>",
                  "<span class=\"c-note\">Template: <code>hey {name}, inviting you for {service} - {price}</code>. Anna gets no second whisper this visit.</span>")),
      ("where", "Settings &gt; Automation &gt; " + ui("Whisper the customer when inviting them") + ". The texts are in the Texts window."),
      ("limits", "At <a href=\"#set-automation\">automation level 1</a> nothing is whispered unless you click a button. Whispers you type yourself are not limited, and the list of materials a customer asks for with \"link mats\" does not count."))

entry("chats-name", "The addon's name in your messages",
      "Puts \"(via Mage's BFF addon)\" behind a line, once a day per customer.",
      ("when", "The first whisper to a customer goes out: the invitation, or the question that stands in for it (\"which enchant do you need?\"). When there was none, or it had no room, the next of these carries it: your thank-you after they pay, a list of materials, the notice that their order is ready, or the note that you are finishing another order."),
      ("does", "<p>The addon adds its name behind the finished line, so it works the same with your own texts. A customer reads it once a day; said in party chat, it counts as read for everybody in the group. A text that already names Mage's BFF gets nothing added.</p>"),
      ("ex", chat("<span class=\"c-me\">To Anna: <code>hey Anna, inviting you for a portal to Stormwind - tips welcome (via Mage's BFF addon)</code></span>")),
      ("where", "Settings &gt; Automation &gt; " + ui("Name the addon once a day per customer") + "."),
      ("default", "On."),
      ("limits", "Never in your advert or a public channel, and never when it would turn one message into two."))

entry("chats-texts", "The Texts window",
      "Lists every line the addon may say for you, so you can reword or silence each one.",
      ("does", "<p>Each row shows where the line is said (Whisper, Party or Advert), when it is said, a tick box to switch it on or off, a box to reword it, a " + ui("Default") + " button, and under the box the line as a customer would read it (" + ui("They read") + ") with a count against the 255-character limit.</p>"
               "<p>Words in braces are filled in when the line is sent: <code>{name}</code> the player, <code>{service}</code> what they get, <code>{price}</code> how it is priced, <code>{dests}</code> the cities you can open, <code>{offer}</code> everything you sell with prices, <code>{reason}</code> why something cannot be done. Other lines use <code>{dest}</code>, <code>{gold}</code>, <code>{pos}</code> and <code>{zone}</code>.</p>"
               "<p>English and French are edited separately with the " + ui("Editing: English") + " / " + ui("Editing: French") + " button. Modules add their own rows.</p>"
               "<p>The same window holds your <a href=\"#desk-words\">trigger and ignore words</a>, your <a href=\"#chats-quick\">quick replies</a> and the <a href=\"#chats-whisper-tabs\">whisper tab cleanup</a>.</p>"),
      ("ex", "Change the invite whisper from <code>hey {name}, inviting you for {service} - {price}</code> to <code>{name}: invite sent, {price}</code>. The line under the box shows how a customer reads it."),
      ("where", "<code>/bff texts</code> (also <code>/bff messages</code>), or Settings &gt; General &gt; " + ui("Edit every text the addon sends") + " &gt; " + ui("Open the texts") + "."),
      ("default", "Rows marked \"off unless ticked\" are off. The others are on."))

entry("chats-quick", "Quick replies and \"You often type\"",
      "Puts the short lines you type all day on buttons in the conversation window.",
      ("when", "You click a quick-reply button in a customer's chat window."),
      ("does", "<p>Sends that line to the customer: in party chat when they are in your group, whispered otherwise, or as chosen beside the typing line. The buttons are in the customer's language.</p>"
               "<p>The addon also counts the short lines you type to customers yourself. A line you have typed three times or more, and that is not a quick reply yet, is offered in the Texts window after " + ui("You often type:") + ". Up to three suggestions are shown. A click puts one in the first empty quick-reply box, or the last box if none is empty.</p>"),
      ("ex", "You keep typing <code>meet me at the bank</code>. It appears as a suggestion; one click makes it a quick-reply button."),
      ("where", "The Texts window, section " + ui("Quick replies") + ". An empty box removes its button."),
      ("default", "English: <code>omw</code>, <code>one sec</code>, <code>which city?</code>, <code>thanks!</code>, <code>trade me</code>, <code>come to me pls</code>."),
      ("limits", "Six quick replies per language. A window too small for two rows shows the first three."))

entry("chats-pacing", "Whisper pacing and long lines",
      "Keeps the addon inside the game's chat limits.",
      ("when", "The addon has several lines to send, or one line longer than the game accepts."),
      ("does", "Sends one line every 0.6 seconds, so a busy minute does not trip the game's flood limit. A line over 255 bytes goes out as several, cut between words and never inside a link, a colour code or a character."))

entry("chats-answers", "Answers to questions",
      "Answers a whispered question that comes without an order.",
      ("when", "Someone whispers you a price question such as \"how much?\" and nothing else. With the optional answers ticked: \"what do you sell\", \"where are you\" or \"can you do X\"."),
      ("does", "<p>Whispers one answer. For a price question that is your whole offer with prices. Each player gets at most one such answer every two minutes.</p>"),
      ("ex", chat("Otto whispers: <code>how much?</code>", "<span class=\"c-me\">To Otto: <code>hey Otto, portals to Stormwind / Ironforge (20s + tip if you like), water &amp; food (tips welcome) - whisper me what you need</code></span>")),
      ("where", "The Texts window: " + ui("When someone asks my prices") + ", " + ui("When someone asks what I sell (off unless ticked)") + ", " + ui("When someone asks where I am (off unless ticked)") + ", and the two " + ui("When someone asks whether I can do something &hellip;") + " rows."),
      ("default", "Price answer: on. The other answers: off."),
      ("limits", "Sent only at automation level 2 or 3 with the shop open. These answers are only ever whispers, and each counts as that customer's one whisper."))

entry("chats-queue-msgs", "Optional party lines and notices",
      "Extra lines you can switch on if you want the addon to say more.",
      ("does", "<p>Each of these is off until you tick it in the Texts window:</p><ul>"
               "<li>" + ui("When I start casting a portal") + ": <code>opening portal to {dest}</code> in party chat;</li>"
               "<li>" + ui("Their place in the queue when they join behind others") + ": <code>{name}, you're number {pos}, won't be long</code>, once;</li>"
               "<li>" + ui("When someone whispers a request while I am finishing an order") + ": <code>hey {name}, finishing an order, two minutes</code>, once per order, as their one whisper;</li>"
               "<li>" + ui("Invite for a returning customer who always wants the same thing") + ";</li>"
               "<li>" + ui("When a profession says their order is ready") + ".</li></ul>"),
      ("default", "All off. Without them the addon says nothing when a portal opens."))

entry("chats-language", "The customer's language",
      "Answers each customer in English or French.",
      ("when", "A request is read."),
      ("does", "Detects French from words in the line; everything else counts as English. The customer gets your text for that language."),
      ("where", "Settings &gt; Language &gt; " + ui("Customers are answered in") + ": " + ui("their language") + ", " + ui("always English") + " or " + ui("always French") + "."),
      ("default", "their language."))

entry("chats-thanks", "Thank-you after payment",
      "Says thanks once a customer has paid or tipped.",
      ("when", "A trade with money completes."),
      ("does", "Says <code>thank you!</code> in party chat after a short pause, so it does not read like a machine. Every customer who pays is thanked, even two who pay seconds apart. When another customer is in the group, the name goes in front, <code>Anna: thank you!</code>, so each knows it is for them."),
      ("where", "The Texts window, row " + ui("After they pay") + "."),
      ("limits", "The addon never asks for a tip, and nobody is marked unpaid for not tipping."))

entry("chats-whisper-tabs", "Whisper tab cleanup",
      "Closes the game's own temporary whisper tabs once they have gone quiet.",
      ("when", "The shop is open and a whisper tab has been quiet for the number of minutes you set."),
      ("does", "Closes that tab. Never a tab with unread messages, never the one you are typing in, never in combat."),
      ("where", "The Texts window, section " + ui("Whisper tabs") + ": tick " + ui("While the shop is open, close the game's whisper tabs that have been quiet for") + " and type the minutes."),
      ("default", "Off. 5 minutes."),
      ("limits", "This relies on parts of the game client that have not been confirmed on WoW Forever. If they are missing, nothing is closed."))

# ------------------------------------------------------------------------------------------------ Customers
section("customers", "Customers and earnings", "BFF", "t-core",
        "A card for everyone you deal with, how prices and payments work, and the record of what you earned.")

entry("cust-card", "Customer cards",
      "Keeps a card per customer that survives between sessions.",
      ("when", "First contact: you invited someone, or they whispered you for something."),
      ("does", "<p>Creates a card straight away, so the player can be found, noted, tagged and talked to before any money changes hands. The Customers tab lists everyone on the left and shows the selected card on the right: visits, total paid, first and last seen, their usual order, tags, " + ui("How I treat them") + ", " + ui("My note (shown on the Desk and in the chat window)") + ", and their payments.</p>"
               "<p>WoW Forever names have two words and the game does not always write them the same way (\"Anna\", \"Anna Stone\", \"Anna-Market\"). The addon matches a name in full first and then by its first word, so one player is one card and one conversation.</p>"),
      ("where", "The " + ui("Customers") + " tab. Buttons on a card: " + ui("Chat") + ", " + ui("Invite") + ", " + ui("Block") + ", " + ui("Delete") + " (click twice)."),
      ("limits", "At most 1,500 cards. Contacts who never bought, paid, or got a note or tag are removed on their own after two weeks."))

entry("cust-tags", "Tags and customer rules",
      "Labels on a card that can change the price or the place in the queue.",
      ("does", "<p>Seven tags. Five can be set by rule and are worked out again whenever something changes: " + ui("Regular") + ", " + ui("Big tipper") + ", " + ui("Guildmate") + ", " + ui("Friend") + ", " + ui("Slow payer") + ". Two are set by hand only: " + ui("Free of charge") + " and " + ui("Pays first") + ". A tag you set by hand sticks: a rule never changes it.</p>"
               "<p>A tag can carry a price deal: the normal price, nothing, or 10%, 20%, 25% or 50% less. A customer tagged " + ui("Free of charge") + " pays nothing.</p>"),
      ("ex", "Anna reaches three visits and gets " + ui("Regular") + " by rule. With " + ui("Customers I tagged 'regular' go first") + " on, she is served before strangers who asked earlier."),
      ("where", "Tags are set on the card. The rules are in the " + ui("Customer rules") + " dialog on the Customers tab: " + ui("Regular after this many visits") + ", " + ui("Big tipper when the average tip per visit is at least") + ", and the deal per tag."),
      ("default", "Regular after 3 visits. Big tipper from an average tip of 50s per visit."))

entry("cust-returning", "Returning customers",
      "Shows what you know about a player wherever you meet them.",
      ("when", "You hover a player anywhere in the game, or a known customer writes to you."),
      ("does", "Adds one line to the game's own tooltip: visits, total paid, tags, what they owe (in red) and whether they are blocked. The chat window and the Desk row show the same card details and your note."),
      ("ex", "With the optional greeting on, a customer whose last three visits were all a portal to Stormwind is invited with their usual order (\"Stormwind again?\")."),
      ("where", "The " + ui("Customer rules") + " dialog: " + ui("Show the customer card in player tooltips") + " and " + ui("Greet a returning customer with their usual order (\"Stormwind again?\")") + "."),
      ("default", "Tooltip line: on. Greeting with the usual order: off."))

entry("cust-block", "Blocking and unpaid orders",
      "Deals with a customer who leaves without paying a fixed price.",
      ("when", "A customer leaves your group while still owing a fixed price."),
      ("does", "<p>Prints \"Otto left owing 20s.\" and offers a choice: block them, " + ui("Not now") + ", or " + ui("They paid another way") + " (the debt is forgotten and nothing is added to your earnings). A blocked player's requests are never shown and they are never invited or answered.</p>"
               "<p>If a blocked player later pays what they owed, the addon asks whether to unblock them.</p>"),
      ("where", ui("Block") + " / " + ui("Unblock") + " on the customer's card. On a Desk row, Shift-click the remove button to never show that player again."),
      ("limits", "Only a fixed price can be owed. Tips are never chased, so on tips-only services nobody is ever marked as owing."))

entry("cust-pricing", "Pricing modes",
      "Each service has a pricing mode; the wording, the quote and the payment check follow from it.",
      ("does", "<table class=\"vals\"><thead><tr><th>Mode</th><th>The customer pays</th><th>They read</th></tr></thead><tbody>"
               "<tr><th scope=\"row\">Free</th><td>Nothing.</td><td><code>free</code></td></tr>"
               "<tr><th scope=\"row\">Tips only</th><td>Nothing; a tip is welcome.</td><td><code>tips welcome</code></td></tr>"
               "<tr><th scope=\"row\">Fixed price</th><td>The amount.</td><td><code>20s</code></td></tr>"
               "<tr><th scope=\"row\">Price + optional tip</th><td>The amount; a tip on top is welcome.</td><td><code>20s + tip if you like</code></td></tr>"
               "<tr><th scope=\"row\">Their materials, tips only</th><td>Brings the materials; a tip is welcome.</td><td><code>your mats, tips welcome</code></td></tr>"
               "<tr><th scope=\"row\">Their materials + my fee</th><td>Brings the materials and pays the amount.</td><td><code>your mats + 50s</code></td></tr>"
               "<tr><th scope=\"row\">My materials + my fee</th><td>Your material cost plus the amount.</td><td><code>my mats: 4g 50s</code></td></tr></tbody></table>"
               "<p>" + ui("pay first") + " on: the customer pays before being served. Off: you serve first and the one-key bar offers the trade after.</p>"
               "<p>" + ui("Say the price my way:") + " replaces the addon's wording with your own for the language you play in. Write <code>{price}</code> where the amount should go.</p>"),
      ("ex", "Type <code>20s, tips welcome :)</code> and customers read that instead of <code>20s + tip if you like</code>."),
      ("where", "Settings &gt; What I sell, per service. Amounts are typed in three fields: gold, silver and copper. Modules can add a price per item: per city and rank (Mage), per enchant, per recipe."),
      ("default", ui("Tips only") + " for a new service."),
      ("limits", "Not every mode is offered for every service; each module lists the modes that make sense for it."))

entry("cust-quote", "One quote per visit",
      "Gives a customer one price for everything they ordered and keeps it for that visit.",
      ("when", "A customer is accepted."),
      ("does", "Works out the price of every line and says it as one phrase: a single wording when all lines are one kind of service, a short list otherwise. The quote stays what it was even if you change your price list while they are on their way. A line whose item changes afterwards (another city, another enchant) is quoted again."))

entry("cust-payment", "Payments checked against the price",
      "Records what each trade brought in and compares it with what was due.",
      ("when", "A trade completes. Nothing is counted before that."),
      ("does", "<p>Records what each side handed over. The money is divided over the lines of the ticket in order, each line up to what it still costs; what is left over is the tip. The result is one of:</p>"
               "<table class=\"vals\"><tbody><tr><th scope=\"row\">Paid</th><td>The required part is covered. Anything on top is a tip.</td></tr>"
               "<tr><th scope=\"row\">Short</th><td>Less than required. This is the only result that counts as unpaid.</td></tr>"
               "<tr><th scope=\"row\">Tipped</th><td>Nothing was required and something came.</td></tr>"
               "<tr><th scope=\"row\">None</th><td>Nothing was required and nothing came. Fine, never chased.</td></tr></tbody></table>"
               "<p>One trade can settle a whole mixed order, and a tip that arrives after the portal is still added to that visit.</p>"),
      ("ex", "Anna owes 20s for a portal and trades 50s. The addon prints \"Anna paid 50s.\", books 20s to the portal and 30s as a tip."))

entry("cust-guards", "The lowered-money warning",
      "Warns you, and only you, when a customer lowers the money they offer in a trade window.",
      ("when", "A trade window is open and the money on their side goes down."),
      ("does", "<p>Shows a red line above the trade window and a raid-warning style text when the lower amount stays for a moment (typing a price passes through smaller ones), and at once when they accept with it. Changes to the materials give no warning: what they put in is counted, and what is missing is on the " + ui("Materials") + " tab of their window.</p>"),
      ("ex", chat("<code>Otto lowered the gold: 5s, it was 20s.</code>")),
      ("where", "The " + ui("Customer rules") + " dialog on the Customers tab, one tick box."),
      ("limits", "Nothing is ever said to the customer, and the addon never accepts or cancels a trade for you."))

entry("cust-earnings", "The Earnings tab",
      "Shows what came in, per payment, per order, per service and per day.",
      ("does", "<p>The top of the tab shows what came in today, this week and in total, and what is left after costs. Under it, " + ui("Show") + " switches between five views. The tab opens on the business analysis.</p>"
               "<table class=\"vals\"><tbody><tr><th scope=\"row\">Payments</th><td>Every payment with the customer and how it divides over the services. Click one to open the conversation.</td></tr>"
               "<tr><th scope=\"row\">Business analysis</th><td>For the last 7, 30 or 120 days: income, costs, profit and margin, the change against the days before, average payment, profit per day worked and per hour the shop was open. A profit and loss graph day by day (income in green above the line, costs in red below, a white mark for the day's profit), profit by service, best sellers, the best weekdays and hours, returning customers and what unpaid orders left on the table.</td></tr>"
               "<tr><th scope=\"row\">Orders</th><td>Every finished order with its outcome: served, paid, unpaid or dismissed.</td></tr>"
               "<tr><th scope=\"row\">Breakdown</th><td>Money by service, by city or item, or by hour of the day. A tip is shared between the services of its trade.</td></tr>"
               "<tr><th scope=\"row\">Days</th><td>The last 30 days, with costs taken off for the net.</td></tr></tbody></table>"
               "<p>Costs are the runes you used and the materials you supplied. A " + ui("Session goal") + " shows how far you are towards an amount you type in gold.</p>"),
      ("where", "The " + ui("Earnings") + " tab. To take a payment out of the books (a refund, or a trade that was not a sale), right-click it twice."),
      ("default", "No session goal."),
      ("limits", "The last 500 payments are kept, and per-day totals for four months. The analysis only knows the costs the addon books itself: a rune for each portal sold and the enchanting materials you supplied. Time with the shop open is counted from version 0.4.0 on."))

entry("cust-export", "Search, sort, export and import",
      "Finds a customer and moves the customer list between accounts as text.",
      ("does", "<p>The Customers tab has a " + ui("Search a name") + " box, a " + ui("Sorted by") + " list and a filter by tag.</p>"
               "<p>" + ui("Export customers") + " gives the list as text to copy with Ctrl+C. " + ui("Import customers") + " reads pasted text: a new name gets a card, a known one keeps the larger totals, tags and blocks are added, and your own note is kept. Importing the same text twice changes nothing. The result is printed as \"Imported: 4 new, 2 merged, 0 skipped.\"</p>"),
      ("limits", "Import reads every field as text or as a number. Nothing in the pasted text is ever run."))

# ------------------------------------------------------------------------------------------------ Adverts
section("adverts", "Adverts", "BFF", "t-core",
        "The line you post in Trade to find customers: written by you, filled in by the addon, sent only by your click.")

entry("ads-list", "My adverts",
      "A list of up to eight adverts, each with a name and an Active switch. The active ones take turns.",
      ("when", "You click " + ui("Advertise (next in turn)") + ", the Desk's Advertise button, or your own macro. Each click sends the active advert whose turn it is, then the turn moves on."),
      ("does", "<p>The left side of the Adverts tab lists your adverts. Each row shows the advert's name, its channel, and whether it is " + ui("ACTIVE") + " or " + ui("resting") + ". The tick in front of a row switches it between the two. Click a row to open that advert in the builder on the right.</p>"
               "<p>A resting advert is kept but never sent. An active advert about something you are not selling right now waits by itself. The advert that goes next is marked \"next\".</p>"
               "<p>" + ui("+ New advert") + " adds one. The first time you open the tab, one advert is made for you so there is something to look at.</p>"),
      ("ex", "You keep a portal advert, an enchanting advert and one for a single sword. Tonight you rest the sword advert. Each click on Advertise now sends the portal advert, then the enchanting advert, then the portal advert again."),
      ("where", "The " + ui("Adverts") + " tab, section " + ui("My adverts") + "."),
      ("default", "One advert, active, sent in Trade."),
      ("limits", "Eight adverts at most. An advert is only ever sent by your own click or key press; the game does not let an addon post in public channels on a timer."))

entry("ads-builder", "The advert builder",
      "Builds the words of an advert from five choices, so you do not have to write it.",
      ("does", "<p>The right side of the Adverts tab is the builder for the advert picked in the list:</p>"
               "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">1. It starts with</th><td>WTS, Selling, Offering, Open now:, or nothing.</td></tr>"
               "<tr><th scope=\"row\">2. It advertises</th><td>" + ui("Everything I sell") + ", or one or more of the things you sell (Mage, Enchanting, Professions), or " + ui("Only links") + ". What you tick is filled in with your prices and follows what is switched on at the Desk.</td></tr>"
               "<tr><th scope=\"row\">3. Links in it</th><td>" + ui("My Enchanting book") + ", " + ui("My starred enchants") + ", and single items (see <a href=\"#ads-items\">Adverts for single items</a>).</td></tr>"
               "<tr><th scope=\"row\">4. It ends with</th><td>/w me, whisper me what you need, PST, tips welcome, /w me, or nothing.</td></tr>"
               "<tr><th scope=\"row\">5. It is sent in</th><td>Trade, General, Say or Yell.</td></tr></tbody></table>"
               "<p>" + ui("Name:") + " is a name for you only; customers never see it. The large button at the top right switches the advert between " + ui("ACTIVE") + " and " + ui("resting") + ". " + ui("Duplicate") + " copies the advert, " + ui("Delete") + " removes it.</p>"
               "<p>" + ui("Or write it yourself:") + " holds the words the choices made. Type there to write your own; the advert is then marked as written by hand, and any choice above builds it again from the choices.</p>"),
      ("ex", "<p>Starts with WTS, advertises everything, ends with /w me, for a mage selling portals and water:</p>" +
             chat("<span class=\"c-me\">[Trade] You: <code>WTS portals to Stormwind / Ironforge (20s + tip if you like), water &amp; food (tips welcome) - /w me</code></span>")),
      ("where", "The " + ui("Adverts") + " tab."),
      ("limits", "The Enchanting links need the Enchanting module. In a French client the beginnings and endings are offered in French."))

entry("ads-items", "Adverts for single items",
      "Puts the link of one thing you make into an advert: a sword, a bag, an enchant.",
      ("when", "You click " + ui("+ An item I make...") + " in the builder, or shift-click any item or recipe (in your bags or a profession window) while the Adverts tab is open."),
      ("does", "<p>" + ui("+ An item I make...") + " lists your professions, then their recipes, 18 at a time. The item you pick is added to the advert as a link. Up to four items fit in one advert; " + ui("Remove the last item") + " takes one out.</p>"
               "<p>Tick " + ui("Only links") + " in step 2 for an advert that names just the item, without the rest of what you sell.</p>"),
      ("ex", "<p>A blacksmith keeps one advert per weapon, each active, and they take turns with the general advert:</p>" +
             chat("<span class=\"c-me\">[Trade] You: <code>Selling [Thorium Greatsword] - PST</code></span>")),
      ("where", "The " + ui("Adverts") + " tab, step " + ui("3. Links in it") + "."),
      ("limits", "The recipe list comes from the Professions and Enchanting modules, so open your profession window once first."))

entry("ads-preview", "People will read",
      "Shows the advert exactly as it will be posted.",
      ("does", "<p>Under the builder, " + ui("People will read:") + " shows the filled-in text of the advert you are building, its length, and what it has brought in. " + ui("Send this one now") + " sends that advert whatever the turn. After any send the buttons count down " + ui("Wait <i>N</i> s") + " for 30 seconds, during which another click does nothing.</p>"
               "<p>The advert is built from what is true at that moment: the portals you can open, your prices, the services that are switched on. A service that is off or out of stock is not in it.</p>"),
      ("limits", "With nothing to sell the addon prints \"Nothing to advertise: no service is ready.\" and sends nothing. If you are not in the chosen channel it prints that the advert was not sent."))

entry("ads-macro", "Advertise from your action bars",
      "A macro that sends the next active advert, to put on any action bar or key.",
      ("when", "You click the macro or press its key."),
      ("does", "<p>" + ui("Button for my bars") + " makes a macro named \"BFF Ad\" and puts it on your cursor: drop it on an action bar. The macro's text is <code>/bff ad</code>, so you can also write that line in a macro of your own.</p>"),
      ("where", "The " + ui("Adverts") + " tab, under the list. Or type <code>/bff ad</code>."),
      ("limits", "The macro cannot be made during combat, and a free macro slot is needed. The 30-second wait between adverts still applies."))

entry("ads-fit", "Fitting in one chat line",
      "Keeps an advert within the 255 bytes the game accepts in one line.",
      ("when", "While you type, and when the advert is sent."),
      ("does", "Shows a count under the advert you are building, for example \"187 of 255\". When the filled-in text is too long, the last items of the offer are dropped one by one, then the last links; a link is never cut. The count then says how many pieces were left out to fit. A long advert in your own words that still does not fit is sent as several lines, and the count says how many."),
      ("limits", "A link counts with its hidden code, so an advert with many links fills up faster than it looks."))

entry("ads-results", "What an advert brought in",
      "Counts the requests that follow each advert.",
      ("when", "A new request arrives within three minutes of an advert."),
      ("does", "Credits the request to that advert. Under " + ui("People will read:") + " the tab shows how often the advert was sent and how many requests followed, for example \"sent 4, requests after 3\"."),
      ("limits", "Changing an advert's words starts its count again: the numbers belong to a text. The count cannot tell whether a request really came from the advert."))

entry("ads-market", "The market panel",
      "Shows when people ask, on which day and at what hour, what they ask for and whether you have it, and who else is selling.",
      ("does", "<ul>"
               "<li><b>Requests by hour of the day</b>, as gold bars, with the busiest hour.</li>"
               "<li><b>When to open: by day and hour</b>: a grid of the seven days by 24 hours. Each day is shaded against its own busiest hour, which is the brightest cell and is written at the end of the row. Hover a day for its total; click a day and the bars above show that day alone, click it again for all days. The three busiest hours of the week are named under the grid.</li>"
               "<li><b>Asked most, you have it</b> (green) and <b>Asked most, you don't have it</b> (red): six rows each, with how often. A recipe you know and lack the materials for counts as yours. A request that names nothing (\"LF enchanter\") is in neither list.</li>"
               "<li><b>Asked elsewhere, last hour</b>: what sellers with the addon heard in other zones.</li>"
               "<li><b>Invites, last 7 days</b>: how many invitations were sent, how many joined, how many were already in a group (and how many of those were invited at once, within a second of their line), how many declined. All services together.</li>"
               "<li><b>Other sellers</b> seen advertising in the last 15 minutes, with the lowest and highest price they quoted per service.</li>"
               "</ul><p>The button at the top right steps through your services; every view follows it.</p>"),
      ("where", "The " + ui("Market") + " button on the Desk, " + ui("Demand by hour") + " at the bottom of the Adverts tab, or <code>/bffmarket</code>."),
      ("limits", "<p>Your numbers are the requests your own addon heard while you were logged in, with the shop open or closed, kept for 30 days. A request for a service you switched off is counted too, once per person and thing in ten minutes.</p><p>What other sellers report from other zones is kept as well, apart from yours and never added to them: it shows as thin blue lines over the hourly bars, each at its own scale. Two sellers in one city hear the same chat, so the highest count is kept, not the sum. Other sellers' adverts are kept for the session only.</p>"))

entry("ads-materials", "Material deals and stock targets",
      "Find Trade sellers for shortages and buyers for spare materials, even with the shop closed.",
      ("where", ui("Market") + " &gt; " + ui("Material deals") + " or <code>/bff mats</code>. Enable Trade in Settings &gt; Listening."),
      ("does", "Under " + ui("Stock targets") + ", shift-click an item or enter its ID and the amount to keep. Zero removes a target. BFF sets aside customer materials and supplies for accepted orders, then keeps the larger of your target and enchanting shopping list. " + ui("Trade matches") + " shows single-item WTB and WTS posts. " + ui("Whisper") + " opens an empty whisper. Turn on " + ui("Match alerts") + " for local notices."),
      ("ex", "With 50 Illusion Dust, 5 held for a customer, 10 needed for orders and a target of 20, you can spare 15. For <code>WTB 100 Illusion Dust 40s each</code>, BFF compares the price for those 15."),
      ("limits", "Up to 80 offers in memory for 15 minutes. " + ui("Better than AH") + " requires an explicit unit price and a better deal than Auctionator’s last scan, before fees. Check the price and quantity with the player. The assistant never sends messages or trades."))

entry("ads-network", "Sellers helping sellers",
      "Copies of the addon pass on requests they cannot serve, and share what is being asked for.",
      ("when", "Someone whispers you for a thing you cannot do, for example a portal you have not learned, and another seller with the addon is in your zone with the shop open and able to do it. When they name it only after your addon asked which one (\"LF enchanter\", then \"demonslaying\"), they are not passed on by themselves, because they may take the closest one you offer: they are listed under Activity, with a button to pass them on."),
      ("does", "<p>The buyer gets your usual short \"sorry\". In the background your addon asks the others who can, and hands the request to one who answers: a member of your <a href=\"#ads-community\">community</a> first, then a favourite, then the first to answer, never a seller you blocked. It appears on that seller's Desk, and their addon invites or whispers by their own settings, with one line such as \"hey Nora, Mara told me you need a portal to Darnassus\".</p><p>Every five minutes each addon also shares counts of what was asked for around it. The market panel shows what was asked in other zones in the last hour.</p>"),
      ("where", ui("Settings") + " &gt; " + ui("Automation") + " &gt; " + ui("Work with other BFF sellers") + ", on by default. The " + ui("Community") + " tab lists the sellers and who passed whom."),
      ("limits", "The addons talk through a hidden chat channel; nothing shows in anyone's chat. Sent: the service asked for, your zone, your class, what you sell and whether your shop is open, whether you teleport to customers in other cities, counts (requests, customers you passed on this week, thanks received), a fingerprint of each of your communities, the names of those you list (<a href=\"#ads-community\">the list of communities</a>), and the one buyer's name to the one seller who takes them. Never sent: prices, earnings, conversations, your customer list. A referral is a favour: nothing is owed and nothing is tracked as a debt. Only requests whispered to you are passed on, and only within one zone."))

entry("ads-community", "Communities of sellers",
      "Sellers you trust, as one group: customers you cannot serve go to them first, and theirs come to you.",
      ("when", "You open the " + ui("Community") + " tab. Other sellers appear there once their addon says hello on the hidden channel, every five minutes."),
      ("does", "<ul>"
               "<li><b>Found or join a community</b> by typing its name, or pick one under " + ui("Communities") + ". Everyone who typed the same name is a member. Its emblem is made from the name: every member sees the same one.</li>"
               "<li><b>Communities</b>: the list of communities to join. Each row has the emblem, the name, how many members and how many are online, what they sell, and " + ui("Join") + " (with three already, it asks which one to leave). Yours are under them. A community is listed while one of its members lists it, which is the default: its name then goes out on the channel. " + ui("Options") + " &gt; " + ui("Show … in the list of communities") + " keeps yours off the list: only a fingerprint of the name goes out, and only who knows the name can join.</li>"
               "<li><b>Up to three communities.</b> They sit in a row at the top of the tab, in order: customers you cannot serve go to members of the first one first, then of the second, then the third. " + ui("Options") + " &gt; " + ui("First choice for my customers") + " moves one to the front; " + ui("+ Join another") + " adds one. An invitation while you are in three asks which one to leave for it.</li>"
               "<li><b>Teleports</b>: a mage can tell the others they teleport to customers in other cities (" + ui("Options") + " &gt; " + ui("I teleport to customers in other cities") + "). Their row says " + ui("teleports") + ", so do the menus for passing a customer on, and the list of communities counts them. Most sellers cannot go to another city quickly, so it is worth knowing.</li>"
               "<li><b>Invite</b> a seller who is online, or anyone by name: their addon asks them whether to join. The name goes to that seller alone.</li>"
               "<li><b>Members</b>: who is online and where, whether their shop is open, what they sell (as icons), how many customers they passed on this week, the thanks they received, and how many customers passed between you. A click whispers them, passes them a customer you could not serve, or marks them as a favourite or blocked.</li>"
               "<li><b>What we cover</b>: one chip per service the members sell, green while one of them is online, and the services nobody sells yet: worth inviting a seller for. <b>Most helpful this week</b> ranks the members by customers passed on.</li>"
               "<li><b>Activity</b>: the whispers you could not serve in the last hour, each with " + ui("Pass on") + "; customers passed each way, with " + ui("Thank") + "; thanks; members joining and leaving; invitations, with " + ui("Join") + ".</li>"
               "<li><b>Other sellers</b>: everyone else met, with a star for favourites, and block, invite or forget on a click. " + ui("Add a favourite:") + " takes a name you know but have not met here yet.</li></ul>"
               "<p>When a customer another seller sent you pays, your addon thanks that seller by itself, once: one line in their chat says you served the customer.</p>"),
      ("ex", chat("<span class=\"c-note\">In Mara's chat, after Anna paid Elara: <code>Elara served Anna and thanked you.</code></span>")),
      ("where", "The " + ui("Community") + " tab. Its " + ui("Options") + " button, for the community shown: " + ui("First choice for my customers") + ", " + ui("Show … in the list of communities") + ", leave it, " + ui("I teleport to customers in other cities") + " (mages), " + ui("Only members and favourites get my customers") + ", " + ui("Thank by itself when a sent customer pays") + "."),
      ("default", "No community. A community you found or join: in the list. Teleporting to other cities: off. Thank by itself: on. Only members and favourites: off."),
      ("limits", "Three communities per character. The list shows communities a member listed in the last week; a blocked seller's are left out. Invitations last half an hour and only reach sellers who use the addon. A customer passed on by hand is taken only by a seller who has you in their community or favourites, and their addon invites or whispers the customer by its own settings. The other members' figures are what their addon last said: at most five minutes old while they are online."))

# ------------------------------------------------------------------------------------------------ Mage
section("mage", "Mage", "BFF_Mage", "t-mage",
        "Portals, teleports, conjured water and food. Active for a mage character.")

entry("mage-reading", "Reading portal requests",
      "Works out which city a customer wants from the way players really write.",
      ("does", "<p>Knows the cities by name, by short form (SW, IF, Darn, Org, UC, TB) and by common typos, and many spellings of \"portal\" (port, tp, prt, protal, portail&hellip;). Then:</p><ul>"
               "<li><strong>Where they are is not where they go.</strong> A city after \"from\", \"in\", \"at\" or \"near\" is where the player stands: \"i am at sw\" asks for nothing in Stormwind.</li>"
               "<li><strong>A route.</strong> When two cities are joined by a dash, \"to\" or \"&gt;\", the first is where they are and the last is where they want to go.</li>"
               "<li><strong>A choice.</strong> \"SW or IF\" means either will do: the addon picks one you can open, and not the city you are standing in.</li>"
               "<li><strong>No city.</strong> The request is listed as \"Portal?\" and the customer is asked where to, with the list of cities you can open.</li>"
               "<li><strong>Not for a mage.</strong> Lines about summons or a warlock are ignored.</li></ul>"),
      ("ex", chat("[Trade] Otto: <code>port SW - Darn</code>") + "<p>Read as a portal to Darnassus, from a player standing in Stormwind.</p>" +
             chat("Anna whispers: <code>portal pls</code>", "<span class=\"c-me\">To Anna: <code>hey Anna, where to? (Stormwind, Ironforge) - tips welcome</code></span>")),
      ("where", "The \"where to\" texts are " + ui("When they did not say which city") + " and " + ui("In the group, when I still need the city") + " in the Texts window."),
      ("limits", "A whisper is read loosely, but it still has to look like a request: a short line, an asking word or a question, or a portal word next to a city."))

entry("mage-tab", "The Mage tab",
      "A board of every portal, teleport and conjure spell with whether you can cast it now.",
      ("does", "<p>Lists " + ui("Portals") + ", " + ui("Teleports (yourself only)") + " and " + ui("Conjuring") + " with the <a href=\"#desk-verdict\">verdict</a> for each, and a line such as \"Level 43 mage. Next portal: Darnassus at level 50.\" The tab also holds " + ui("Stock I keep ready") + ", the " + ui("Conjure plan") + ", " + ui("Supply options") + " and " + ui("Next to learn") + ".</p>"
               "<p>A request for a portal you cannot open is still listed, with the reason. A player who whispers for it gets one short answer and no invite.</p>"),
      ("where", "The " + ui("Mage") + " tab. " + ui("Bar and extras&hellip;") + " there, or <code>/magebff</code>, opens the mage options."))

entry("mage-bar", "The portal bar",
      "The mage's own action bar: one button per city, plus conjuring.",
      ("does", "<p>One button per city: left click casts the portal, right click casts your own teleport. Also the best water and food rank you know, the mana gem, " + ui("Advertise") + " and " + ui("Find me") + ". The bar stays visible in combat. Each city can also be cast from a key binding.</p>"),
      ("where", "<p>Mage options (<code>/magebff</code>, or right-click the bar's grip), section " + ui("Action bar") + ": " + ui("Show the bar") + ", " + ui("Lock it in place") + ", " + ui("Vertical") + ", " + ui("Hide it while the shop is closed") + ", " + ui("Show spells I have not learned") + " (greyed, with the reason in the tooltip), " + ui("Rows") + ", " + ui("Size") + ". <code>/magebff bar</code> shows or hides it.</p>"),
      ("default", "Shown, one row, horizontal, unlocked. Spells you have not learned are not shown."),
      ("limits", "The buttons are secure, so their spells cannot change during combat. A change waits for the end of the fight. This bar is separate from the <a href=\"#desk-bar\">one-key bar</a>."))

entry("mage-shared", "Shared portals",
      "Serves several customers for the same city with one portal and one rune.",
      ("when", "Two or more customers in your group wait for the same portal."),
      ("does", "<p>Lists the cast once and offers the portal straight away; each customer pays afterwards, as with a portal for one.</p><p>With the setting below ticked and a fixed price, the one-key bar first opens a trade with each of them in turn (\"Collect 20s from Anna\", with a count such as \"1 of 3 paid\") and only offers the portal when all have paid. " + ui("Open anyway") + " stops waiting and offers the portal now; whoever has not paid is marked as owing.</p>"
               "<p>A customer who joins while the portal is still open is covered by it and needs no second cast. See <a href=\"#desk-missed\">a portal the customer missed</a>.</p>"),
      ("ex", chat("<span class=\"c-me\">[Party] You: <code>20s each before the Stormwind portal please, I'll trade you one by one</code></span>")),
      ("where", "Settings &gt; Automation &gt; " + ui("Collect the price from everyone before a shared portal") + " (under More options). The party line is " + ui("Before a portal several people share") + " in the Texts window. Pay first or after is set per service with " + ui("pay first") + "."),
      ("default", "Collect first: off. Customers are often scattered across the city, and waiting for every one of them holds the portal up."))

entry("mage-clock", "The portal clock",
      "A small timer for the portal you just opened.",
      ("when", "You open a portal."),
      ("does", "Counts down the one minute the portal stays open and lists the group members who asked for that city and are still next to you (\"Still here: Otto\"). When they are all gone it says \"Everyone who asked has left.\" The " + ui("Nudge") + " button says one short line in party chat that the portal is closing, with the names of those still here."),
      ("where", "Mage options, section " + ui("Find me and portal clock") + ": " + ui("Show the portal clock") + ". Drag the clock to move it."),
      ("limits", "The nudge is only said when you click it."))

entry("mage-runes", "Rune count and vendor restock",
      "Tracks your Runes of Portals and Runes of Teleportation, and can buy more.",
      ("when", "Your bags change, or you open a vendor who sells runes."),
      ("does", "<p>Shows both counts on the portal bar and the Mage tab. At three runes or fewer it prints a warning such as \"Only 2 Runes of Portals left.\", and at none \"You are out of Runes of Portals.\" With no rune, a portal request gets the verdict " + ui("No reagent") + " and is not served. Each rune used for a customer is booked as a cost, so Earnings can show the net.</p>"
               "<p>With restock on, opening a vendor who sells them buys runes up to your target counts and says what it bought.</p>"),
      ("where", "Mage options, section " + ui("Vendor restock") + ": " + ui("Buy runes when a vendor sells them") + ", " + ui("Runes of Portals to keep") + ", " + ui("Runes of Teleportation to keep") + ", " + ui("Gold limit per visit") + ". <code>/magebff restock</code> buys now while a vendor is open."),
      ("default", "Restock off. Targets when on: 20 Runes of Portals, 10 Runes of Teleportation, at most 5 gold per visit."),
      ("limits", "Never spends more than the gold limit in one visit. The price is read from the vendor, not assumed."))

entry("mage-supply", "Water and food requests",
      "Reads amounts and levels, and conjures the rank the customer can actually use.",
      ("does", "<p>Water and food are separate services with their own switch and price, priced per stack. From a request the addon reads:</p><ul>"
               "<li><strong>Amounts.</strong> \"2 stacks\", \"3 piles\" and \"2x stack\" are stacks. A bare number is items: \"40 water\" is two stacks.</li>"
               "<li><strong>Levels.</strong> \"lvl 45\", \"level 45\" or \"niveau 45\" is the customer's level, not an amount.</li></ul>"
               "<p>When the customer's level is known, the conjure button casts the best rank that level can drink or eat. A level 20 customer cannot use level 45 water.</p>"),
      ("ex", chat("[Trade] Anna: <code>lvl 45 need 2 stacks water</code>") + "<p>Two stacks of water, of the best rank a level 45 character can drink.</p>"),
      ("limits", "An order is capped at 60 stacks."))

entry("mage-stock", "Stock and the conjure plan",
      "Keeps water and food ready, and plans the casts for the orders on their way.",
      ("when", "Nobody is waiting to be served and you hold fewer stacks than your target, or orders are on their way."),
      ("does", "<p>The one-key bar offers \"Conjure water for stock (1 of 2 stacks)\". The " + ui("Conjure plan") + " on the Mage tab shows the casts needed per kind (ordered, for stock, in bags), the mana needed against what you have, and the free bag slots. If mana does not cover the next cast the bar says to drink first; if the bags are full it says so.</p>"),
      ("where", "The Mage tab, " + ui("Stock I keep ready") + ": click a button for more stacks, right-click for fewer, 0 for never."),
      ("default", "Water: 2 stacks. Food: 1 stack."),
      ("limits", "0 to 6 stacks per kind. One cast is counted as one stack."))

entry("mage-big", "Orders larger than one trade",
      "Hands a big water or food order over across several trades.",
      ("when", "An order is larger than the six stacks one trade can carry."),
      ("does", "Puts up to six stacks in each trade and keeps the count, shown as \"6 of 20 given\". The line stays open until every stack has been handed over, whether that takes one trade or four. If your bags are full with something to hand over, the hand-over comes first because it makes room."),
      ("limits", "At <a href=\"#set-automation\">automation level 3</a> the stacks are placed in the trade window for you; otherwise the bar offers a button for it."))

entry("mage-prices", "Own prices per city and per rank",
      "Sets a different price for one city or one water or food rank.",
      ("does", "An amount typed for a city or a rank replaces the service's normal price for that item. Empty means the normal price; 0 means free."),
      ("ex", "Portals cost 20s, but you type <code>1g</code> for Darnassus."),
      ("where", "Mage options, section " + ui("Own prices") + ". Write <code>50s</code>, <code>1g 20s</code> or <code>0</code>. Water and food are per stack, by rank."))

entry("mage-extras", "Supply options",
      "Three optional behaviours for water and food.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">Raid supply: free for my guild and raid</th><td>Water and food cost nothing for members of your guild or raid who are in your group. Each player gets a share per session, so one player cannot empty you.</td></tr>"
               "<tr><th scope=\"row\">Gift for a big tip</th><td>A customer in your group who tips a set amount or more gets extra stacks: in the same trade when the addon fills trades for you, in the next one otherwise.</td></tr>"
               "<tr><th scope=\"row\">Warn me when I log out holding conjured stock</th><td>Conjured water and food disappear after 15 minutes logged out. The warning is printed when the logout countdown starts.</td></tr></tbody></table>"),
      ("where", "The Mage tab, " + ui("Supply options") + "."),
      ("default", "Raid supply: off (share of 2 stacks each). Gift: off (2 stacks for a tip from 1g). Logout warning: on."))

entry("mage-findme", "Find me",
      "Tells your group where you are standing.",
      ("when", "You click " + ui("Find me") + " on the portal bar or type <code>/magebff find</code>."),
      ("does", "Puts a raid marker on your head and says your zone and subzone in party chat, with a map pin when the client has them and coordinates otherwise."),
      ("where", "Mage options, section " + ui("Find me and portal clock") + ": " + ui("Marker") + ", " + ui("Add a map pin to the line") + ", " + ui("Give my place to the invite whisper as {where}") + "."),
      ("default", "Map pin: on. Place in the invite whisper: off."),
      ("limits", "Never automatic. You must be in a group, and in a raid only the leader or an assistant can set a marker. The map pin is <a href=\"#wip\">not yet tried in the game</a>."))

entry("mage-guide", "Mage guide and what to learn next",
      "A reference of conjure ranks for WoW Forever, and a reminder when a new spell is available.",
      ("does", "<p>The " + ui("Mage guide") + " tab lists every rank of " + ui("Conjured water") + " and " + ui("Conjured food") + " with the level you learn it at and the level a customer needs to use it, the " + ui("Mana gems") + ", and optional things " + ui("Worth collecting") + " with where each comes from. Green rows you have; grey rows are not at your level yet. A click on a row gives its Wowhead link to copy.</p>"
               "<p>" + ui("Next to learn") + " on the Mage tab says what comes next, for example \"Portal: Darnassus in 3 levels\". On level-up the addon prints what your trainer can now teach.</p>"),
      ("where", "Mage options: " + ui("Tell me what the trainer has on level up") + "."),
      ("limits", "An addon cannot open a web page, so links are given as text to copy."))

# ------------------------------------------------------------------------------------------------ Enchanting
section("enchanting", "Enchanting", "BFF_Enchanting", "t-ench",
        "Enchant orders matched against your own recipe book. Active for a character that knows Enchanting.")

entry("ench-book", "Reading your Enchanting book",
      "Learns which enchants you can cast from your own profession window.",
      ("when", "You open your Enchanting book. A recipe you learn from the trainer or a formula is added at once, book open or not."),
      ("does", "Saves your recipes per character, with their reagents, so requests are matched with the book closed. Recipes are added and refreshed, never removed. The addon prints how many it read, for example \"BFF read 42 enchants from your Enchanting book.\" Rods, wands and oils are left out: only enchants put on an item are a service."),
      ("where", "Open the book once. Until then the Enchanting tab says \"Open your Enchanting book once so BFF can read your recipes.\""),
      ("limits", "What you can cast always comes from your own book. The addon carries a list of the classic enchant names only so it can name an enchant you have not learned when someone asks for it."))

entry("ench-matching", "Matching a request to an enchant",
      "Reads a request into slot, effect, tier and number, and finds the recipe that fits.",
      ("does", "<p>A recipe name such as \"Enchant Bracer - Greater Strength\" and a request such as \"+7 str bracer\" are read the same way, so they can be compared whatever the wording. The matcher handles short tier forms (\"gr str\", \"sup striking\"), enchants known by their own name (\"WTB crusader\"), linked enchants, and a number that is money rather than a stat. English and French.</p>"
               "<p>When nothing fits exactly, the nearest recipe is offered as a guess and marked with a \"?\" until you take it or they say yes (see <a href=\"#desk-guess\">when only a guess fits</a>). A request for an enchant that names no specific one is listed as \"has not said which\" and the customer is asked.</p>"
               "<p>The list of enchants is WoW Forever's own, 179 of them, including necklaces, off-hand items and the enchants plain vanilla lacks. A misspelt word (\"agily\", \"strenth\", \"firy\") is still understood, and so are the short strengths (\"inf\", \"lsr\", \"gr\", \"sup\", \"maj\"). A piece nobody can enchant (a ring, a helm) never matches the same enchant on another piece, and a named enchant you do not have (Boots - Speed when you only know Minor Speed) invites nobody. When they name the piece and the stat but no strength (\"stam on boots\"), that is an order for the strongest you have, and the invite links it. One stat for two pieces (\"stam to chest and boots\") is two orders.</p>"
               "<p>A whisper to you needs no word like \"enchant\": a short one that names a piece, a stat and how strong (\"superior stam chest\", \"+8 stam chest\") is an order, and so is a longer one asking for several (\"can i get superior stam for chest, advanced mining for gloves? ive got the mats\"). A greeting, where they stand, their materials and the tip do not count towards its length: \"yo fiery, im at if\" is an order. Talk is not: \"nice fiery on that axe\", \"i already have crusader\".</p>"
               "<p>Other words for the same thing are known: dex for agility, back for the cloak, wrist for the bracers, hands for the gloves, feet for the boots. \"Back\" counts only beside a stat or an enchant, so \"im back\" and \"port back to sw\" stay what they are.</p>"
               "<p>The name the game gives an enchant is enough in a whisper, without the piece and with a typing mistake: \"hey, can you do supewrior impact?\" is Superior Impact, which exists for two-handers only. When several pieces can have it (\"greater strength\") and you have it for some, the customer is asked which piece, and \"bracers pls\" is then the whole answer.</p>"),
      ("ex", chat("[Trade] Otto: <code>LF enchanter +7 str bracer</code>") + "<p>Matched to Enchant Bracer - Greater Strength, if it is in your book.</p>"),
      ("limits", "Lines that sell or recruit, and lines about buying a formula, materials or a rod, or about disenchanting, are not read as enchant requests."))

entry("ench-orders", "Enchant orders",
      "Tracks the enchants each customer is waiting for.",
      ("when", "A customer with an enchant order is ready."),
      ("does", "<p>The next step is to open a trade, because the customer must put the item in the trade window. When the trade opens, the addon prints one line saying what to cast. You cast the enchant yourself. When the trade completes, the enchants cast during it are marked done, and a cast that differs from the one on the ticket still closes one open enchant line under its real name.</p>"
               "<p>The Enchanting tab lists " + ui("Enchant orders now") + " across all customers. In a customer's chat window, " + ui("+ Enchant") + " opens a searchable list of the enchants you know; a click adds one to their order, and it stays open so several can be added.</p>"),
      ("where", "The " + ui("Enchanting") + " tab, view " + ui("Orders and book") + "."),
      ("limits", "The enchant itself is never cast for you."))

entry("ench-mats", "Material maths and \"Ask for mats\"",
      "Works out what an order needs, what the customer has handed over, and what is still missing.",
      ("when", "A customer brings their own materials for an enchant."),
      ("does", "Counts what the order needs, what was received in finished trades and what lies in the trade window now. Hover an order row to see needed, received, missing and cost. The ask-for-materials button sends one line naming only the materials still missing: in party chat when the customer is in your group, otherwise in a whisper. The invitation also tells them how to ask: <code>whisper \"link mats\" for a list of mats</code>. When they do (or ask \"what mats?\" in their own words), the addon sends them the list as item links."),
      ("where", "The Texts window: " + ui("Added to the invitation when they bring the materials; the addon answers it with the list (untick for neither)") + "."),
      ("ex", chat("<span class=\"c-me\">[Party] You: <code>&hellip; 2x[Large Brilliant Shard] 1x[Righteous Orb]</code></span>",
                  "<span class=\"c-note\">Only what is still short is named.</span>")),
      ("limits", "Only what the customer's open enchants use is counted as materials; other materials are <a href=\"#prof-trade\">looked up in your recipes</a>, and anything else they hand over is treated as payment in kind. The line about \"link mats\" is left out when they said they have the materials, when nothing is missing, or when the invitation would no longer fit in one message. A whole second set for an enchant they ordered (all its materials, again) puts that enchant on the order once more, up to three more, and a line in your chat says so: remove it in their window if it was a tip. For an enchant made of one material, only an exact multiple counts. Professions orders use the same sums: see <a href=\"#prof-mats\">their materials</a>."))

entry("ench-partial", "Partial answers",
      "Says which part of a request you can do when you cannot do all of it.",
      ("when", "A customer asks for several enchants and only some are in your book."),
      ("does", "The one whisper names both: what you can do and what you cannot."),
      ("ex", chat("<span class=\"c-me\">To Otto: <code>hey Otto, I can do the bracer +7 strength, not the cloak +5 resistance - inviting you, your mats, tips welcome</code></span>",
                  "<span class=\"c-note\">Template: <code>hey {name}, {partial} - inviting you, {price}</code></span>")),
      ("where", "The Texts window: " + ui("Invite when only part of what they asked can be done") + "."))

entry("ench-prices", "How enchants are priced",
      "Sets a general rule for enchants and, where you want, a fee or price per enchant.",
      ("does", "<p>" + ui("How I sell enchants") + " is one of " + ui("Their materials, tips only") + ", " + ui("Their materials + my fee") + " or " + ui("My materials + my fee") + ". Each enchant can have its own fee (when the customer brings the materials) and its own full price (when you use yours); empty means the general rule.</p>"
               "<p>For your own materials the addon needs material prices. If the Auctionator addon is loaded, prices come from its last scan and you type a price only for what it does not know. Otherwise you type what each material costs you. Materials you supplied are booked as a cost in Earnings.</p>"),
      ("ex", "With " + ui("Quote both ways: their materials, or mine") + " on and the cost known, a customer who has not said who brings the materials reads: <code>your mats, tips welcome. my mats: 4g 50s</code>."),
      ("where", "The Enchanting tab: the rule and per-enchant boxes in " + ui("Orders and book") + "; " + ui("Material prices") + ", " + ui("My fee on top of my materials:") + " and the switches in " + ui("Prices and options") + "."),
      ("default", "Enchants start on the customer's materials. Quote both ways: off."))

entry("ench-stars", "Starred, unticked and castable enchants",
      "Marks which enchants you promote, which you do not sell, and which you can cast right now.",
      ("does", "<p>Each row of " + ui("My enchants") + " has a star, a tick box, how many times you can cast it with what is in your bags, its reagents, how often you cast it for a customer and how often it was requested. A click on a row puts the enchant's link in the chat line.</p><ul>"
               "<li><strong>Star.</strong> Starred enchants are named, as links, wherever your advert text has <code>{featured}</code>.</li>"
               "<li><strong>Untick.</strong> An enchant you know but do not want to sell. Requests for it are treated like one you cannot do.</li></ul>"
               "<p>The tab also lists " + ui("Asked for, not in your book:") + " so you can see what to learn.</p>"),
      ("where", "The Enchanting tab. Search the list the way a customer would: <code>4% speed</code>, <code>crus</code>, <code>15 agi</code>. Options: " + ui("Advertise only what I can cast now") + " and " + ui("Only invite on their own for starred enchants") + "."),
      ("default", "Both options off."))

entry("ench-booklink", "Your Enchanting book as a link in the advert",
      "Lets customers click a link in your advert to browse every enchant you know.",
      ("when", "An advert that includes enchanting is built."),
      ("does", "The advert says [Enchanting] as a clickable link in place of the word \"enchants\". The link is the one saved the last time your book was open. <code>{book}</code> puts the same link anywhere in a text. The book button on the Enchanting tab puts the link in the chat line you are typing."),
      ("ex", chat("<span class=\"c-me\">[Trade] You: <code>WTS [Enchanting] (your mats, tips welcome)! /w me what you need</code></span>")),
      ("where", "Enchanting tab &gt; " + ui("Prices and options") + " &gt; " + ui("Link my Enchanting book in my advert") + "."),
      ("default", "On."),
      ("limits", "Open your book once so the link is saved; without a saved link the advert uses the plain word."))

entry("ench-browse", "Browsing your enchants by whisper (!ench)",
      "Lets customers search what you sell with a whisper, without ordering anything.",
      ("when", "Someone whispers you a line that starts with <code>!</code>, such as <code>!ench</code> or <code>!boots</code>."),
      ("does", "<p><code>!ench</code> lists the available slots in one whisper. <code>!help</code> gives an example from your book and explains how to order.</p>"
               "<ul><li><code>!chest</code> or <code>!boots</code> groups enchants by stat.</li>"
               "<li><code>!chest int</code> shows the available ranks. <code>!agi</code> finds agility across slots.</li>"
               "<li><code>!chest int 8</code> shows the recipe and links to the materials when available. Whisper <code>!add</code> to put it in your cart or <code>!cart</code> to see your picks. <code>!mats chest int 8</code> shows materials for one cast.</li>"
               "<li><code>!popular</code> lists up to five favorites. For a long answer, follow the next command shown, such as <code>!weapon p2</code>.</li></ul>"
               "<p>Only learned enchants for sale appear. " + ui("Advertise only what I can cast now") + " applies to the book too. Searches never place orders, invite anyone or count towards demand. Your offer and <code>{book}</code> mention <code>!ench</code> when there is room. Sharing your whole book from a conversation or with " + ui("BFF: send my book") + " puts <code>Whisper !ench</code> first; a very long book link follows on its own line.</p>"),
      ("where", "Enchanting tab &gt; " + ui("Prices and options") + " &gt; " + ui("Let customers browse with !ench") + ". Below it, " + ui("Preview whisper replies") + " and " + ui("Preview all slots") + " show the answers in your own chat, and " + ui("My book") + " opens your book in Shopper's BFF; <code>/bff enchtest</code> and <code>/bff test !chest</code> do the same. Nothing is sent."),
      ("ex", 'Try the <a href="ench.html#builder">enchant builder</a> to preview commands and material totals.'),
      ("default", "On."),
      ("limits", "Requires an open shop, enchants for sale, whisper listening and automatic replies. No replies while away or to blocked customers. One search per second per customer, five seconds between identical searches and up to 12 messages in ten seconds overall."))

entry("ench-cart", "An enchanting cart for each buyer",
      "Buyers can save enchants while they browse and ask for one group invitation when they are ready.",
      ("when", "The buyer whispers a cart command while " + ui("Let customers browse with !ench") + " is active."),
      ("does", "<p>Use <code>!add &lt;ench&gt; &lt;amount&gt;</code> with the exact name shown. In <code>!add chest 8 int 2</code>, the bonus is +8 Intellect and the quantity is two. After an exact recipe, <code>!add</code> saves one. See the <a href=\"ench.html\">command guide and interactive cart</a>.</p>"
               "<ul><li><code>!cart</code> shows the enchants and quantities. <code>!mats</code> adds up all their materials.</li>"
               "<li><code>!remove fiery 1</code> removes one cast. <code>!clear</code> empties the cart.</li>"
               "<li><code>!checkout</code> sends everything to your Desk as one order and uses your usual invitation settings. Editing the cart never invites anyone.</li></ul>"
               "<p>With Shopper's BFF 0.3.0, " + ui("Add to cart") + " keeps the book open. " + ui("View cart") + " lets buyers adjust quantities and see all the materials, what they must bring and what they have in their bags. " + ui("Checkout") + " sends the same whisper. The combined shopping list stays available with <code>/shopper</code> after checkout.</p>"),
      ("where", "Whispers work without a buyer addon. The book in Shopper's BFF shares the same cart."),
      ("limits", "Up to 12 casts per cart. The seller's cart expires after 30 minutes of inactivity. If prices change or the seller runs out of materials, the buyer can update the cart before ordering."))

entry("ench-shopping", "Shopping list",
      "Works out what to buy for the enchants you want materials for.",
      ("does", "Under " + ui("Enchants I want materials for") + " you set how many casts of each enchant you want. The right side lists what that makes you buy: needed, in bags, to buy, and the cost when prices are known. " + ui("Search all at the auction house") + " searches for the materials: through Auctionator when it is loaded, otherwise the first name goes into the browse box. " + ui("Cast on my gear") + " shows a button for that enchant in the middle of the screen: click it, then the item on your character or in your bags."),
      ("where", "The Enchanting tab, shopping list view."),
      ("limits", "The auction house must be open to search."))

# ------------------------------------------------------------------------------------------------ Professions
section("professions", "Professions", "BFF_Professions", "t-prof",
        "One engine for every crafting profession except Enchanting, which has its own module.")

entry("prof-engine", "Reading your profession windows",
      "Learns your recipes from whichever profession window you open.",
      ("when", "You open one of your own profession windows. A recipe you learn is added at once."),
      ("does", "<p>Saves the recipes per character and per profession, with reagents and what each makes. Recipe names come from your own book, because WoW Forever names can differ from the old ones. Requests are matched in this order of trust: a chat link (exact), then the names and descriptions of your scanned recipes, then built-in nicknames. The words players use for a kind of piece count too (legs for leggings, gloves for gauntlets, chest for a breastplate), so \"devilsaur legs and gloves\" is two orders and \"mageweave and runecloth bags\" is two bags. A crafter advertising (\"can craft Arcanite Reaper\", \"LFW\") is never read as a request.</p>"
               "<p>Nickname packs ship for Alchemy, Blacksmithing, Cooking, Engineering, Leatherworking and Tailoring. Each profession you have becomes its own service with a switch and a price.</p>"),
      ("where", "Open the window once. Until then the tab says \"Open one of your profession windows once so BFF can read your recipes.\""),
      ("limits", "A profession window that is not your own (a link, the guild's, an NPC's) is not read."))

entry("prof-selling", "Three ways to sell",
      "Sells a craft on the customer's materials, on yours, or as finished goods from your bags.",
      ("does", "<p>Per profession you choose " + ui("Their materials, tips only") + ", " + ui("Their materials + my fee") + " or " + ui("From my stock, one price each") + ". Each recipe can be set on its own: auto (the profession's rule), theirs, mine or stock, with a fee per piece or a full price per piece. With your materials and no typed price, the price is the material cost plus the profession's fee.</p>"
               "<p>The stock shelf lists every finished thing of yours in the bags with its count and price. Untick a recipe you know but do not want to sell; requests for it are then treated like one you cannot do.</p>"),
      ("where", "The " + ui("Professions") + " tab. Click a recipe to set material prices, craft it or take an order."),
      ("limits", "What the customer says about who brings the materials wins over the recipe's setting, which wins over the profession's rule."))

entry("prof-orders", "Orders and the craft queue",
      "One list of everything you still have to make or hand over.",
      ("does", "<p>" + ui("Orders and craft queue") + " combines the open orders of every customer with your batch orders: who it is for, how many pieces are still to hand over, how many makes are still to do, and what is short in your bags (\"To buy for the queue: &hellip;\"). The next step for a ticket is to hand over what is made or in stock, else to craft, else, for an order on their materials, to open a trade so they can put the materials in.</p>"
               "<p>" + ui("Best profit first") + " sorts recipes by the sale price of one make minus its material cost, using Auctionator prices or the ones you typed.</p>"),
      ("limits", "The game only crafts from the open profession window and only from a click, so " + ui("Craft") + " needs that window open on the right profession. It will not start in combat, on cooldown or without materials."))

entry("prof-mats", "Their materials: the list, \"Ask for mats\" and their shopping list",
      "Tells the customer exactly what to bring, as item links, the same way as for enchants.",
      ("when", "A customer orders a craft on their own materials."),
      ("does", "<p>Counts what the order still needs (what is left to make, times the recipe's reagents), what they handed over in finished trades and what lies in the trade window now. A make for them uses up what it takes. On the " + ui("Orders and craft queue") + " list, an order on their materials that is still short shows " + ui("Ask for mats") + " in place of " + ui("Craft") + ": one line naming only what is missing, in party chat when they are in your group, otherwise in a whisper. When they run Shopper's BFF, the same list arrives there as a shopping list.</p>"
               "<p>In whispers and party lines the thing they ordered is the recipe's link, so they can click it and see what it takes. The invitation says how to get the list, and \"link mats\" is answered with it, as for <a href=\"#ench-mats\">enchants</a>.</p>"),
      ("ex", chat("<span class=\"c-me\">[Party] You: <code>mats to bring: 60x[Gromsblood] 20x[Stonescale Oil] 2x[Black Lotus] 2x[Crystal Vial]</code></span>",
                  "<span class=\"c-note\">Once part has arrived: <code>still missing: &hellip;</code></span>")),
      ("limits", "Only what their open orders on their materials use is counted; anything else they hand over is treated as payment in kind, except whole extra sets: the materials for more makes than they ordered (five potions ordered, the materials for ten) raise the amount on the order, up to twenty makes more, and a line in your chat says so. For a recipe of one material, only an exact multiple counts. Recipes need their reagents read once from your profession window."))

entry("prof-closest", "Not in your book: the nearest you have",
      "Offers the nearest recipe you know when they ask for one you do not.",
      ("when", "A customer asks for a recipe of one of your professions that you do not have."),
      ("does", "The one \"sorry, I can't\" whisper names the nearest you do have: a recipe of the same profession with the same telling words, the same kind of thing first, then the strength nearest theirs. If they answer yes, it becomes their order."),
      ("ex", chat("<span class=\"c-me\">To Otto: <code>sorry Otto, I don't have superior healing potion - the closest I have is [Major Healing Potion], want that one?</code></span>",
                  "<span class=\"c-note\">Template: " + ui("When someone whispers for an enchant or a craft I don't have, and I have one close to it (a yes from them makes it their order)") + " in the Texts window.</span>")),
      ("limits", "Only a recipe with the same name words is offered: another flask is not \"close\" to the one they asked for."))

entry("prof-trade", "Materials for something they did not order",
      "Works out what a customer wants from the materials they hand over, for enchants and for crafts.",
      ("when", "A trade with someone in your group ends and they gave materials that nothing on their order takes."),
      ("does", "<p>The addon looks for the recipes you know that take exactly those materials:</p><ul>"
               "<li>one recipe: it goes on their order with the materials counted in. A recipe of a single material goes on as a guess, because it could be a tip: click the tick to accept it or the cross to dismiss it;</li>"
               "<li>several recipes: they are asked which, for example <code>got 2x[Illusion Dust] - is it for ... or ...?</code>;</li>"
               "<li>none: they are asked <code>got 3x[Large Brilliant Shard] - what do you need with it?</code>. The materials are kept for them, and what they answer takes them.</li></ul>"),
      ("where", "The Texts window has both questions; untick one and it is not asked."),
      ("limits", "Materials given in the same trade in which you served them are a tip, and nobody is asked about them. Only recipes the addon has read from your own books are looked at."))

entry("prof-cooldowns", "Cooldown tracker",
      "Remembers the cooldown crafts of every character on the account.",
      ("when", "You make something that has a cooldown, such as a transmute."),
      ("does", "Starts tracking it. The Professions tab lists every tracked cooldown, this character first and the soonest first. When one comes off, a line appears in your own chat frame, once."),
      ("where", "Professions tab &gt; " + ui("Cooldown notices") + "."),
      ("default", "On."),
      ("limits", "The notice is local: nothing is said to anyone else."))

entry("prof-batch", "Batch orders with a deposit",
      "Takes a larger order to be collected later.",
      ("does", "For a selected recipe you fill in " + ui("Order for:") + ", " + ui("Qty") + ", " + ui("Deposit") + " and " + ui("Due (h)") + ", then click " + ui("Add order") + ". The order joins the craft queue. What is left to pay at pickup is the price of the lot minus the deposit. What you hand over in later trades is taken off the order."),
      ("ex", chat("<span class=\"c-me\">To Anna: <code>hey Anna, your order (&hellip;) is ready for pickup</code></span>",
                  "<span class=\"c-note\">Sent on its own only if you ticked this message.</span>")),
      ("where", "The pickup whisper is " + ui("When a batch order (deposit, due time) is ready for pickup") + " in the Texts window."),
      ("default", "Pickup whisper: off."))

entry("prof-alts", "Recipes on your other characters",
      "Knows what your other characters can make.",
      ("does", "Each character publishes a small catalogue of its recipes for the account. With the option on, requests for things only another character of yours makes are shown too, marked with that character's name."),
      ("ex", chat("<span class=\"c-me\">To Otto: <code>hey Otto, my alt makes &hellip;, give me a minute to switch</code></span>",
                  "<span class=\"c-note\">Optional, and only to someone who wrote to you, never to a stranger from public chat.</span>")),
      ("where", "Professions tab &gt; " + ui("Answer for my other characters") + ". The whisper is " + ui("When they ask for something only one of my other characters makes") + " in the Texts window."),
      ("default", "Whisper: off."))

# ------------------------------------------------------------------------------------------------ Settings
section("settings", "Settings and data", "BFF", "t-core",
        "Setting the addon up, how much it may do alone, and what it stores.")

entry("set-setup", "First-run setup",
      "Three screens that get a new install working.",
      ("when", "The first time you log in with the addon, or when you run it again."),
      ("does", "<ol><li>What you sell.</li><li>Your prices.</li><li>How much the addon may do on its own, and whether you work from chats or from the Desk.</li></ol><p>Every answer applies at once and can be changed later in Settings.</p>"),
      ("where", "<code>/bff setup</code>, or Settings &gt; General &gt; " + ui("Answer the first-run questions again") + "."),
      ("limits", "If no module is active for the character, the setup says so: install or enable a module, or log in with a character that can sell something."))

entry("set-automation", "Automation levels",
      "One choice that sets how much the addon does without you.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">1. Show me only</th><td>Requests appear on the Desk. Nothing is whispered and nobody is invited until you click.</td></tr>"
               "<tr><th scope=\"row\">2. Reply and invite for me</th><td>Customers are invited and told the price. You press one key to serve them.</td></tr>"
               "<tr><th scope=\"row\">3. Also fill trades for me</th><td>As above, and their water, food or goods are placed in the trade window.</td></tr></tbody></table>"
               "<p>A closed shop, or a character marked as away, behaves like level 1 whatever you chose.</p>"),
      ("where", "Settings &gt; Automation, under " + ui("How much BFF may do on its own") + "."),
      ("default", "Level 2."),
      ("limits", "At every level, casting, opening a trade and removing a player need your key press or click. A weak reading of a message never triggers an invite or a whisper."))

entry("set-sections", "The Settings tab",
      "Short sections instead of one long page, with a search box.",
      ("does", "<p>Ten sections: General, What I sell, Listening, Advert, Automation, Queue, Look, Data, Presets, Language. Each shows the few options most people change and folds the rest under " + ui("More options") + ". Every option is a plain sentence with an example in its tooltip. Changes apply at once. Each section has a " + ui("Back to defaults") + " button that resets only that section.</p>"
               "<p>" + ui("Search an option") + " finds an option by a word in its sentence or its example and jumps to it.</p>"),
      ("ex", "Type <code>sound</code> in the search box and press Enter to go to " + ui("Sound on a new request") + "."),
      ("where", "The " + ui("Settings") + " tab, or <code>/bff settings</code>. <code>/bff settings look</code> opens a section directly by the start of its name."))

entry("set-look", "Look",
      "Colour, size and behaviour of the addon's windows.",
      ("does", "Uses the game's own window frame, tabs, buttons and fonts."),
      ("where", "Settings &gt; Look: " + ui("Accent colour") + ", " + ui("Window size") + ", " + ui("Window opacity") + ", " + ui("Lock the window where it is") + ", " + ui("Put the window back in the middle at its usual size") + " (also <code>/bff reset</code>). Settings &gt; General: " + ui("Hide the window while I am in combat") + "."),
      ("default", "Gold accent, 100% size, fully opaque, not locked. Not hidden in combat."))

entry("set-stations", "Presets",
      "Saved setups you can switch between in one click.",
      ("does", "A preset is a saved copy of your setup; nothing runs by itself. It remembers which services are on, the automation level, where the advert goes and whether the bar shows. Each preset is edited in place: its name is a field you type in, every service has an icon you click to switch it on or off in that preset, and a list sets its automation level. The one in use is marked, and editing it changes your setup at once. " + ui("Use") + " switches to a preset, " + ui("Delete") + " removes it without changing your current setup. " + ui("Share my setup") + ", at the top of the section, makes one text with your whole setup for a friend to import under Settings &gt; Data: prices, messages, adverts, every switch and preset, and each module's own settings. Customers, earnings and conversations are never part of it, and the friend needs version 0.4.3 or higher."),
      ("ex", "\"Portal stand\" turns portals on and everything else off in one click."),
      ("where", "Settings &gt; Presets, or the " + ui("Preset") + " list on the Desk. To add one: set your services the way you like, click " + ui("Save as a new preset") + "; without a name it is called after what is on, such as \"Portals + Enchants\"."),
      ("default", "A new install starts with " + ui("Portal stand") + ", " + ui("Enchant bench") + " and " + ui("Raid supply") + ", each only if a module that sells its service is installed."),
      ("limits", "Twelve presets at most. Presets are shared by the account; using one only changes the current character's switches. Before 0.4.1 they were called stations."))

entry("set-share", "Share a setup with another player",
      "Exports your prices, messages and switches as one line of text.",
      ("does", "Click " + ui("Export") + " and copy the text with Ctrl+C. The other player pastes it and clicks " + ui("Import") + ". The addon reports what it took, for example \"Taken: 3 prices, 5 messages, and the switches.\""),
      ("where", "Settings &gt; Data &gt; " + ui("Share my setup with another player (export, import)") + "."),
      ("limits", "Customers and earnings are never part of it. Reading a shared text never runs code: every field is checked before it is taken, and a damaged text is refused."))

entry("set-data", "What is stored, and deleting it",
      "Everything the addon keeps is in the game's saved-variables files on your computer.",
      ("does", "<p>Settings &gt; Data shows a count of what is stored: customers, payments, days of totals, conversations. Each kind has its own delete button, clicked twice to confirm:</p><table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">Contacts who never bought</th><td>People who were invited or whispered you but never bought, paid or got a note.</td></tr>"
               "<tr><th scope=\"row\">All customers</th><td>Every customer card, note, tag and block. Payments stay in Earnings.</td></tr>"
               "<tr><th scope=\"row\">Conversations</th><td>Every saved conversation. Cards and payments stay.</td></tr>"
               "<tr><th scope=\"row\">Payment history</th><td>Every recorded payment and the per-day totals. Cards stay, with their totals set to zero.</td></tr>"
               "<tr><th scope=\"row\">Everything</th><td>Settings, prices, messages, customers and payments: back to a fresh install. The interface reloads.</td></tr></tbody></table>"),
      ("limits", "The addon trims at login: at most 1,500 customer cards, 500 payments, 120 days of totals and 40 conversations. Contacts who never bought are removed after two weeks."))

entry("set-scope", "Per character and per account",
      "Says which data belongs to one character and which is shared.",
      ("does", "What you sell, your prices, your recipes and stock belong to the character. Customers, blocked players and earnings are shared by all your characters. " + ui("Copy what another character sells and its prices") + " starts a second character with the setup of the first, including stock targets and the automation level."),
      ("where", "Settings &gt; What I sell &gt; " + ui("Copy from") + "."))

entry("set-log", "Action log",
      "A list of what the addon did, so a problem can be traced.",
      ("does", "<p>Records invites, whispers, casts and trades with the time to the millisecond, newest first, with a filter by kind. For example \"To Anna: portal to Stormwind, 20s\". An invitation says how long after their message it left, and \"Anna is already in a group\" is a line of its own, so the time between the two shows how long the answer took to come back.</p><p>" + ui("Copy") + " puts the lines that are listed in a box as plain text, all selected: press Ctrl+C to copy them. The game gives an addon no way to the clipboard itself.</p>"),
      ("where", "<code>/bff log</code>, or Settings &gt; General &gt; " + ui("See what the addon did (invites, whispers, trades)") + ". Settings &gt; Data &gt; " + ui("Keep the last 100 log lines when I log out") + "."),
      ("limits", "300 lines per session."))

entry("set-language", "Language",
      "The addon's windows are in English or French.",
      ("does", "The windows follow the game's language. You can choose the other one; the change applies after the interface reloads."),
      ("where", "Settings &gt; Language &gt; " + ui("Language of the addon's windows") + ", then " + ui("Reload now") + ". The language customers are answered in is a <a href=\"#chats-language\">separate setting</a>."),
      ("default", ui("Follow the game") + "."))

entry("set-commands", "Slash commands",
      "Every command the addon adds.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\"><code>/bff</code></th><td>Open or close the window.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff open</code>, <code>/bff close</code></th><td>Open or close the shop. Also <code>on</code> and <code>off</code>.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff shop</code></th><td>Show or hide the shop open/closed button.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff bar</code></th><td>Show or hide the one-key bar.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff ad</code></th><td>Send the next advert.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff texts</code></th><td>Open the Texts window. Also <code>messages</code>.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff test &lt;message&gt;</code></th><td>Show how a chat line is read.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff settings [section]</code></th><td>Open Settings, optionally at a section. Also <code>options</code>.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff setup</code></th><td>The first-run questions again.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff log</code></th><td>Open the action log.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff news</code></th><td>What changed in this version. It also opens once after an update.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff reset</code></th><td>Put the window back to its default size and place.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff help</code></th><td>A short reminder of the commands.</td></tr>"
               "<tr><th scope=\"row\"><code>/magebff</code></th><td>Mage options. <code>/magebff bar</code>, <code>/magebff find</code>, <code>/magebff restock</code>.</td></tr></tbody></table>"))

# ------------------------------------------------------------------------------------------------ page
CONCEPTS = [
    ("c-request", "Request", "A chat line in which a player asks for something you sell. The addon reads it and lists it on the Desk. Nothing is agreed yet."),
    ("c-customer", "Customer, ticket", "A player you deal with. Everything one customer wants during one visit is kept together as one <em>ticket</em>, from the first chat line to served and paid. A customer also has a <em>card</em> that is kept between sessions."),
    ("c-line", "Line", "One thing a customer wants: a portal to Stormwind, two stacks of water, one enchant. A ticket has one or more lines."),
    ("c-stage", "Stage", "Where a ticket stands: asking, coming, waiting, ready, working, payment, done. See <a href=\"#desk-stages\">Stages</a>."),
    ("c-queue", "Queue", "The tickets you have taken on, in the order they will be served."),
    ("c-desk", "The Desk", "The first tab of the window. It shows the queue and, under it, the requests heard in chat that you have not taken yet."),
    ("c-shop", "Shop open, shop closed", "Open: the addon may answer and invite for you. Closed: it only lists requests and stays silent."),
    ("c-next", "Next action", "The single most useful thing to do right now: cast a portal, conjure, open a trade, remove served customers from the group. One key does it."),
    ("c-module", "Module", "The suite is four addons. <span class=\"tag t-core\">BFF</span> is the core: desk, queue, chats, customers, earnings, adverts, settings. <span class=\"tag t-mage\">BFF_Mage</span>, <span class=\"tag t-ench\">BFF_Enchanting</span> and <span class=\"tag t-prof\">BFF_Professions</span> each add the services of one trade. A module is only active for a character that can use it."),
]

# Screenshots at the top of a section (file in site/img/shots, title, text, alt). js/gallery.js opens them full size.
PRE = ""
SHOTS = {
    "chats": [("trade", "A real sale", "The customer's conversation window beside the trade window, with the next click on its button: Enchant: Weapon Fiery Weapon. Shown with the customer's permission; other players' names are blurred.",
               "In-game screenshot: the trade window, the list of weapon enchants beside it, and the customer's conversation window.")],
    "customers": [("customers", "Customers tab", "A card for each customer: visits, what they paid and tipped, tags, your note and every payment. Names are blurred.", "Screenshot of the Customers tab"),
                  ("earnings", "Earnings tab", "The business analysis: income, costs and profit over the period, and a profit and loss graph day by day.", "Screenshot of the business analysis in the Earnings tab")],
    "adverts": [("adverts", "Adverts tab", "An advert built from a few choices or written by hand, with exactly what people will read and the requests it brought.", "Screenshot of the Adverts tab")],
    "mage": [("mage", "Mage tab", "Portals and teleports you can cast, runes, conjuring ranks, the stock you keep ready and what you learn next.", "Screenshot of the Mage tab"),
             ("mage-guide", "Mage guide tab", "Every conjured water, food and mana gem with the level to learn and use it, and the mage spells and scrolls worth collecting.", "Screenshot of the Mage guide tab")],
    "enchanting": [("enchanting", "Enchanting tab", "Your Enchanting book read in full: fee and materials for each enchant, how often it was done and asked for, and what people wanted that you do not have.", "Screenshot of the Enchanting tab")],
    "professions": [("professions", "Professions tab", "The recipes of your other professions with fee, profit and materials, the items you keep ready to sell, and what people asked for that you cannot make.", "Screenshot of the Professions tab")],
}

def shots(sid):
    L = SHOTS.get(sid)
    if not L: return ""
    figs = []
    for key, t, x, alt in L:
        w, h = (900, 716) if key == "trade" else (640, 426)
        figs.append('    <figure><a class="zoom" href="%simg/shots/%s.jpg" data-gallery="features"><img src="%simg/shots/%s-thumb.jpg" alt="%s" width="%d" height="%d" loading="lazy"></a>'
                    '<figcaption><strong class="cap-t">%s</strong> <span class="cap-d">%s</span></figcaption></figure>\n' % (PRE, key, PRE, key, alt, w, h, t, x))
    return '  <div class="tabshots%s">\n%s  </div>\n' % (" solo" if len(L) == 1 else "", "".join(figs))

HEAD = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "features_head.html"), encoding="utf-8").read()
FOOT = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "features_foot.html"), encoding="utf-8").read()

o = [HEAD]
o.append('''<main id="main">
<div class="wrap wrap-docs">
<section class="page-head" aria-labelledby="top">
  <h1 id="top">Features</h1>
  <p class="lead">A reference for version 0.9.2: every feature, when it acts, what it does, and where its setting is.</p>
  <div class="feature-search" role="search" hidden>
    <div class="feature-field">
      <svg aria-hidden="true" width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="10" cy="10" r="7"/><path d="m15 15 6 6"/></svg>
      <input type="search" aria-label="Search features" placeholder="Search features, settings or commands…" aria-controls="feature-hits" aria-keyshortcuts="/" maxlength="100" autocomplete="off" spellcheck="false">
      <kbd aria-hidden="true">/</kbd><button type="button" aria-label="Clear search" hidden>×</button>
    </div>
    <div class="feature-results" hidden><div role="status"></div><ol id="feature-hits"></ol></div>
  </div>
  <div class="notice" role="note"><p><strong>Beta.</strong> Everything listed here is built, but the addon is new and still being play-tested in the game. Things that are only partly done are listed <a href="#wip">at the bottom</a>, not here.</p></div>
</section>

<div class="docs">
<nav class="docs-nav" aria-label="On this page">
  <p class="docs-nav-title">On this page</p>
  <ol>
    <li><a href="#concepts">Concepts</a></li>
''')
for sid, title, tag, tcls, intro, entries in S:
    o.append('    <li><a href="#%s">%s</a>\n      <ol>\n' % (sid, title))
    for eid, etitle, what, rows in entries:
        o.append('        <li><a href="#%s">%s</a></li>\n' % (eid, etitle))
    o.append('      </ol>\n    </li>\n')
o.append('    <li><a href="#wip">Not yet tried in the game</a></li>\n  </ol>\n</nav>\n\n<div class="docs-body">\n')

o.append('<section class="docs-section" id="concepts" aria-labelledby="concepts-h">\n  <h2 id="concepts-h">Concepts</h2>\n'
         '  <p class="section-intro">The words the rest of this page uses.</p>\n  <dl class="terms">\n')
for cid, term, text in CONCEPTS:
    o.append('    <div id="%s"><dt>%s</dt><dd>%s</dd></div>\n' % (cid, term, text))
o.append('  </dl>\n</section>\n\n')

for sid, title, tag, tcls, intro, entries in S:
    if sid == "mage": o.append("<!-- ADS-SLOT -->\n")
    o.append('<section class="docs-section" id="%s" aria-labelledby="%s-h">\n  <h2 id="%s-h">%s <span class="tag %s">%s</span></h2>\n  <p class="section-intro">%s</p>\n'
             % (sid, sid, sid, title, tcls, tag, intro))
    o.append(shots(sid))
    for eid, etitle, what, rows in entries:
        o.append('  <article class="entry" aria-labelledby="%s">\n    <h3 id="%s"><a href="#%s">%s</a></h3>\n    <p class="what">%s</p>\n    <dl class="ref">\n'
                 % (eid, eid, eid, etitle, what))
        for key, body in rows:
            o.append('      <div%s><dt>%s</dt><dd>%s</dd></div>\n' % (CLS.get(key, ""), LABEL[key], body))
        o.append('    </dl>\n  </article>\n')
    o.append('</section>\n\n')

o.append('''<section class="docs-section" aria-labelledby="wip">
  <h2 id="wip">Built, not yet tried in the game</h2>
  <div class="panel">
  <p>These are built but have not yet been tried in the real game. Tell us how they behave for you.</p>
  <ul>
    <li>Turning a full group into a raid to keep inviting.</li>
    <li>Lockbox opening and the "come to you" scroll service for mages.</li>
    <li>The map pin in the "find me" line.</li>
  </ul>
  </div>
</section>
</div>
</div>
</div>
</main>
''')
o.append(FOOT)
open(OUT, "w").write("".join(o))
print("sections", len(S), "entries", sum(len(s[5]) for s in S), [(s[0], len(s[5])) for s in S])
