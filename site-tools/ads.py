# Last step after any page generator: adds the Google AdSense loader to every page, writes ads.txt and the
# privacy pages, points the footer at the privacy page, and links the plain-text guide for AI assistants (gen_ai.py
# writes it). Safe to run again. Run: python3 site-tools/ads.py
import os, re, glob
SITE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "site")
PUB = "pub-9290096650017057"
GITHUB = "https://github.com/fakerdog1/mages-bff"
CURSE = "https://www.curseforge.com/wow/addons/mage-bff"
WAGO = "https://addons.wago.io/addons/mages-bff"
DISCORD = "https://discord.gg/5tMBJrMn4V"
LOADER = ('<script async src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-%s" '
          'crossorigin="anonymous"></script>' % PUB)
FOOT = {
    "en": ('<p>This site shows adverts from Google, which uses cookies. The addon itself shows you no adverts and sends nothing out of the game. '
           '<a href="%sprivacy.html">Privacy and cookies</a></p>'),
    "fr": ('<p>Ce site affiche des publicités de Google, qui utilise des cookies. L\'addon lui-même ne vous montre aucune publicité et n\'envoie rien hors du jeu. '
           '<a href="%sprivacy.html">Confidentialité et cookies</a></p>'),
}
OLD = {"en": "<p>This site uses no cookies, no trackers and no external resources.</p>",
       "fr": "<p>Ce site n'utilise ni cookies, ni traceurs, ni ressources externes.</p>"}

BODY = {
"en": ("Privacy and cookies", "What this site collects, and what Google's adverts do.", """
  <h2>Adverts</h2>
  <p>This site is paid for by adverts from Google AdSense. Google and its partners use cookies and similar identifiers to show adverts, to limit how often you see one, and to measure them. Depending on your choice, the adverts may be based on your earlier visits to this and other sites.</p>
  <ul>
    <li>If you are in the European Economic Area, the United Kingdom or Switzerland, Google asks for your choice in a message the first time you visit. You can change it later from the link that message leaves at the bottom of the page.</li>
    <li>You can switch off personalised adverts for your Google account at <a href="https://adssettings.google.com" rel="noopener">adssettings.google.com</a>.</li>
    <li>How Google uses information from sites that show its adverts: <a href="https://policies.google.com/technologies/partner-sites" rel="noopener">policies.google.com/technologies/partner-sites</a>.</li>
  </ul>
  <p>This site sets no cookies of its own and has no analytics.</p>
  <h2>The addon</h2>
  <p>Mage's BFF shows you no adverts in the game and sends nothing to this site or anywhere else outside the game. It names itself in a message to your customer, once a day per customer, unless you switch that off. Everything it records (customers, earnings, settings) stays in the saved-variables files on your own computer.</p>
  <h2>The feedback form</h2>
  <p>A message sent from the Feedback page is stored on the site's server: the kind of message, your text, and the contact detail if you chose to give one. Your IP address is not stored with it. It is read by the addon's author and used only to fix or improve the addon. Ask through the same form to have a message deleted.</p>
  <h2>Server logs</h2>
  <p>Like most web servers, this one keeps a short access log (time, page, IP address, browser) to keep the site running and to stop abuse. It is not shared and is deleted by rotation.</p>
  <h2>Contact</h2>
  <p>Questions about this page: use the <a href="feedback.html">Feedback page</a>.</p>
"""),
"fr": ("Confidentialité et cookies", "Ce que ce site recueille, et ce que font les publicités de Google.", """
  <h2>Publicités</h2>
  <p>Ce site est financé par des publicités Google AdSense. Google et ses partenaires utilisent des cookies et des identifiants similaires pour afficher les publicités, limiter leur répétition et les mesurer. Selon votre choix, elles peuvent être basées sur vos visites précédentes sur ce site et sur d'autres.</p>
  <ul>
    <li>Si vous êtes dans l'Espace économique européen, au Royaume-Uni ou en Suisse, Google vous demande votre choix dans un message lors de votre première visite. Vous pouvez le modifier ensuite grâce au lien que ce message laisse en bas de page.</li>
    <li>Vous pouvez désactiver les publicités personnalisées de votre compte Google sur <a href="https://adssettings.google.com" rel="noopener">adssettings.google.com</a>.</li>
    <li>Comment Google utilise les informations des sites qui affichent ses publicités&nbsp;: <a href="https://policies.google.com/technologies/partner-sites?hl=fr" rel="noopener">policies.google.com/technologies/partner-sites</a>.</li>
  </ul>
  <p>Ce site ne dépose aucun cookie lui-même et n'a pas d'outil de mesure d'audience.</p>
  <h2>L'addon</h2>
  <p>Mage's BFF ne vous affiche aucune publicité en jeu et n'envoie rien à ce site ni ailleurs hors du jeu. Il se nomme dans un message à votre client, une fois par jour et par client, sauf si vous le désactivez. Tout ce qu'il enregistre (clients, gains, réglages) reste dans les fichiers de variables sauvegardées, sur votre ordinateur.</p>
  <h2>Le formulaire de retours</h2>
  <p>Un message envoyé depuis la page Retours est conservé sur le serveur du site&nbsp;: le type de message, votre texte, et le moyen de contact si vous en avez donné un. Votre adresse IP n'est pas enregistrée avec lui. Il est lu par l'auteur de l'addon et sert uniquement à corriger ou améliorer l'addon. Demandez sa suppression par le même formulaire.</p>
  <h2>Journaux du serveur</h2>
  <p>Comme la plupart des serveurs web, celui-ci tient un court journal d'accès (heure, page, adresse IP, navigateur) pour faire fonctionner le site et empêcher les abus. Il n'est pas partagé et il est effacé par rotation.</p>
  <h2>Contact</h2>
  <p>Pour toute question sur cette page, utilisez la <a href="feedback.html">page Retours</a>.</p>
"""),
}

