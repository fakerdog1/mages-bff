# Mage's BFF

A free addon suite for sellers on WoW Forever (client 1.60.1): portals, food and water, enchanting and other
professions. It listens for requests, keeps a queue, talks to customers without spamming them, and tells you the
next thing to do. English and French.

| Addon | What it is |
|---|---|
| `BFF` | Shared shop with Desk, queue, chats, customers, adverts, Community, Market, Earnings and settings |
| `BFF_Mage` | Portals, teleports, food and water, the portal bar, mage guide |
| `BFF_Enchanting` | Enchant orders read from your own enchanting book |
| `BFF_Professions` | One engine for every other profession |
| `BFFShopper` | Optional standalone buyer addon for enchanting books and shopping lists |

## Install

Sellers install the first four folders in `World of Warcraft/_forever_/Interface/AddOns` and restart the game.
Buyers can install `BFFShopper` on its own. Players can use both on one character.
`/bff` opens the window, `/bff setup` the first-run questions, `/bff texts` every text the addon sends.

## Enchanter's BFF beta

Enchanter's BFF packages the same shop and Enchanting code in one folder for any class.
It leaves out Mage abilities and the other crafting modules. Mage's BFF still includes every module.

    python3 editions/build.py ../work/bff-enchanting/Enchanters-BFF-0.1.0-beta.1.zip

Extract `BFFEnchanter` into `World of Warcraft/_forever_/Interface/AddOns` and restart the game.
To try the standalone shop, disable the four Mage's BFF folders on that character. Enable Enchanter's BFF,
open Enchanting once to read your recipes, then try `/bff enchtest`. Shopper's BFF works with either edition.

* Both editions use the same Community channel, invitations, referrals and Market demand reports.
  A seller can see what other members offer even when their own addon cannot sell it.
* Adverts use the current shop's services, prices and book link when available. Choose channels,
  save adverts and review the leads each one brought in. Sending an advert takes a click.
* If both products are enabled, the existing BFF core handles the shop. The standalone package
  supplies Enchanting only if that module is missing. This keeps one queue and one set of chat handlers.
* Each edition keeps its own settings, community memberships, book and customer history.
  To switch editions, use **Settings → Data** to export and import the setup, review any custom ad text,
  and join your communities by name. Exporting a setup leaves customers, payments and conversations private.
  The standalone account data lives in `BFFEnchanterDB`. Character data and the book use
  `BFFEnchanterCharDB` and `BFFEnchanterBookDB`.

The builder reads both source manifests in load order. Edit the shared files in `BFF` or
`BFF_Enchanting` and rebuild the ZIP. Edition metadata and startup code are in `editions/Enchanter`.

With customer signatures enabled, enchanting messages use Enchanter's BFF and portal messages
use Mage's BFF. This also applies when selling enchants from the full suite. The once-a-day limit
is shared across services for each customer. Public adverts stay unsigned.

## Measuring invitation speed

Type `/bfftime start` in Mage's BFF or `/bffenchtime start` in standalone Enchanter's BFF.
Use the command without an argument for a report. Use `stop` to pause and show the results,
`reset` to clear the samples or `start` to begin a fresh run. Timing starts off each session.

The timer runs from BFF handling public channel, say or yell chat to the first successful local
invite call during that event. It excludes whispers, suggestions to a group leader and server delivery.
The report shows the median and 95th percentile in microseconds. When available, it also shows
FPS (median and 5th percentile) and home and world latency in milliseconds. These are client
readings at the time of the invite. They cannot tell when the other player received it.

The timer keeps the latest 512 samples in memory, with no names or messages. Reloading clears them.
The existing action log and public chat audit have their own settings.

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
For a private cart demo, try `/bff test !add chest 8 int 1`, `/bff test !add fiery 2`,
`/bff test !cart`, `/bff test !mats` and `/bff test !checkout`. Reset it with `/bff test !clear`.
Previews send nothing, create no orders and leave request counts unchanged.

Whisper browsing is on by default from 0.8.1. Characters that turned it off keep that choice.
To turn it off, clear **Enchanting → Prices and options → Let customers browse with !ench**.
Replies require an open shop, Enchants for sale, whisper listening and automatic replies.
While replies are active, sharing your whole Enchanting book from a customer chat or the player
menu puts `Whisper !ench` first. Very long links go on a separate line.
When there's room, the offer and messages using
`{book}` remind buyers to whisper `!ench` if the book won't open.
The seller stays silent when AFK, in show-only mode or when the customer is blocked.

