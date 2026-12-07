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

## Install

Copy the four folders into `World of Warcraft/_forever_/Interface/AddOns` and restart the game.
`/bff` opens the window, `/bff setup` the first-run questions, `/bff texts` every text the addon sends.

## Tests

Offline checks run with Lua 5.1 against a stand-in for the game:

    lua5.1 tests/smoke.lua [frFR]
    lua5.1 tests/run.lua

## Licence

MIT, see `LICENSE`. Sources are credited in `CREDITS.md`.