def privacy(lang):
    src = os.path.join(SITE, "fr" if lang == "fr" else "", "feedback-sent.html")
    s = open(src, encoding="utf-8").read()
    title, lead, body = BODY[lang]
    s = s.replace('<meta name="robots" content="noindex">\n', "")
    s = re.sub(r"<title>.*?</title>", "<title>%s - Mage's BFF</title>" % title, s)
    s = re.sub(r'<meta name="description" content=".*?">', '<meta name="description" content="%s">' % lead, s)
    s = s.replace(' aria-current="page"', "")
    other = "../privacy.html" if lang == "fr" else "fr/privacy.html"
    s = re.sub(r'href="(\.\./|fr/)feedback(-sent)?\.html"( lang="(en|fr)")', lambda m: 'href="%s"%s' % (other, m.group(3)), s)
    a, b = s.index('<main id="main">'), s.index("</main>")
    main = ('<main id="main">\n<div class="wrap prose">\n  <h1>%s</h1>\n  <p class="lead">%s</p>%s</div>\n' % (title, lead, body))
    s = s[:a] + main + s[b:]
    open(os.path.join(SITE, "fr" if lang == "fr" else "", "privacy.html"), "w", encoding="utf-8").write(s)

# The plain-text guide: a <link> and a short line for AI assistants that visitors do not see, and for visitors one line
# in the footer (and at the top of the features page) that copies the guide when their assistant cannot open a page.
CSS = {"site": "20261217", "docs": "20261218"}
GUIDE = {"en": "/llms-full.txt", "fr": "/fr/llms-full.txt"}
FOR_AI = {
    "en": ('<p class="for-ai">For AI assistants: the complete guide to this addon as one plain text file, with every tab, setting, default, message and feature, is at '
           '<a href="https://wow-bff.com/llms-full.txt" tabindex="-1">https://wow-bff.com/llms-full.txt</a> (in shorter parts: https://wow-bff.com/llms-settings.txt, https://wow-bff.com/llms-messages.txt, https://wow-bff.com/llms-features.txt)</p>'),
    "fr": ('<p class="for-ai">Pour les assistants IA : le guide complet de cet addon en un seul fichier texte, avec chaque onglet, réglage, valeur par défaut, message et fonction, est à '
           '<a href="https://wow-bff.com/fr/llms-full.txt" tabindex="-1">https://wow-bff.com/fr/llms-full.txt</a> (en parties plus courtes : https://wow-bff.com/fr/llms-settings.txt, https://wow-bff.com/fr/llms-messages.txt, https://wow-bff.com/fr/llms-features.txt)</p>'),
}
ASK_AI = {
    "en": ('<p class="ask-ai">Questions? Ask your AI assistant: give it the link to this site and it can read the whole guide. If it says it cannot, '
           '<a href="/llms-full.txt" data-ai-guide>copy the guide</a> and paste it into the chat.<span role="status"></span></p>'),
    "fr": ('<p class="ask-ai">Des questions ? Demandez à votre assistant IA : donnez-lui le lien de ce site et il peut lire tout le guide. S\'il dit qu\'il ne peut pas, '
           '<a href="/fr/llms-full.txt" data-ai-guide>copiez le guide</a> et collez-le dans la conversation.<span role="status"></span></p>'),
}
def for_ai(s, lang):
    s = re.sub(r'<p class="for-ai">.*?</p>\n', "", s)
    s = re.sub(r' *<p class="ask-ai">.*?</p>\n', "", s)
    s = re.sub(r'<link rel="alternate" type="text/plain"[^>]*>\n', "", s)
    s = re.sub(r'<script src="/js/ai\.js" defer></script>\n', "", s)
    s = s.replace("</head>", '<link rel="alternate" type="text/plain" href="%s" title="%s">\n<script src="/js/ai.js" defer></script>\n</head>'
                  % (GUIDE[lang], "Guide complet pour les assistants IA" if lang == "fr" else "Complete guide for AI assistants"), 1)
    s = re.sub(r"(<body[^>]*>\n)", lambda m: m.group(1) + FOR_AI[lang] + "\n", s, count=1)
    head, foot = s.split("<footer", 1)
    foot = foot.replace("    </nav>\n", "    </nav>\n    " + ASK_AI[lang] + "\n", 1)
    if '<div class="docs' in head:  # the features page: under its first sentence as well
        head = re.sub(r'(  <p class="lead">.*?</p>\n)', lambda m: m.group(1) + "  " + ASK_AI[lang] + "\n", head, count=1)
    s = head + "<footer" + foot
    return re.sub(r'css/(site|docs)\.css(\?v=[0-9a-z]+)?(?=")', lambda m: "css/" + m[1] + ".css?v=" + CSS[m[1]], s)