Buyers need no addon. Whisper `!ench` for the menu, then a slot like `!boots`.
Each list gives an example you can send directly, such as `!add boots 7 agi`.
After an add, the reply shows your cart count, checkout command and the seller's
other available slots. To switch slots before adding anything, whisper `!ench` again.

To inspect a recipe first, try `!weapon dmg 5`. Materials are clickable when WoW provides
an item link. A second whisper keeps long links intact. Whisper `!add` to put that recipe
in your cart or `!cart` to review your choices. For help, whisper `!help` or `!aide`.

| Whisper | What you get |
|---|---|
| `!ench` | Available slots and shortcuts for favorites, cart and help |
| `!help` or `!aide` | A search example and how to order in English or French |
| `!chest` or `!boots` | Enchants for that slot, grouped by stat |
| `!chest int` or `!boots agi` | All available ranks of that stat on that piece of gear |
| `!agi` | Agility across slots |
| `!chest int 8`, `!boots agi 7` or `!crusader` | The recipe link or name, with materials when they fit |
| `!mats chest int 8` | Ingredients for one cast. A broad search asks you to narrow it down |
| `!popular` | Up to five enchants customers have requested most from this seller |

Click a game recipe link to inspect it. You can also spell out the stat or put the bonus first.
`!chest intellect +8` and `!chest 8 int` both work.
Use the next command printed on a long result, such as `!weapon p2`. French examples include
`!enchantements`, `!bottes`, `!compos croisé` and `!populaire`. Buyers can still whisper an ordinary
request to order directly.

## Building an enchanting cart by whisper

With Mage's BFF 0.9.0, buyers can save enchants while they browse. No buyer addon is required.
See the [buyer guide](site/ench.html) for a worked example and a material calculator.

Use `!add <ench> <amount>` and `!remove <ench> <amount>`. The final number counts casts.
For example, `!add chest 8 int 2` saves two +8 Intellect chest enchants. Use the name from a search command
or whisper `!add` after opening a recipe. The cart accepts exact names only. A complete recipe without an amount adds one.

| Whisper | What happens |
|---|---|
| `!chest int 8` then `!add` | Adds the exact recipe just viewed |
| `!add boots 5 agi 1` or `!add fiery 2` | Adds a named enchant once or twice. An incomplete rank gets suggestions |
| `!cart` | Shows the chosen enchants and quantities with an example of how to remove one |
| `!mats` | Adds up every material across the cart. Follow the next-page prompt for a long list |
| `!remove fiery 1` or `!remove fiery 2` | Removes one or two casts |
| `!clear` | Empties the cart |
| `!checkout` | Sends the entire cart to the Desk as one order, using the seller's usual invitation settings |

French commands include `!ajouter`, `!panier`, `!compos`, `!retirer`, `!vider` and `!commander`.
Each buyer has a separate cart for up to 12 casts. The seller keeps it in memory for 30 minutes
after the last activity. Browsing and editing leave the queue, invites and request counts alone.
If a recipe becomes unavailable, a quoted price changes or the seller runs short of materials,
the buyer can revise the cart without placing a partial order.

## Browsing with Shopper's BFF

Buyers with the updated Shopper also get a clickable **Browse enchants** link in their own chat when
they whisper `!ench` to an enabled seller. The link opens a separate searchable window even when the
game's profession link won't open. Type `/shopper book` to reopen the latest book. Use the arrows at
the top to switch among up to five recent sellers.

On the enchanter, `/shopper booktest` shows every learned equipment enchant from the current scan.
It marks hidden recipes and shows prices before customer discounts. Try adding enchants and opening
the shopping list. The preview disables orders and keeps your real shopping lists separate.
Reopen the preview after a new scan or price change. Characters without a BFF scan see a small sample.

Sellers can share manually even with automatic searches off. Left-click the enchanting book in a customer
chat, or use **BFF: send my book** on a player. The usual link goes out and that customer gets the private
Shopper copy. For only the private copy, right-click the chat book and pick **Send only the Shopper's BFF book**.
That option is invisible to buyers without Shopper. The searchable book and whisper menu include only
learned equipment enchants enabled for sale and respect **Advertise only what I can cast now**.

