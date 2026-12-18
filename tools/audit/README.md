# Continuous public chat audit

Use the collector on your own PC with Python 3.10+ and Lua 5.1 on PATH. It works independently of the shop and never sends chat, opens a shop or invites anyone.

**Privacy**. WoW's [native chat log](https://warcraft.wiki.gg/wiki/API:LoggingChat) can contain whispers, group and guild chat, character names and other private information. Keep the original file local. The collector opens it read-only and processes existing contents on first use. Use a separate output directory per log, outside the checkout. The collector skips unknown formats and stores only messages with recognized public prefixes. It strips sender fields and player links. Names typed into public messages can remain.

1. From the repository root, start the collector. Substitute your log and output paths. Repeat `--ignore` for your characters.
   ```sh
   python3 tools/audit/collect.py watch "/path/to/Logs/WoWChatLog.txt" "/path/to/archive" --ignore MyCharacter
   ```
2. In game, enter `/bff audit stream`. Use `/bff audit` to see the session total, per-channel counts and native logging status. BFF also reports every 500 public messages. These live counters follow the listening settings and reset when a new stream starts. They cannot confirm that WoW has written the messages to disk. A separate collector is required and its status is independent of the addon. Streaming preserves any earlier 5,000-row sample and adds no new rows to it.
3. Enter `/bff audit off` to stop. BFF also stops logging it started on UI reload or logout. If logging was already enabled, it stays on until you toggle `/chatlog`. The collector continues to process anything appended to that log, including by other addons. Stop the collector separately with Ctrl+C. The `clear` command only clears the in-game sample.
4. Replace `watch` with `status` for counts, `once` to catch up, or `export` to write a snapshot to `public.jsonl`. Check that the public count increases during active chat. A zero count can indicate buffering or an unsupported log format.

## Storage and recognition

Every five seconds the reader checks for complete lines. WoW controls when it flushes its buffer. A crash can still lose buffered lines. Each transaction stores up to 250 lines of results and a byte offset together in `public.sqlite3`. Repeated requests count separately. A short fingerprint detects most truncations and replacements. Let the collector catch up before moving or deleting the raw log. Both files grow on disk. Neither file is automatically deleted.

The collector recognizes English and French labels for Trade, General, Say, Yell, LookingForGroup and selected other public channels. Text logs lack reliable zone IDs, player versus NPC flags, instance status and in-game listening settings. Channel names and NPC speech can be ambiguous.

Offline results use the repository's parser and bundled profession vocabulary with all services enabled. The replay assumes customers bring materials for profession crafts. Public bids for finished goods alone can still match in game when the shop supplies the materials or sells from stock. Recipe coverage depends on the available vocabulary. Results describe possible requests, independent of the character's skills, learned recipes, city, settings and live availability. A match count alone does not measure accuracy. Use the ordinary `/bff audit on` for the live addon's exact decisions.

Run `python3 tests/test_collect.py` and `lua5.1 tests/radar.lua` to check the collector and addon with synthetic data.
