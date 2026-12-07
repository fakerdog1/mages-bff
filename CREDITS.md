# Credits

## Code and data adapted from other projects

- **Portal Forever** by aktalaybilisim (MIT licence), https://github.com/aktalaybilisim/PortalForever
  Request-detection rules, city alias lists and classic spell and item IDs in `BFF_Mage` are adapted from it.

No code or data from Enchanting4Ever (all rights reserved) is used.

## Game data sources

- Spell levels, reagents and conjured food and water ranks for WoW Forever: wowforever.one, warcraft.wiki.gg,
  theforeverera.com, wow4ever.quest, Wowhead (`/forever/`)
- Mage scroll behaviour (Khadgar's Unlocking, Liminal Passage): Method's WoW Forever guide
- Enchant and recipe names are read from the player's own profession windows in game, not shipped
- Profession word lists (`BFF_Professions/Packs`) use original-game item IDs written from memory; they are a
  fallback only and are marked as unverified in each file
- Auctionator API signature: Auctionator source (fork etkr/Auctionator)
- Recipe difficulty field (`relativeDifficulty`): Blizzard API docs, `forever` branch of Gethe/wow-ui-source