With Shopper's BFF 0.3.0 and an enchanter running Mage's BFF 0.9.0 with browsing enabled, the book
and whisper commands share a cart.

1. Select an enchant to check the price and materials. If both prices appear, choose who supplies the
   materials. **Add to cart** keeps your slot, search and page open. For a single enchant, **Order now**
   sends a direct request while the cart is empty.
2. Open **View cart** to adjust quantities or remove enchants. The list shows the combined materials,
   how many you need to bring and what is in your bags. **Keep browsing** takes you back to your search.
3. **Shopping list** shows all selected enchants and their materials. Auctionator and TSM searches
   include only materials you still need to buy. Reopen it with `/shopper` and choose **View cart** to
   return to that seller.
4. **Checkout** whispers `!checkout` once the seller confirms the cart. The shopping list stays available
   after the order. Shopper keeps the five most recent lists for up to 24 hours.

Books last 15 minutes in the current session. Prices need a refresh after one minute. If the book
expires, whisper `!ench` again, reopen the cart and check the prices before ordering.

## Closing a customer chat in combat

Click **X** to close an open chat immediately, even in combat. The order stays on the Desk.
In tabbed mode, **X** hides the whole window and keeps your tabs. By default, new customer
chats wait until the fight ends.

## Finding materials in Trade

In either seller edition, open **Market → Material deals** or type `/bff mats`. Trade listening must
be enabled. The assistant works while the shop is closed. **Watch Trade** pauses or resumes it.
It keeps up to 80 recent offers in memory for 15 minutes. Only your settings and stock targets
are saved by this feature. **Whisper** opens an empty whisper to the other player.

Under **Stock targets**, shift-click an item or enter its ID and set how many to keep. Set zero
to remove a manual target. BFF excludes materials held for customers, covers accepted orders
using your supplies and keeps the larger of your target and your enchanting shopping list.
For example, with 50 in bags, 5 held for customers, 10 due for orders and a target of 20,
you can spare 15. Open **Trade matches** to see potential buyers or sellers.

Single-item offers work best. Use an item link or the name of a material in your bags or stock
list. For example, `WTB 100 Illusion Dust 40s each`. **Better than AH** requires an explicit
unit price and a better price than Auctionator’s last scan, before fees. The estimated difference
uses the smaller of the posted quantity and your need or surplus. Confirm prices and quantities
with the player. **Match alerts** are optional local notifications and follow the same filter.

## Checking for missed requests

Use `/bff audit on` to sample the public chat BFF listens to in every zone. The audit follows
**Settings → Listening** for Trade, General, Say and Yell. Other enabled public channels include
LookingForGroup. The sample includes messages that matched nothing. It records the channel,
time, visible text, what BFF matched and whether you could provide it. A match does not mean
an invitation went out.

`/bff audit` shows the total and counts by channel. At 5,000 messages, recording stops, BFF
prints the counts and a banner stays on screen until you dismiss it or reload. Run `/reload`
or log out to save the sample under `BFFCharDB.publicAudit` in the character's local
`SavedVariables/BFF.lua`. To stop early, use `/bff audit off`. Recording starts off after
every reload. Starting again appends to the sample. Use `/bff audit clear` and reload to clear it.

Enchanter's BFF saves its sample under `BFFEnchanterCharDB.publicAudit` in `SavedVariables/BFFEnchanter.lua`.
The audit skips your messages, muted channels, whispers, guild, group and custom channels.
It omits sender fields and strips link details. Names typed into public chat may remain
in the text. BFF never uploads the sample.

## Tests

Offline checks run with Lua 5.1 against a stand-in for the game:

    lua5.1 tests/smoke.lua [frFR]
    lua5.1 tests/radar.lua [frFR]
    lua5.1 tests/sourcing.lua [frFR]
    lua5.1 tests/run.lua
    lua5.1 tests/public.lua
    lua5.1 tests/enchanting.lua
    lua5.1 tests/professions.lua [frFR]
    lua5.1 tests/shopper.lua [frFR]
    lua5.1 tests/enchantbook.lua [frFR]
    python3 tests/editions.py

## Licence

MIT, see `LICENSE`. Sources are credited in `CREDITS.md`.

## Maintainer releases

Run `python3 release.py plan` to see which addons changed. The [release guide](releases/README.md) covers testing, preparing packages, publishing to GitHub, CurseForge, Wago and the website, and retrying an interrupted upload.
