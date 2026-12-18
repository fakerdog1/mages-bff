# Builds the plain-text guide to the addon for AI assistants (and anyone who likes one text file):
#   site/llms-full.txt, site/fr/llms-full.txt   everything: tabs, every setting, every message, every feature
#   site/llms.txt, site/fr/llms.txt             a short card that points at it
#   site/llms-settings.txt, -messages, -features (and fr/): the same text in parts, for assistants that cut long files
# The settings, messages and versions come from the addon's own code (dump_guide.lua), the features from the same
# entries as the features pages (gen_features.py, gen_features_fr.py). Only the frame around them is written here.
# Run after the two page generators:  python3 site-tools/gen_ai.py      ads.py then puts the links on every page.
import json, os, re, runpy, subprocess, sys
from html.parser import HTMLParser
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
SITE = os.path.join(ROOT, "site")

class Md(HTMLParser):
    """The little HTML the feature entries use, as Markdown."""
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.o, self.lists, self.chat = [], [], 0
    def put(self, s): self.o.append(s)
    def handle_starttag(self, tag, attrs):
        cls = dict(attrs).get("class", "")
        if tag == "div" and "chat" in cls: self.chat += 1; self.put("\n")
        elif tag in ("ul", "ol"): self.lists.append([tag, 0]); self.put("\n")
        elif tag == "li":
            l = self.lists[-1]; l[1] += 1
            self.put("\n" + "  " * (len(self.lists) - 1) + ("%d. " % l[1] if l[0] == "ol" else "- "))
        elif tag == "p": self.put("\n  > " if self.chat else "\n")
        elif tag == "tr": self.put("\n- ")
        elif tag == "br": self.put("\n")
        elif tag in ("td", "th"): self.put(" ")
        elif tag in ("code", "kbd"): self.put("" if self.chat else "`")
        elif tag == "span" and cls == "ui": self.put('"')
        elif tag in ("b", "strong"): self.put("**")
        self.stack = getattr(self, "stack", []) + [(tag, cls)]
    def handle_endtag(self, tag):
        cls = ""
        for i in range(len(self.stack) - 1, -1, -1):
            if self.stack[i][0] == tag: cls = self.stack.pop(i)[1]; break
        if tag == "div" and "chat" in cls: self.chat -= 1; self.put("\n")
        elif tag in ("ul", "ol"): self.lists.pop(); self.put("\n")
        elif tag == "p": self.put("\n")
        elif tag in ("code", "kbd"): self.put("" if self.chat else "`")
        elif tag == "span" and cls == "ui": self.put('"')
        elif tag in ("b", "strong"): self.put("**")
    def handle_data(self, d): self.put(re.sub(r"\s+", " ", d))
def md(s):
    p = Md(); p.feed(s)
    t = "".join(p.o)
    t = re.sub(r" *\n *(?=\n)", "\n", t)
    t = re.sub(r"\n{2,}", "\n", t).strip("\n ")
    return t

def ascii_(s):  # the English guide is served without a charset: plain characters read right everywhere
    for a, b in (("’", "'"), ("‘", "'"), ("“", '"'), ("”", '"'), ("→", "->"), ("…", "..."), ("–", "-"), ("—", "-"),
                 (" ", " "), ("×", "x"), ("·", "-"), ("« ", '"'), (" »", '"'), ("«", '"'), ("»", '"')):
        s = s.replace(a, b)
    return s