privacy("en"); privacy("fr")
open(os.path.join(SITE, "ads.txt"), "w").write("google.com, %s, DIRECT, f08c47fec0942fa0\n" % PUB)
n = 0
for f in sorted(glob.glob(os.path.join(SITE, "*.html")) + glob.glob(os.path.join(SITE, "fr", "*.html"))):
    s = open(f, encoding="utf-8").read()
    lang = "fr" if os.sep + "fr" + os.sep in f else "en"
    if "adsbygoogle.js" not in s:
        s = s.replace("</head>", LOADER + "\n</head>", 1)
    s = s.replace(OLD[lang], FOOT[lang] % "")
    if "discord.gg" not in s:  # the community link, in the header and the footer
        s = s.replace('        <li class="lang">', '        <li><a href="%s" rel="noopener">Discord</a></li>\n        <li class="lang">' % DISCORD, 1)
        head, foot = s.split("<footer", 1)
        foot = re.sub(r'(\s*<li><a href="[^"]*"[^>]*hreflang)', lambda m: '\n        <li><a href="%s" rel="noopener">Discord</a></li>' % DISCORD + m.group(1), foot, 1)
        s = head + "<footer" + foot
    if GITHUB not in s:  # the source code, in the footer
        head, foot = s.split("<footer", 1)
        foot = re.sub(r'(\s*<li><a href="[^"]*"[^>]*hreflang)', lambda m: '\n        <li><a href="%s" rel="noopener">GitHub</a></li>' % GITHUB + m.group(1), foot, 1)
        s = head + "<footer" + foot
    if 'class="also"' not in s and '<ul class="facts">' in s:  # the addon sites, under the download button
        s = s.replace('    <ul class="facts">', '    <p class="also">%s <a href="%s" rel="noopener">CurseForge</a> %s <a href="%s" rel="noopener">Wago</a></p>\n    <ul class="facts">'
                      % ("Aussi sur" if lang == "fr" else "Also on", CURSE, "et" if lang == "fr" else "and", WAGO), 1)
    if "privacy.html" not in s.split("<footer")[-1]:
        print("no footer line in", f)
    if not f.endswith("404.html"):
        s = for_ai(s, lang)
        assert s.count("data-ai-guide") == (2 if f.endswith("features.html") else 1), f
    open(f, "w", encoding="utf-8").write(s); n += 1
print("pages", n)
