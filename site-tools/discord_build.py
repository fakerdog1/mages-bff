# Builds the Mage's BFF Discord server through the bot. Safe to run again: things are found by name first.
# Token: .secrets/discord-token.txt (never printed). Run: python3 site-tools/discord_build.py
import json, os, sys, time, urllib.request, urllib.error
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TOKEN = open(os.path.join(ROOT, ".secrets", "discord-token.txt")).read().strip()
G = "1579545329416544259"
API = "https://discord.com/api/v10"
def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": "Bot " + TOKEN, "Content-Type": "application/json", "User-Agent": "DiscordBot (https://wow-bff.com, 1.0)"})
    for _ in range(5):
        try:
            with urllib.request.urlopen(req) as r:
                raw = r.read()
                time.sleep(0.4)
                return json.loads(raw) if raw else None
        except urllib.error.HTTPError as e:
            if e.code == 429:
                time.sleep(float(json.loads(e.read()).get("retry_after", 2)) + 0.5); continue
            sys.exit("%s %s -> %s %s" % (method, path, e.code, e.read().decode()[:300]))
VIEW, SEND, THREADS, REACT = 0x400, 0x800, 0x800000000 | 0x1000000000 | 0x4000000000, 0x40
EVERYONE = G
chans = call("GET", "/guilds/%s/channels" % G)
roles = call("GET", "/guilds/%s/roles" % G)
me = call("GET", "/users/@me")["id"]
def role(name, color, hoist=False):
    for r in roles:
        if r["name"] == name: return r["id"]
    r = call("POST", "/guilds/%s/roles" % G, {"name": name, "color": color, "hoist": hoist, "mentionable": True, "permissions": "0"})
    roles.append(r); return r["id"]
def chan(name, typ, parent=None, topic=None, overwrites=None, old=None):
    for c in chans:
        if c["type"] == typ and c["name"] in (name, old) and (old or c.get("parent_id") == parent or typ == 4):
            body = {"name": name, "parent_id": parent}
            if topic: body["topic"] = topic
            if overwrites is not None: body["permission_overwrites"] = overwrites
            c.update(call("PATCH", "/channels/%s" % c["id"], body)); return c["id"]
    body = {"name": name, "type": typ, "parent_id": parent}
    if topic: body["topic"] = topic
    if overwrites is not None: body["permission_overwrites"] = overwrites
    c = call("POST", "/guilds/%s/channels" % G, body); chans.append(c); return c["id"]
def say(cid, text):
    for m in call("GET", "/channels/%s/messages?limit=20" % cid):
        if m["author"]["id"] == me:
            if m["content"] != text: call("PATCH", "/channels/%s/messages/%s" % (cid, m["id"]), {"content": text})
            return
    call("POST", "/channels/%s/messages" % cid, {"content": text, "flags": 4})

author = role("Author", 0xFFBE3D, True)
helper = role("Helper", 0x74E0FF, True)
tester = role("Tester", 0x9B7BFF)
READ_ONLY = [{"id": EVERYONE, "type": 0, "deny": str(SEND | THREADS), "allow": str(VIEW | REACT)},
             {"id": author, "type": 0, "allow": str(SEND)}, {"id": me, "type": 1, "allow": str(SEND | VIEW)}]
HIDDEN = [{"id": EVERYONE, "type": 0, "deny": str(VIEW)}, {"id": author, "type": 0, "allow": str(VIEW)},
          {"id": helper, "type": 0, "allow": str(VIEW)}, {"id": me, "type": 1, "allow": str(VIEW | SEND)}]

info = chan("Start here", 4, overwrites=READ_ONLY)
welcome = chan("welcome", 0, info, "What Mage's BFF is and where things are.", READ_ONLY)
rules = chan("rules", 0, info, "Short and plain.", READ_ONLY)
news = chan("announcements", 5, info, "New versions and what changed.", READ_ONLY)
dl = chan("download", 0, info, "Where to get the addon and how to install it.", READ_ONLY)
comm = chan("Community", 4, old="Text Channels", overwrites=[])
general = chan("general", 0, comm, "Anything about selling services in WoW Forever.")
shops = chan("show-your-shop", 0, comm, "Screenshots of your setup, your adverts, your best night.")
fr = chan("francais", 0, comm, "Le salon en français.")
helpc = chan("Help and feedback", 4, overwrites=[])
helpch = chan("help", 0, helpc, "Something not working? Say what you did, what happened, and paste any red error text.")
bugs = chan("bug-reports", 0, helpc, "One bug per message: what you did, what you expected, what happened. A screenshot helps.")
ideas = chan("ideas", 0, helpc, "What should the addon do that it does not?")
staff = chan("Staff", 4, overwrites=HIDDEN)
inbox = chan("feedback-inbox", 0, staff, "Messages sent from the feedback form on wow-bff.com.", HIDDEN)
staffch = chan("staff", 0, staff, "Private.", HIDDEN)

say(welcome, "# Mage's BFF\nA free addon for **WoW Forever** that runs your shop from chat: it reads requests, keeps a queue, opens a small window per customer, and tells you the next thing to do. For mages, enchanters and crafters. English and French.\n\n"
    "**Website and download:** https://wow-bff.com\n**Every feature explained:** https://wow-bff.com/features.html\n\n"
    "**Where to go**\n<#%s> get it and install it\n<#%s> new versions\n<#%s> questions\n<#%s> something is broken\n<#%s> something is missing\n<#%s> pour les francophones\n\n"
    "The addon is in beta. It is free, shows you no adverts in the game, and never posts in chat on a timer." % (dl, news, helpch, bugs, ideas, fr))
say(rules, "# Rules\n1. Be decent to each other. No insults, no harassment.\n2. No selling gold or accounts for real money, no botting, no cheats.\n3. No spam and no advertising other servers or services.\n4. English or French. Keep French in <#%s> so everyone can follow.\n5. Bugs go in <#%s>, one per message, so they do not get lost.\n\nBreaking these gets a warning, then a ban." % (fr, bugs))
say(dl, "# Download\n**https://wow-bff.com** has the current version.\nAlso on **CurseForge**: <https://www.curseforge.com/wow/addons/mage-bff> and **Wago**: <https://addons.wago.io/addons/mages-bff> (their apps update it for you).\n\n**Install**\n1. Close the game.\n2. Unzip the download.\n3. Copy the folders that start with `BFF` into `World of Warcraft\\_forever_\\Interface\\AddOns`.\n4. Start the game and type `/bff`.\n\n**Update:** delete the old `BFF` folders first, then do the same. Your customers and settings are kept; they live in a different folder.")
g = call("GET", "/guilds/%s" % G)
call("PATCH", "/guilds/%s" % G, {"system_channel_id": general, "description": "Mage's BFF: a free WoW Forever addon that runs your shop from chat."})
hooks = [h for h in call("GET", "/channels/%s/webhooks" % inbox) if h["name"] == "Site feedback"]
hook = hooks[0] if hooks else call("POST", "/channels/%s/webhooks" % inbox, {"name": "Site feedback"})
open(os.path.join(ROOT, ".secrets", "discord-webhook.txt"), "w").write("https://discord.com/api/webhooks/%s/%s\n" % (hook["id"], hook["token"]))
inv = [i for i in call("GET", "/channels/%s/invites" % welcome) if i["max_age"] == 0]
inv = inv[0] if inv else call("POST", "/channels/%s/invites" % welcome, {"max_age": 0, "max_uses": 0, "unique": False})
open(os.path.join(ROOT, ".secrets", "discord-invite.txt"), "w").write("https://discord.gg/%s\n" % inv["code"])
owner = g["owner_id"]
call("PUT", "/guilds/%s/members/%s/roles/%s" % (G, owner, author))
print("built; invite https://discord.gg/%s" % inv["code"])