T = {
"en": dict(
  title="Mage's BFF: the complete guide in plain text",
  partsh="This guide in parts", partsp="For a reader that cuts off long files, the same text is also there in shorter ones:",
  parts=[("settings", "Settings, tabs and commands", "every setting with its choices and default, the tabs and windows, commands and keys"),
    ("messages", "Messages and common questions", "every message with its default wording, why somebody was not invited, common questions"),
    ("features", "Features in detail", "each feature: when it acts, what it does, an example, its setting, its limits")],
  whole="The complete guide in one file",
  top="""Mage's BFF is a free addon suite for World of Warcraft on the WoW Forever client (interface 16001). It is for players who sell services in chat: mage portals, food and water, enchants, and everything other professions craft. It reads requests in chat, invites the customer, keeps a queue, shows the next thing to do, and keeps the books.

This one file describes the whole addon: the tabs, every setting with its choices and default, every message it can send, every feature, and answers to common questions. Names in "quotes" are written as the game shows them in English. The same text in French: https://wow-bff.com/fr/llms-full.txt""",
  facts=["Version {v}, beta. Free, MIT licence, no paid version, no adverts or donation requests in the game.", "Works in English and French clients, and reads requests in both languages.",
    "Website: https://wow-bff.com - features page with pictures: https://wow-bff.com/features.html", "Download: https://wow-bff.com/downloads/mages-bff-{v}.zip, CurseForge https://www.curseforge.com/wow/addons/mage-bff, Wago https://addons.wago.io/addons/mages-bff",
    "Help and ideas: Discord https://discord.gg/5tMBJrMn4V, or the form at https://wow-bff.com/feedback.html", "Source code: https://github.com/fakerdog1/mages-bff",
    "The suite is four addons: BFF (the core: desk, queue, chats, customers, earnings, adverts, community, settings), BFF_Mage, BFF_Enchanting and BFF_Professions. The last three add what they know how to sell; each is active only on a character that can use it. You do not need to be a mage.",
    "It never casts, trades, sends mail or removes anybody by itself where the game wants a click: the addon prepares the action and you press one button or one key."],
  install=["Unpack the zip. It holds four folders: BFF, BFF_Mage, BFF_Enchanting, BFF_Professions.", "Copy the four folders into `World of Warcraft/_forever_/Interface/AddOns`. To update, copy them over the old ones; settings and customers are kept.", "Restart the game (a /reload is enough only when an update says so).",
    "Type `/bff`. The first time, a short setup asks what you sell, your prices and how much the addon may do alone.", "Enchanters and crafters: open each profession window once, so the addon can read your recipes.",
    "Open the shop (the Open/Closed switch on the Desk, or `/bff open`). While the shop is closed the addon only lists requests and says nothing."],
  installh="Install and first start", factsh="In short",
  tabsh="The window and its tabs", tabsp="`/bff` opens the window. The tabs a character sees depend on what it can sell.",
  tabs=[("Desk", "The queue of customers you took on, in serving order, and under it \"Asking in chat\": requests heard but not taken yet. Open or close the shop here, see what you sell, start an advert."),
    ("Mage", "Mages only. Portals and teleports you can cast, runes, conjuring ranks, the food and water to keep ready, raid supply, gifts for big tips, lockboxes, coming to customers in other cities."),
    ("Enchanting", "Enchanters only. Your recipe book with a fee, a star and an on/off switch per enchant, how often each was asked for and done, orders with their materials, material prices, options, and what people wanted that you lack."),
    ("Professions", "Crafters only. The same for all other professions: recipes with fee, profit and materials, the craft queue, items kept ready to sell, cooldown crafts, missed requests."),
    ("Customers", "A card per customer: visits, payments and tips, tags, note, last conversation, block and delete. Rules for tags. Export and import."),
    ("Earnings", "Payments of this session and earlier, a session goal, gold per hour, and the business analysis over 7, 30 or 120 days: income, costs, profit and loss."),
    ("Community", "Other sellers with the addon: your communities, who is online and what they sell, customers passed on and thanks received, communities to join."),
    ("Adverts", "The Trade chat adverts: build one from choices or write your own, see exactly what people will read, let several take turns, and count the requests each brings. The game wants one click per advert."),
    ("Settings", "Everything listed under \"Every setting\" below. It has a search box."),
    ("Mage guide", "Mages only. Conjured food, water and gems by level, and the spells, scrolls and rewards worth collecting.")],
  winh="Other windows and buttons",
  wins=["Conversation windows: one small window per customer with the next step, their order, the chat with them and the materials still missing. Green border: in your group; purple: not yet. The corner button makes one large.",
    "The one-key bar: a small bar with one button that does the next thing for the whole shop. Bind a key to it.", "The pop-up for a new request, with Invite and Dismiss, and the reason when the addon leaves it to you.",
    "The shop button (`/bff shop`): a small Open/Closed switch on the screen.", "The Texts window (`/bff texts`): every message the addon sends, per language, to edit or switch off; your own trigger and ignore words.",
    "The log (`/bff log`): what the addon did and when, useful to find out why somebody was not invited.", "The Market panel (`/bffmarket`): what is asked for here and in other zones.", "The portal bar for mages (`/magebff bar`) and its options (`/magebff`).", "A minimap button: left click opens the window, right click opens Settings."],
  cmdh="Commands and keys",
  cmds=[("/bff", "open or close the window"), ("/bff open, /bff close", "open or close the shop"), ("/bff settings [section]", "open Settings, for example `/bff settings automation`"), ("/bff texts", "every message the addon sends"),
    ("/bff setup", "the first-run questions again"), ("/bff log", "what the addon did"), ("/bff test <message>", "how the addon reads a chat line; sends nothing"), ("/bff ad", "send the next advert (also works in a macro)"),
    ("/bff shop", "show or hide the shop button"), ("/bff bar", "show or hide the one-key bar"), ("/bff reset", "put the window back in the middle at its usual size"), ("/bff news", "what changed in this version"), ("/bff help", "the short list in chat"),
    ("/bffmarket", "the Market panel"), ("/magebff or /mbff", "mage options; with `bar`, `find` (say where you are) or `restock` (buy runes)")],
  keys="Keys can be bound under Options > Keybindings > BFF: do the next thing, open or close the window; for mages also: say where I am, show or hide the bar, and each portal and teleport.",
  seth="Every setting", setp="Settings tab, section by section, with the default of a new install. \"More options\" marks what is folded away at the bottom of a section. Changes apply at once. Prices, what is sold and the automation level belong to a character; customers, payments and texts are shared by all of them.",
  more="under More options", default="Default", choices="Choices", on="on", off="off", button="Button",
  sell="I sell: <service>", sellp="Every service has the same row: one tick to sell it or not, and",
  sellx="The guess choice is there for enchants and crafts only, not for mage services. A mage has Portals, Water, Food, Lockbox opening (off) and Come to you (off); an enchanter has Enchants; a crafter has one row per profession. Price choices for mage services: {mage}. For enchants: {ench}. For crafts also a fixed price.",
  pagesh="Options and buttons on the other tabs",
  msgh="Every message the addon can send", msgp="The text after each line is the default wording. All of them can be reworded or switched off in the Texts window (`/bff texts`), per language. Words in {braces} are filled in: {name} the customer, {service} what they asked for, {price} your price, {dests} the portals you have, {offer} what you sell, {reason} why not, {where} where you stand. One whisper per customer and visit; after that the addon speaks in party chat, and whispers again only to answer something they whispered. The first whisper of the day to a customer ends with \"(via Mage's BFF addon)\"; switch that off with Settings > Automation > \"Name the addon once a day per customer\".",
  feath="Every feature in detail", conh="Words used in this guide",
  faqh="Common questions",
  faq=[("Why was somebody not invited?", "Open the log (`/bff log`) or hover the button of their window: the addon gives its reason. The possible reasons are:"),
    ("How do I stop it whispering or inviting by itself?", "Settings > Automation: \"Show me only\" lists requests and does nothing alone. Or close the shop. Per service: Settings > What I sell, \"When they do not say which one\" and \"When I can only guess which one\"."),
    ("How do I change what it says?", "`/bff texts`. Empty the field or press Default to get the original back; untick a message to never send it."),
    ("It invites for something I do not want to sell.", "Untick the service in Settings > What I sell. For one enchant or recipe, switch it off in the Enchanting or Professions tab."),
    ("It does not know an enchant or recipe I have.", "Open that profession's window once. Recipes learned later are added by themselves."),
    ("A request was not noticed.", "Type `/bff test` followed by the message to see how it is read. Check Settings > Listening for the channel. Words in another language can be added in the Texts window under Words."),
    ("Can it advertise on its own?", "No. The game wants a click or key press for a message in a public channel: the Advertise button, the one-key bar, or a macro with `/bff ad`."),
    ("Can it run with the window closed?", "Yes. The window is only a view; requests, pop-ups, conversation windows and the one-key bar work without it."),
    ("Where is my data?", "In the game's SavedVariables folder on your computer. Nothing leaves the game. Other sellers with the addon see your zone, class, what you sell and whether your shop is open, unless \"Work with other BFF sellers\" is off; never prices, earnings, conversations or customers."),
    ("Does it work on other WoW versions?", "It is made for the WoW Forever client (interface 16001) only.")],
  shoph="For buyers: Shopper's BFF", shop="A separate small addon for customers, not for sellers: https://wow-bff.com/downloads/shoppers-bff-{sv}.zip (only on the website). When an enchanter or crafter sends a buyer the materials for an order, it turns them into a shopping list: each material and how many are still to buy, counting what is in the bags. One click makes an Auctionator shopping list; TSM users get a line to paste. Sellers with Mage's BFF send the exact list; from others it reads lines such as `2x[Strange Dust]`. Whisper `!ench` to an enchanter running Mage's BFF with browsing enabled. Pick a slot from the menu or whisper `!help` for an example. Use `!add <ench> <amount>` with an exact name, e.g. `!add fiery 2`. Guide at https://wow-bff.com/ench.html. Use Browse enchants to check prices and Add to cart to keep browsing. View cart shows the chosen enchants, quantities, total materials and what you need to bring. Checkout whispers `!checkout` to request one invitation for the whole order. The list stays available after checkout. `/shopper` shows the list again, `/shopper book` the last enchanting book. Install: copy the one folder, BFFShopper, into Interface/AddOns and restart the game.",
  newsh="What changed, newest first", wiph="Built, not yet tried in the real game",
  card="""# Mage's BFF

> A free addon suite for sellers on WoW Forever (World of Warcraft, interface 16001): reads portal, food, water, enchant and craft requests in chat, invites customers, keeps a queue, customer cards and earnings. English and French. Version {v}.

The complete guide is one plain text file, with the tabs, every setting and its default, every message and every feature.

## Guide

- [Complete guide in plain text](https://wow-bff.com/llms-full.txt): everything about the addon in one file (about {kb} KB)
- [Settings, tabs and commands](https://wow-bff.com/llms-settings.txt): every setting with its choices and default
- [Messages and common questions](https://wow-bff.com/llms-messages.txt): every message with its default wording, why somebody was not invited
- [Features in detail](https://wow-bff.com/llms-features.txt)
- [The complete guide in French](https://wow-bff.com/fr/llms-full.txt)

## Pages

- [Home](https://wow-bff.com/): what it is, download, install, commands
- [Features](https://wow-bff.com/features.html): the features with pictures
- [Feedback](https://wow-bff.com/feedback.html): report a bug or ask for something
- [Privacy](https://wow-bff.com/privacy.html)
- [Discord](https://discord.gg/5tMBJrMn4V), [source code](https://github.com/fakerdog1/mages-bff), [CurseForge](https://www.curseforge.com/wow/addons/mage-bff), [Wago](https://addons.wago.io/addons/mages-bff)
"""),
"fr": dict(
  title="Mage's BFF : le guide complet en texte brut",
  partsh="Ce guide en plusieurs parties", partsp="Pour un lecteur qui coupe les longs fichiers, le même texte existe aussi en fichiers plus courts :",
  parts=[("settings", "Réglages, onglets et commandes", "chaque réglage avec ses choix et sa valeur par défaut, les onglets et fenêtres, commandes et touches"),
    ("messages", "Messages et questions courantes", "chaque message avec sa formulation par défaut, pourquoi quelqu'un n'a pas été invité, questions courantes"),
    ("features", "Les fonctions en détail", "chaque fonction : quand elle agit, ce qu'elle fait, un exemple, son réglage, ses limites")],
  whole="Le guide complet en un seul fichier",
  top="""Mage's BFF est une suite d'addons gratuite pour World of Warcraft, sur le client WoW Forever (interface 16001). Elle s'adresse aux joueurs qui vendent des services dans le chat : portails de mage, nourriture et eau, enchantements, et tout ce que les autres métiers fabriquent. Elle lit les demandes dans le chat, invite le client, tient une file d'attente, montre la prochaine chose à faire et tient les comptes.

Ce seul fichier décrit tout l'addon : les onglets, chaque réglage avec ses choix et sa valeur par défaut, chaque message qu'il peut envoyer, chaque fonction, et les réponses aux questions courantes. Les noms entre « guillemets » sont écrits comme le jeu les montre en français. Le même texte en anglais : https://wow-bff.com/llms-full.txt""",
  facts=["Version {v}, bêta. Gratuit, licence MIT, pas de version payante, ni publicité ni appel aux dons dans le jeu.", "Fonctionne sur les clients français et anglais, et lit les demandes dans les deux langues.",
    "Site : https://wow-bff.com/fr/ - page des fonctions avec images : https://wow-bff.com/fr/features.html", "Téléchargement : https://wow-bff.com/downloads/mages-bff-{v}.zip, CurseForge https://www.curseforge.com/wow/addons/mage-bff, Wago https://addons.wago.io/addons/mages-bff",
    "Aide et idées : Discord https://discord.gg/5tMBJrMn4V, ou le formulaire https://wow-bff.com/fr/feedback.html", "Code source : https://github.com/fakerdog1/mages-bff",
    "La suite compte quatre addons : BFF (le cœur : comptoir, file, discussions, clients, recettes, annonces, entraide, réglages), BFF_Mage, BFF_Enchanting et BFF_Professions. Les trois derniers ajoutent ce qu'ils savent vendre ; chacun n'est actif que sur un personnage qui peut s'en servir. Il n'est pas nécessaire d'être mage.",
    "Il ne lance jamais de sort, n'échange pas et ne retire personne de lui-même là où le jeu exige un clic : l'addon prépare l'action et vous appuyez sur un bouton ou une touche."],
  install=["Décompressez le zip. Il contient quatre dossiers : BFF, BFF_Mage, BFF_Enchanting, BFF_Professions.", "Copiez les quatre dossiers dans `World of Warcraft/_forever_/Interface/AddOns`. Pour mettre à jour, copiez-les par-dessus les anciens ; réglages et clients sont conservés.", "Redémarrez le jeu (un /reload ne suffit que si la mise à jour le dit).",
    "Tapez `/bff`. La première fois, quelques questions : ce que vous vendez, vos prix, et ce que l'addon peut faire seul.", "Enchanteurs et artisans : ouvrez une fois la fenêtre de chaque métier pour que l'addon lise vos recettes.",
    "Ouvrez la boutique (l'interrupteur du Comptoir, ou `/bff open`). Boutique fermée, l'addon ne fait que lister les demandes et ne dit rien."],
  installh="Installation et premier lancement", factsh="En bref",
  tabsh="La fenêtre et ses onglets", tabsp="`/bff` ouvre la fenêtre. Les onglets visibles dépendent de ce que le personnage peut vendre.",
  tabs=[("Comptoir", "La file des clients que vous avez pris, dans l'ordre de service, et dessous les demandes entendues dans le chat mais pas encore prises. On y ouvre ou ferme la boutique, on voit ce qu'on vend, on lance une annonce."),
    ("Mage", "Mages seulement. Portails et téléportations disponibles, runes, rangs d'invocation, nourriture et eau à garder prêtes, approvisionnement de raid, cadeaux pour gros pourboires, coffres, déplacement vers les clients d'autres villes."),
    ("Enchantement", "Enchanteurs seulement. Votre livre de recettes avec un tarif, une étoile et un interrupteur par enchantement, combien de fois chacun a été demandé et fait, les commandes et leurs composants, les prix des composants, les options, et ce que les gens voulaient et que vous n'avez pas."),
    ("Métiers", "Artisans seulement. La même chose pour tous les autres métiers : recettes avec tarif, bénéfice et composants, file de fabrication, objets gardés prêts à vendre, fabrications à temps de recharge, demandes manquées."),
    ("Clients", "Une fiche par client : visites, paiements et pourboires, étiquettes, note, dernière conversation, blocage et suppression. Règles d'étiquettes. Export et import."),
    ("Recettes", "Les paiements de cette session et des précédentes, un objectif de session, l'or par heure, et l'analyse sur 7, 30 ou 120 jours : revenus, coûts, bénéfices et pertes."),
    ("Entraide", "Les autres vendeurs qui ont l'addon : vos communautés, qui est en ligne et ce qu'il vend, clients transmis et remerciements reçus, communautés à rejoindre."),
    ("Annonces", "Les annonces du canal Commerce : construites à partir de choix ou écrites par vous, avec l'aperçu exact, plusieurs à tour de rôle, et le compte des demandes que chacune apporte. Le jeu exige un clic par annonce."),
    ("Réglages", "Tout ce qui est listé plus bas sous « Tous les réglages ». Avec un champ de recherche."),
    ("Guide du mage", "Mages seulement. Nourriture, eau et gemmes invoquées par niveau, et les sorts, parchemins et récompenses à collectionner.")],
  winh="Autres fenêtres et boutons",
  wins=["Fenêtres de discussion : une petite fenêtre par client avec la prochaine étape, la commande, la conversation et les composants manquants. Bord vert : dans votre groupe ; violet : pas encore. Le bouton du coin en agrandit une.",
    "La barre à une touche : un bouton qui fait la prochaine chose pour toute la boutique. Associez-lui une touche.", "La carte qui annonce une nouvelle demande, avec Inviter et Écarter, et la raison quand l'addon vous laisse décider.",
    "Le bouton de boutique (`/bff shop`) : un petit interrupteur Ouvert/Fermé à l'écran.", "La fenêtre Textes (`/bff texts`) : chaque message que l'addon envoie, par langue, à modifier ou à couper ; vos propres mots déclencheurs et ignorés.",
    "Le journal (`/bff log`) : ce que l'addon a fait et quand, utile pour savoir pourquoi quelqu'un n'a pas été invité.", "Le panneau Marché (`/bffmarket`) : ce qui est demandé ici et dans les autres zones.", "La barre de portails des mages (`/magebff bar`) et ses options (`/magebff`).", "Un bouton sur la minicarte : clic gauche pour la fenêtre, clic droit pour les réglages."],
  cmdh="Commandes et touches",
  cmds=[("/bff", "ouvrir ou fermer la fenêtre"), ("/bff open, /bff close", "ouvrir ou fermer la boutique"), ("/bff settings [section]", "ouvrir les réglages, par exemple `/bff settings automation`"), ("/bff texts", "tous les messages de l'addon"),
    ("/bff setup", "revoir les premières questions"), ("/bff log", "ce que l'addon a fait"), ("/bff test <message>", "comment l'addon lit une ligne ; n'envoie rien"), ("/bff ad", "envoyer l'annonce suivante (marche aussi dans une macro)"),
    ("/bff shop", "montrer ou cacher le bouton de boutique"), ("/bff bar", "montrer ou cacher la barre à une touche"), ("/bff reset", "remettre la fenêtre au milieu, à sa taille habituelle"), ("/bff news", "les nouveautés de cette version"), ("/bff help", "la liste courte dans le chat"),
    ("/bffmarket", "le panneau Marché"), ("/magebff ou /mbff", "options du mage ; avec `bar`, `find` (dire où vous êtes) ou `restock` (acheter des runes)")],
  keys="Des touches peuvent être associées dans Options > Raccourcis > BFF : faire la prochaine chose, ouvrir ou fermer la fenêtre ; pour les mages aussi : dire où je suis, montrer ou cacher la barre, et chaque portail et téléportation.",
  seth="Tous les réglages", setp="Onglet Réglages, section par section, avec la valeur d'une nouvelle installation. « Plus d'options » désigne ce qui est replié en bas d'une section. Les changements s'appliquent tout de suite. Les prix, ce qui est vendu et le niveau d'automatisation sont propres à un personnage ; clients, paiements et textes sont communs à tous.",
  more="sous Plus d'options", default="Par défaut", choices="Choix", on="oui", off="non", button="Bouton",
  sell="Je vends : <service>", sellp="Chaque service a la même ligne : une case pour le vendre ou non, et",
  sellx="Le choix sur les suppositions n'existe que pour les enchantements et les fabrications, pas pour les services de mage. Un mage a Portails, Eau, Nourriture, Ouverture de coffres (non) et Je viens à vous (non) ; un enchanteur a Enchantements ; un artisan a une ligne par métier. Prix possibles pour les services de mage : {mage}. Pour les enchantements : {ench}. Pour les fabrications, aussi un prix fixe.",
  pagesh="Options et boutons des autres onglets",
  msgh="Tous les messages que l'addon peut envoyer", msgp="Le texte après chaque ligne est la formulation par défaut. Tous peuvent être reformulés ou coupés dans la fenêtre Textes (`/bff texts`), par langue. Les mots entre {accolades} sont remplis : {name} le client, {service} ce qu'il a demandé, {price} votre prix, {dests} vos portails, {offer} ce que vous vendez, {reason} la raison, {where} où vous êtes. Un chuchotement par client et par visite ; ensuite l'addon parle dans le chat de groupe, et ne chuchote de nouveau que pour répondre à un chuchotement. Le premier chuchotement de la journée à un client se termine par « (via l'addon Mage's BFF) » ; cela se coupe dans Réglages > Automatisation.",
  feath="Toutes les fonctions en détail", conh="Les mots de ce guide",
  faqh="Questions courantes",
  faq=[("Pourquoi quelqu'un n'a-t-il pas été invité ?", "Ouvrez le journal (`/bff log`) ou survolez le bouton de sa fenêtre : l'addon donne sa raison. Les raisons possibles :"),
    ("Comment l'empêcher de chuchoter ou d'inviter tout seul ?", "Réglages > Automatisation : le premier niveau ne fait que lister les demandes. Ou fermez la boutique. Par service : Réglages > Ce que je vends, « Quand ils ne disent pas lequel » et « Quand je ne peux que deviner lequel »."),
    ("Comment changer ce qu'il dit ?", "`/bff texts`. Le bouton Par défaut remet le texte d'origine ; décochez un message pour ne jamais l'envoyer."),
    ("Il invite pour quelque chose que je ne veux pas vendre.", "Décochez le service dans Réglages > Ce que je vends. Pour un seul enchantement ou une seule recette, coupez-le dans l'onglet Enchantement ou Métiers."),
    ("Il ne connaît pas un enchantement ou une recette que j'ai.", "Ouvrez une fois la fenêtre de ce métier. Les recettes apprises ensuite s'ajoutent toutes seules."),
    ("Une demande n'a pas été remarquée.", "Tapez `/bff test` suivi du message pour voir comment il est lu. Vérifiez le canal dans Réglages > Écoute. Des mots d'une autre langue s'ajoutent dans la fenêtre Textes, sous Mots."),
    ("Peut-il faire de la publicité tout seul ?", "Non. Le jeu exige un clic ou une touche pour un message dans un canal public : le bouton Annoncer, la barre à une touche, ou une macro avec `/bff ad`."),
    ("Fonctionne-t-il fenêtre fermée ?", "Oui. La fenêtre n'est qu'une vue ; demandes, cartes, fenêtres de discussion et barre à une touche marchent sans elle."),
    ("Où sont mes données ?", "Dans le dossier SavedVariables du jeu, sur votre ordinateur. Rien ne sort du jeu. Les autres vendeurs qui ont l'addon voient votre zone, votre classe, ce que vous vendez et si votre boutique est ouverte, sauf si « Travailler avec les autres vendeurs BFF » est décoché ; jamais vos prix, gains, conversations ou clients."),
    ("Fonctionne-t-il sur d'autres versions de WoW ?", "Il est fait uniquement pour le client WoW Forever (interface 16001).")],
  shoph="Pour les acheteurs : Shopper's BFF", shop="Un petit addon séparé pour les clients, pas pour les vendeurs : https://wow-bff.com/downloads/shoppers-bff-{sv}.zip (seulement sur le site). Quand un enchanteur ou un artisan envoie à un acheteur les composants de sa commande, il en fait une liste de courses : chaque composant et combien il en reste à acheter, sacs compris. Un clic crée une liste Auctionator ; les utilisateurs de TSM ont une ligne à coller. Les vendeurs qui ont Mage's BFF envoient la liste exacte ; des autres, il lit des lignes comme `2x[Strange Dust]`. Chuchotez `!ench` à un enchanteur qui utilise Mage's BFF avec la recherche activée. Choisissez une pièce dans le menu ou chuchotez `!aide` pour voir un exemple. Utilisez `!ajouter <enchant> <quantité>` avec le nom exact, par exemple `!ajouter arme flamboyante 2`. Guide sur https://wow-bff.com/fr/ench.html. Cliquez sur Voir les enchantements pour consulter les prix, puis sur Ajouter pour continuer vos achats. Voir panier affiche les enchantements choisis, les quantités, le total des composants et ce que vous devez apporter. Passer commande chuchote `!commander` pour demander une seule invitation pour toute la commande. La liste reste disponible après la commande. `/shopper` remontre la liste, `/shopper livre` le dernier livre d'enchantement. Installation : copiez le seul dossier, BFFShopper, dans Interface/AddOns et redémarrez le jeu.",
  newsh="Ce qui a changé, du plus récent au plus ancien", wiph="Construit, pas encore essayé dans le vrai jeu",
  card="""# Mage's BFF

> Une suite d'addons gratuite pour les vendeurs de WoW Forever (World of Warcraft, interface 16001) : lit les demandes de portails, nourriture, eau, enchantements et fabrications dans le chat, invite les clients, tient la file, les fiches clients et les comptes. Français et anglais. Version {v}.

Le guide complet est un seul fichier texte : les onglets, chaque réglage et sa valeur par défaut, chaque message et chaque fonction.

## Guide

- [Guide complet en texte brut](https://wow-bff.com/fr/llms-full.txt) : tout l'addon dans un fichier (environ {kb} Ko)
- [Réglages, onglets et commandes](https://wow-bff.com/fr/llms-settings.txt) : chaque réglage avec ses choix et sa valeur par défaut
- [Messages et questions courantes](https://wow-bff.com/fr/llms-messages.txt) : chaque message, pourquoi quelqu'un n'a pas été invité
- [Les fonctions en détail](https://wow-bff.com/fr/llms-features.txt)
- [Le guide complet en anglais](https://wow-bff.com/llms-full.txt)

## Pages

- [Accueil](https://wow-bff.com/fr/)
- [Fonctions](https://wow-bff.com/fr/features.html)
- [Retours](https://wow-bff.com/fr/feedback.html)
- [Discord](https://discord.gg/5tMBJrMn4V), [code source](https://github.com/fakerdog1/mages-bff), [CurseForge](https://www.curseforge.com/wow/addons/mage-bff), [Wago](https://addons.wago.io/addons/mages-bff)
"""),
}
# what the built-not-tried list of the features page says
def wip(page):
    s = open(page, encoding="utf-8").read()
    s = s[s.index('id="wip"'):]
    return md(s[s.index("<ul>"):s.index("</ul>") + 5])

