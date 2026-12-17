# Mage's BFF

A free addon suite for sellers on WoW Forever (client 1.60.1): portals, food and water, enchanting and other
professions. It listens for requests, keeps a queue, talks to customers without spamming them, and tells you the
next thing to do. English and French.

| Addon | What it is |
|---|---|
| `BFF` | The core: desk and queue, customers, earnings, adverts, chat windows, settings |
| `BFF_Mage` | Portals, teleports, food and water, the portal bar, mage guide |
| `BFF_Enchanting` | Enchant orders read from your own enchanting book |
| `BFF_Professions` | One engine for every other profession |
| `BFFShopper` | Optional standalone buyer addon for enchanting books and shopping lists |

## Install

Sellers install the first four folders in `World of Warcraft/_forever_/Interface/AddOns` and restart the game.
Buyers can install `BFFShopper` on its own. Players can use both on one character.
`/bff` opens the window, `/bff setup` the first-run questions, `/bff texts` every text the addon sends.

## Sharing recipes in a customer chat

Open each of your profession windows once after updating so BFF can save its headings and recipe links.
In either size of a customer chat, left-click a book to share the whole book. Right-click it to pick a
section such as **Bracers** or **Chest**. The number beside each section counts the recipes this character
knows, including recipes you have switched off for sales.

Picking a section sends individual links through the selected chat channel. Long lists go out in several
messages. If the game supplies no usable link for a recipe, BFF sends its name. When you have several
crafting professions, the menu also lets you send another profession's whole book.

## Browsing enchants by whisper

Open Enchanting once to scan your recipes. You can try the buyer's view on your own character under
**Enchanting → Prices and options**, even with the shop closed and automatic replies off.

| Button | Command | What it shows |
|---|---|---|
| **My book** with Shopper's BFF | `/shopper booktest` | Your full scanned book with search, prices and materials |
| **Preview all slots** | `/bff enchtest all` | Every page of every available slot in your own chat |
| **Preview whisper replies** | `/bff enchtest` | Six common searches against your inventory |

Try `/bff test !chest` to see the chest menu, `/bff test !chest int` to see all intellect ranks,
or `/bff test !chest int 8` for +8 intellect and its materials. Each command works on its own.
Previews send nothing, create no orders and leave request counts unchanged.

To answer other players, go to **Enchanting → Prices and options** and tick
**Let customers browse with !ench**. This option is off by default. Keep the shop open, sell enchants, listen for
whispers and allow automatic replies. When there's room, the offer, shared book and messages using
`{book}` remind buyers to whisper `!ench` if the book won't open.
The seller stays silent when AFK, in show-only mode or when the customer is blocked.

Buyers need no addon for these commands. Each search gives at most one private reply.

| Whisper | What you get |
|---|---|
| `!ench` | Available slots and examples from this seller |
| `!chest` or `!boots` | Enchants for that slot, grouped by stat |
| `!chest int` or `!boots agi` | All available ranks of that stat on that piece of gear |
| `!agi` | Agility across slots |
| `!chest int 8`, `!boots agi 7` or `!crusader` | The recipe link or name, with materials when they fit |
| `!mats chest int 8` | Ingredients for one cast. A broad search asks you to narrow it down |
| `!popular` | Up to five enchants customers have requested most from this seller |

Click a game recipe link to inspect it. You can also spell out the stat or put the bonus first.
`!chest intellect +8` and `!chest 8 int` both work.
Use the next command printed on a long result, such as `!weapon p2`. French examples include
`!enchantements`, `!bottes`, `!compos croisé` and `!populaire`. To order, whisper a request without
the exclamation mark. Browsing leaves the order queue, invites and request counts alone.

## Browsing with Shopper's BFF

Buyers with the updated Shopper also get a clickable **Browse enchants** link in their own chat when
they whisper `!ench` to an enabled seller. The link opens a separate searchable window even when the
game's profession link won't open. Type `/shopper book` to reopen the latest book. Use the arrows at
the top to switch among up to five recent sellers.

On the enchanter, `/shopper booktest` shows every learned equipment enchant from the current scan.
It marks hidden recipes, shows prices before customer discounts and disables orders. Reopen the preview
after a new scan or price change. Characters without a BFF scan see a small sample instead.

Sellers can share manually even with automatic searches off. Left-click the enchanting book in a customer
chat, or use **BFF: send my book** on a player. The usual link goes out and that customer gets the private
Shopper copy. For only the private copy, right-click the chat book and pick **Send only the Shopper's BFF book**.
That option is invisible to buyers without Shopper. The searchable book and whisper menu include only
learned equipment enchants enabled for sale and respect **Advertise only what I can cast now**.

Selecting a recipe privately requests the seller's latest price and materials. **Make list** saves the
ingredients as your shopping list for that seller. Choose whose materials to use when both prices are
shown. **Whisper order** sends the seller a normal order whisper. Check the price again after one minute.
Books last 15 minutes in the current session. If the seller goes offline, changes an offer or the game
blocks a message, retry or ask for a fresh book.

## Closing a customer chat in combat

Click **X** to close an open chat immediately, even in combat. The order stays on the Desk.
In tabbed mode, **X** hides the whole window and keeps your tabs. By default, new customer
chats wait until the fight ends.

## Tests

Offline checks run with Lua 5.1 against a stand-in for the game:

    lua5.1 tests/smoke.lua [frFR]
    lua5.1 tests/run.lua
    lua5.1 tests/enchanting.lua
    lua5.1 tests/professions.lua [frFR]
    lua5.1 tests/shopper.lua [frFR]
    lua5.1 tests/enchantbook.lua [frFR]

## Licence

MIT, see `LICENSE`. Sources are credited in `CREDITS.md`.