def part(t, x):
    """One control of a settings row: its default and its choices."""
    if x["kind"] == "choice": return "%s: %s. %s: %s" % (t["choices"], ", ".join('"%s"' % c for c in x["choices"]), t["default"], '"%s"' % x["default"])
    if x["kind"] == "tick": return "%s: %s" % (t["default"], t[x["default"]])
    if x["kind"] == "field": return "%s: %s" % (t["default"], x["default"]) if x["default"] else ""
    return '%s: "%s"' % (t["button"], x["button"]) if x.get("button") else ""

def build(lang):
    t = T[lang]
    out = subprocess.run(["lua5.1", "site-tools/dump_guide.lua", "frFR" if lang == "fr" else "enUS"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    d = json.loads(out)
    keep = sys.stdout
    sys.stdout = open(os.devnull, "w")
    try: g = runpy.run_path(os.path.join(HERE, "gen_features_fr.py" if lang == "fr" else "gen_features.py"))
    finally: sys.stdout = keep
    v = d["version"]
    sv = re.search(r"## Version: (\S+)", open(os.path.join(ROOT, "BFFShopper", "BFFShopper.toc"), encoding="utf-8").read()).group(1)
    o = ["# " + t["title"], "", t["top"], ""]
    def head(s, n=2): o.extend(["", "#" * n + " " + s, ""])
    base = "https://wow-bff.com/" + ("fr/" if lang == "fr" else "")
    head(t["partsh"]); o += [t["partsp"], ""] + ["- %sllms-%s.txt: %s" % (base, k, b) for k, _, b in t["parts"]]
    head(t["factsh"]); o += ["- " + f.replace("{v}", v) for f in t["facts"]]
    head(t["installh"]); o += ["%d. %s" % (i + 1, s) for i, s in enumerate(t["install"])]
    head(t["tabsh"]); o += [t["tabsp"], ""]
    names = [x["title"] for x in d["tabs"]]
    missing = [n for n in names if n not in [a for a, _ in t["tabs"]]]
    assert not missing, ("a tab without a line in gen_ai.py", lang, missing)
    o += ["- %s: %s" % x for x in t["tabs"]]
    head(t["winh"]); o += ["- " + w for w in t["wins"]]
    head(t["cmdh"]); o += ["- `%s`: %s" % c for c in t["cmds"]] + ["", t["keys"]]
    head(t["seth"]); o.append(t["setp"])
    for s in d["settings"]:
        head(s["title"], 3)
        sold = [r for r in s["rows"] if len(r["parts"]) > 4] if s["id"] == "sell" else []
        if sold:
            o.append("- **%s** %s:" % (t["sell"], t["sellp"]))
            longest = max(sold, key=lambda r: len(r["parts"]))
            for x in longest["parts"][1:]:
                if not x.get("label"): continue
                bits = [x["tip"]]
                if x["kind"] == "tick" or (x["kind"] == "choice" and x is not longest["parts"][1]): bits.append(part(t, x) + ".")
                o.append('  - "%s": %s' % (x["label"].rstrip(" :"), " ".join(b for b in bits if b)))
            def modes(r): return ", ".join('"%s"' % c for c in r["parts"][1]["choices"])
            o.append("  - " + t["sellx"].format(mage=modes(sold[0]), ench=modes(longest)))
        for r in s["rows"]:
            if r in sold: continue
            if r.get("note"):
                # not the lines that only show the state of the moment (the advert as it reads now, what is stored)
                if len(r["note"]) > 40 and s["id"] != "data" and "/w me" not in r["note"]: o.append("- " + r["note"])
                continue
            bits = [b for b in (part(t, x) for x in r["parts"]) if b]
            line = "- **%s**%s." % (r["text"].rstrip("."), " (%s)" % t["more"] if r["more"] else "")
            o.append(" ".join([line] + [b + "." for b in bits] + [r["tip"]]))
    head(t["pagesh"])
    skip = {"desk"}
    for p in d["pages"]:
        parts = [x for x in p["parts"] if p["id"] not in skip and x["label"] not in ("ACTIVE", "resting", "ACTIVE.", "ACTIVE")]
        if not parts: continue
        head(p["title"], 3)
        o += ['- "%s": %s' % (x["label"].rstrip(" :"), x["tip"]) for x in parts]
    head(t["msgh"]); o += [t["msgp"], ""]
    o += ['- %s. %s: `%s`' % (m["how"], m["when"], m["text"]) for m in d["messages"] if m["text"] and m["key"] != "ad"]
    head(t["faqh"])
    for i, (a, b) in enumerate(t["faq"]):
        o += ["**%s** %s" % (a, b)]
        if i == 0: o += ["- " + r.replace("%s", "...") for r in d["reasons"]]
        o.append("")
    head(t["conh"]); o += ["- **%s**: %s" % (md(b), md(c)) for _, b, c in g["CONCEPTS"]]
    head(t["feath"])
    for sid, title, tag, tcls, intro, entries in g["S"]:
        head("%s (%s)" % (md(title), tag), 3); o.append(md(intro))
        for eid, etitle, what, rows in entries:
            head(md(etitle), 4); o.append(md(what))
            for key, body in rows:
                b = md(body)
                o.append("- **%s:** %s" % (g["LABEL"][key], b.replace("\n", "\n  ")))
    head(t["shoph"]); o.append(t["shop"].replace("{sv}", sv))
    head(t["wiph"]); o.append(wip(os.path.join(SITE, "fr" if lang == "fr" else "", "features.html")))
    head(t["newsh"])
    for n in d["news"]:
        o.append("**%s**" % n["version"]); o += ["- " + x for x in n["lines"]]; o.append("")
    text = re.sub(r"\n{3,}", "\n\n", "\n".join(o)).strip() + "\n"
    # cut at the headings of the first rank, so a part never says anything the whole does not
    cuts = {}
    for piece in re.split(r"\n(?=## )", text)[1:]: cuts[piece.split("\n", 1)[0][3:]] = piece.strip()
    wanted = {"settings": ["factsh", "installh", "tabsh", "winh", "cmdh", "seth", "pagesh"], "messages": ["factsh", "msgh", "faqh", "shoph"], "features": ["conh", "feath", "wiph"]}
    files = {"llms-full.txt": text}
    for k, title, what in t["parts"]:
        files["llms-%s.txt" % k] = "# Mage's BFF %s: %s\n\n%s: %sllms-full.txt\n\n%s\n" % (v, title[0].lower() + title[1:], t["whole"], base, "\n\n".join(cuts[t[h]] for h in wanted[k]))
    folder = os.path.join(SITE, "fr") if lang == "fr" else SITE
    for name in files if lang == "en" else ():
        text = ascii_(files[name])
        left = sorted(set(c for c in text if ord(c) > 126)) if name == "llms-full.txt" else []
        files[name] = "".join(c if ord(c) < 127 else {"é": "e", "è": "e", "ê": "e", "à": "a", "ç": "c", "â": "a", "ô": "o", "î": "i", "û": "u", "œ": "oe", "É": "E", "ï": "i", "ù": "u"}.get(c, "?") for c in text)
        if left: print("accents written plain in the English guide:", "".join(left))
    text = files["llms-full.txt"]
    size = len(text.encode("utf-8"))
    mark = "﻿" if lang == "fr" else ""  # no charset is sent with a .txt: the mark tells a browser it is UTF-8
    for name, x in files.items(): open(os.path.join(folder, name), "w", encoding="utf-8").write(mark + x)
    print(lang, "parts:", {n: len(x) for n, x in files.items()})
    open(os.path.join(folder, "llms.txt"), "w", encoding="utf-8").write(mark + t["card"].replace("{v}", v).replace("{kb}", str(round(size / 1000))))
    print(lang, "guide:", size, "bytes,", len(text.split()), "words,", sum(len(s["rows"]) for s in d["settings"]), "settings rows,", sum(len(s[5]) for s in g["S"]), "features")

if __name__ == "__main__":
    build("en"); build("fr")
