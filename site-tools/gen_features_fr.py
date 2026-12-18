# Builds site/fr/features.html (French) from the entry data below. Run: python3 gen_features_fr.py
# French copy of gen_features.py: same structure and entry ids, text in French. Labels inside ui("...") are the
# addon's own French strings (BFF/Locales/frFR.lua and the AddStrings("frFR", ...) blocks); a label the addon
# does not translate is left in English on purpose.
import os, re

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "site", "fr", "features.html")
LABEL = {"when": "Quand cela se produit", "does": "Ce que fait l'addon", "ex": "Exemple", "where": "Où le régler",
         "default": "Par défaut", "limits": "Limites"}
CLS = {"limits": ' class="limits"', "default": ' class="default"'}

def ui(s): return '<span class="ui">%s</span>' % s
def chat(*lines):
    return '<div class="chat">' + "".join("<p>%s</p>" % l for l in lines) + "</div>"

S = []  # sections: (id, title, tag, tagclass, intro, [entries])
def section(id, title, tag, tcls, intro): S.append((id, title, tag, tcls, intro, []))
def entry(id, title, what, *rows): S[-1][5].append((id, title, what, rows))

# ------------------------------------------------------------------------------------------------ Desk and queue
section("desk", "Comptoir et file d'attente", "BFF", "t-core",
        "Comment une ligne du chat devient un client, comment les clients sont classés, et comment vous les servez avec une seule touche.")

entry("desk-window", "La fenêtre et ses onglets",
      "Une seule fenêtre contient tout, avec un onglet pour chaque partie de l'addon.",
      ("does", "<p>Ouvre une fenêtre avec ces onglets : " + ", ".join(ui(x) for x in ["Comptoir", "Clients", "Recettes", "Annonces", "Réglages"]) +
       ". Chaque module que vous pouvez utiliser ajoute son onglet après le Comptoir : " + ", ".join(ui(x) for x in ["Mage", "Enchantement", "Métiers"]) +
       ", et pour les mages " + ui("Guide du mage") + ".</p><p>La fenêtre se déplace par son titre et se redimensionne par la poignée de son coin inférieur droit. Les deux sont mémorisés.</p>"),
      ("where", "<p><code>/bff</code> ouvre ou ferme la fenêtre. Un clic gauche sur le bouton de la minicarte aussi ; un clic droit dessus ouvre les Réglages, et le faire glisser le déplace autour de la minicarte. Vous pouvez aussi lui affecter une touche : " + ui("Ouvrir ou fermer la fenêtre") + " dans Options &gt; Raccourcis clavier &gt; BFF.</p>"
                "<p>Le bouton de la minicarte affiche un petit nombre quand des demandes attendent. Masquez-le avec Réglages &gt; Général &gt; " + ui("Afficher le bouton de la minicarte") + ".</p>"
                "<p><code>/bff reset</code> remet la fenêtre au milieu, à sa taille habituelle.</p>"),
      ("default", "Bouton de la minicarte affiché."))

entry("desk-listening", "L'écoute du chat",
      "Choisit les canaux de discussion que l'addon lit pour y trouver des demandes.",
      ("when", "Chaque fois qu'une ligne est dite dans un canal que vous écoutez."),
      ("does", "Lit la ligne et, si elle demande quelque chose que vous vendez, la place sur le Comptoir comme demande. Les chuchotements et le chat de votre groupe sont lus plus souplement que les canaux publics : la ligne n'y a pas besoin d'un mot de demande comme « cherche » ou « WTB »."),
      ("ex", chat("[Commerce] Anna : <code>cherche portail Hurlevent svp</code>") + "<p>Anna apparaît sur le Comptoir sous " + ui("Demandes dans le chat") + " avec un portail pour Hurlevent.</p>"),
      ("where", "<p>Réglages &gt; Écoute, une case à cocher par source :</p><ul>" + "".join("<li>%s</li>" % ui(x) for x in [
          "J'écoute le canal Commerce", "J'écoute le canal Général", "J'écoute les chuchotements", "J'écoute mon groupe",
          "J'écoute Dire et Crier", "J'écoute les autres canaux"]) + "</ul><p>Les deux dernières sont sous " + ui("Plus d'options") + ".</p>"),
      ("default", "Les six activées."),
      ("limits", "Une ligne publique de plus de 140 caractères n'est jamais lue comme une demande : des lignes aussi longues sont des annonces ou des recherches de groupe. Un lien compte pour son nom visible, pas pour son code caché."))

entry("desk-audit", "Journal et comptage des messages publics",
      "Suivez les demandes entendues sur les canaux publics, même quand la boutique est fermée.",
      ("does", "Tapez <code>/bff audit on</code> pour conserver jusqu’à 5 000 messages publics. Pour un suivi continu, <code>/bff audit stream</code> active le journal de WoW. Tapez <code>/bff audit</code> pour afficher les compteurs par canal et <code>/bff audit off</code> pour arrêter."),
      ("limits", "Le journal de WoW contient aussi les conversations privées. Gardez-le sur votre ordinateur. Le collecteur local séparé archive les messages publics reconnus."))

entry("desk-reading", "Comment une ligne du chat est lue",
      "Transforme une ligne du chat en ce que veut le joueur, et dit à quel point la lecture est sûre.",
      ("does", "<p>Le cœur connaît les mots communs à tous les services (demander, vendre, « inv », les prix, les remerciements, un niveau comme « lvl 45 »). Chaque module ajoute les mots de ses propres services. Une ligne peut donner :</p>"
               "<ul><li>une ou plusieurs choses que veut le joueur (voir <a href=\"#c-line\">ligne</a>) ;</li><li>une demande d'invitation ;</li><li>une question sur le prix ;</li>"
               "<li>dans un chuchotement : « tu vends quoi », « tu es où » ou « tu peux faire X » ;</li><li>un remerciement ;</li><li>« plus besoin », de la part d'un joueur qui a déjà une demande chez vous.</li></ul>"
               "<p>Une lecture est soit sûre, soit faible. Faible veut dire devinée : un objet deviné, une ligne sans mot de demande, un long message bavard, ou une ligne qui parle aussi comme un vendeur. Une demande faible est listée sur le Comptoir avec un « ? » et l'addon n'invite ni ne chuchote jamais pour elle de lui-même. Seule exception : la personne veut clairement un enchantement ou un objet fabriqué, et seul lequel est deviné (voir <a href=\"#desk-guess\">quand il n'y a qu'une supposition</a>).</p>"),
      ("ex", "<p>Tapez <code>/bff test cherche portail Hurlevent</code>. L'addon affiche comment il lit cette ligne, une fois comme ligne publique et une fois comme chuchotement : ce qui est demandé, si vous pouvez le faire, « (pas sûr) » pour une lecture faible, et la langue détectée.</p>"),
      ("where", "<code>/bff test &lt;message&gt;</code> montre la lecture de n'importe quelle ligne sans rien envoyer."),
      ("limits", "L'addon lit les formulations anglaises et françaises. Les autres langues ne sont couvertes que par les mots que vous ajoutez vous-même (voir <a href=\"#desk-words\">vos propres mots</a>)."))

entry("desk-words", "Vos propres mots déclencheurs et mots à ignorer",
      "Ajoute des mots, dans n'importe quelle langue ou alphabet, qui font compter une ligne comme une demande, ou l'empêchent d'en être une.",
      ("does", "<p>Deux listes. Une ligne publique contenant un mot déclencheur compte comme une demande. Une ligne contenant un mot à ignorer n'est jamais une demande. Les mots sont reconnus en mots entiers, dans n'importe quel alphabet.</p>"),
      ("where", "La fenêtre Textes (<code>/bff texts</code>), section " + ui("Mots") + " : " + ui("Une ligne publique avec l'un de ces mots compte comme une demande :") + " et " + ui("Une ligne avec l'un de ces mots n'est jamais une demande :") + ". Séparez les mots par des virgules."),
      ("limits", "50 mots par liste."))

entry("desk-verdict", "Le verdict : pouvez-vous le faire ?",
      "Chaque chose que demande un client est jugée d'après ce que votre personnage peut faire à cet instant.",
      ("when", "Quand une demande arrive, puis chaque fois que quelque chose change : une rune a été utilisée, un sort a été appris, le client a nommé une ville."),
      ("does", "<p>Affiche l'une de ces mentions à côté de chaque ligne :</p><table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">Oui</th><td>Vous pouvez le faire maintenant.</td></tr>"
               "<tr><th scope=\"row\">Pas de composant</th><td>Vous connaissez le sort mais n'avez pas de rune.</td></tr>"
               "<tr><th scope=\"row\">Composants manquants</th><td>Vous connaissez la recette mais il manque les composants.</td></tr>"
               "<tr><th scope=\"row\">Voir votre maître</th><td>Votre niveau suffit pour l'apprendre mais vous ne l'avez pas encore fait.</td></tr>"
               "<tr><th scope=\"row\">Au niveau <i>N</i></th><td>Vous l'obtenez à ce niveau.</td></tr>"
               "<tr><th scope=\"row\">Autre faction</th><td>C'est une ville de l'autre faction.</td></tr>"
               "<tr><th scope=\"row\">Personne ne peut</th><td>Cela n'existe pas dans le jeu.</td></tr>"
               "<tr><th scope=\"row\">?</th><td>Inconnu de l'addon.</td></tr></tbody></table>"
               "<p>Seules les lignes au verdict Oui sont servies. Si quelqu'un chuchote pour une chose que vous ne pouvez pas faire, il reçoit une seule réponse courte avec la raison, et pas d'invitation.</p>"),
      ("ex", chat("Otto chuchote : <code>portail pour darn stp</code>", "<span class=\"c-me\">À Otto : <code>désolé Otto, je ne peux pas faire un portail pour Darnassus : je l'apprends au niveau 50</code></span>",
                  "<span class=\"c-note\">Le texte est le modèle <code>désolé {name}, je ne peux pas faire {service} : {reason}</code> ; le niveau vient de votre personnage.</span>")),
      ("where", "Le texte de la réponse est " + ui("Quand on me chuchote une demande impossible") + " dans la fenêtre Textes."))

entry("desk-ticket", "Un ticket par client",
      "Tout ce que demande un joueur est regroupé en une seule commande.",
      ("when", "Quand la première demande d'un joueur arrive, et chaque fois qu'il écrit de nouveau."),
      ("does", "<ul><li>Un message qui demande plusieurs choses devient un ticket de plusieurs lignes.</li>"
               "<li>Un message suivant met à jour la commande ouverte. Un nouveau souhait pour le même service remplace celui en cours : « sw » puis « en fait IF », c'est un portail, pas deux.</li>"
               "<li>Ce qu'un client dit dans votre groupe, par exemple « et 2 piles d'eau », est ajouté à sa commande.</li>"
               "<li>« merci, j'ai trouvé » ou « nvm » de la part d'un joueur qui ne faisait que demander clôt sa demande sans un mot.</li>"
               "<li>Une demande que personne n'a prise est retirée après dix minutes. Un ticket servi quitte la liste cinq minutes après sa fin, une fois que le client a quitté votre groupe.</li></ul>"),
      ("ex", chat("[Commerce] Anna : <code>Port to IF, 2 water and bracer str</code>") +
             "<p>Un client, trois lignes : un portail pour Forgefer, deux piles d'eau et un enchantement de force sur les brassards. Le module mage sert l'eau en premier et le portail en dernier, parce que le client repart par là.</p>"),
      ("limits", "« nvm » n'annule qu'une demande que vous n'avez pas encore prise. Une commande déjà acceptée n'est pas touchée."))

entry("desk-stages", "Les étapes",
      "Chaque ticket est à une étape, et l'étape décide si le client peut être servi maintenant.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">En demande</th><td>Vu dans le chat, rien de convenu pour l'instant. Listé sous " + ui("Demandes dans le chat") + ".</td></tr>"
               "<tr><th scope=\"row\">En route</th><td>Invité ou prié de venir, pas encore à côté de vous.</td></tr>"
               "<tr><th scope=\"row\">En attente</th><td>Il vous faut d'abord quelque chose de sa part : des composants, un nom de ville, ou le paiement d'avance.</td></tr>"
               "<tr><th scope=\"row\">Prêt</th><td>Vous pouvez le servir maintenant.</td></tr>"
               "<tr><th scope=\"row\">En cours</th><td>En train d'être servi.</td></tr>"
               "<tr><th scope=\"row\">Paiement</th><td>Servi, paiement encore dû.</td></tr>"
               "<tr><th scope=\"row\">Terminé</th><td>Servi et réglé.</td></tr></tbody></table>"
               "<p>Seul un ticket prêt peut être choisi comme le prochain à servir. Un client encore en chemin, ou parti chercher des composants, ne bloque jamais ceux qui sont derrière lui.</p>"
               "<p>L'onglet Comptoir regroupe les lignes en " + ui("En cours de service") + ", " + ui("En attente de leur tour") + " et " + ui("Demandes dans le chat") + ".</p>"))

entry("desk-order", "L'ordre de service",
      "Décide qui est servi ensuite, avec des règles que vous réglez et un ordre que vous pouvez toujours changer à la main.",
      ("does", "<p>Les tickets prêts sont classés ainsi :</p><ol><li>le client que vous avez marqué " + ui("Servir ensuite") + " (un seul à la fois) ;</li>"
               "<li>toute personne prête depuis plus longtemps que votre limite d'attente ;</li><li>les clients qui portent une étiquette prioritaire ;</li>"
               "<li>les demandes rapides avant les longues, si cette règle est activée ;</li><li>l'ordre d'arrivée, ou l'ordre que vous fixez en faisant glisser.</li></ol>"
               "<p>Les tickets que vous mettez en " + ui("Attente") + " passent en dernier et gardent leur ordre.</p>"),
      ("ex", "Avec " + ui("Les demandes rapides d'abord") + " activé, un portail est servi avant une commande de six enchantements arrivée plus tôt."),
      ("where", "<p>Sur une ligne du Comptoir : " + ui("Servir ensuite") + ", " + ui("Attente") + " / " + ui("Reprendre") + ", ou faites glisser la ligne vers le haut ou le bas. L'ordre que vous fixez en faisant glisser l'emporte sur les règles.</p>"
                "<p>Réglages &gt; File d'attente : " + ui("Les demandes rapides d'abord") + ", " + ui("Personne n'attend plus de") + " (sans limite, 2, 3, 5, 10 ou 15 min), " + ui("Les clients marqués « habitué » passent d'abord") + ".</p>"),
      ("default", "Les demandes rapides d'abord : désactivé. Limite d'attente : sans limite. Les habitués d'abord : activé."))

entry("desk-noshow", "Les clients qui n'arrivent jamais",
      "Empêche un client invité qui ne se présente pas de bloquer la file.",
      ("when", "Un client invité ne vous a pas rejoint après cinq minutes."),
      ("does", "Met le ticket en attente : il garde sa commande et les autres passent. Après cinq autres minutes sans lui, le ticket est retiré. Le journal des actions note « n'est pas venu : mis de côté »."),
      ("ex", chat("<span class=\"c-me\">À Anna : <code>Anna, je passe au client suivant - chuchote-moi quand tu es là</code></span>",
                  "<span class=\"c-note\">Envoyé seulement si vous avez coché ce message.</span>")),
      ("where", "Le chuchotement est " + ui("Quand un client invité n'est jamais venu et a été mis de côté (désactivé sauf si coché)") + " dans la fenêtre Textes."),
      ("default", "Mise de côté : toujours. Chuchotement : désactivé."))

entry("desk-bar", "La barre à une touche",
      "Une petite barre déplaçable qui montre la prochaine chose à faire et la fait quand vous appuyez sur une touche.",
      ("does", "<p>La première ligne est ce que fera votre touche. Les lignes en dessous sont ce qui vient après ; cliquez sur l'une d'elles pour la faire avant son tour. L'ordre est :</p>"
               "<ol><li>ce qui peut être fait tout de suite : un portail dont tous les voyageurs ont payé, une invocation, la remise d'une commande ;</li>"
               "<li>encaisser l'argent d'un portail partagé, et les autres paiements ;</li><li>les portails qui attendent encore le paiement de quelqu'un, avec un bouton " + ui("Ouvrir quand même") + " ;</li>"
               "<li>l'intendance : retirer du groupe les clients servis, entretenir le stock.</li></ol>"
               "<p>Quand il n'y a rien à faire, elle affiche " + ui("À l'écoute des clients") + " ou " + ui("Boutique fermée") + ". Les sorts sont lancés par les boutons sécurisés du jeu.</p>"),
      ("ex", "La barre indique « Ouvrir un échange avec Anna ». Vous appuyez sur votre touche : la fenêtre d'échange s'ouvre avec Anna. La ligne suivante monte."),
      ("where", "<p>Affectez la touche dans Options &gt; Raccourcis clavier &gt; BFF : " + ui("Faire l'action suivante (portail, invocation, échange)") + ". Sans touche, cliquez sur le bouton.</p>"
                "<p>Faites glisser la barre pour la déplacer. Un clic droit dessus donne " + ui("Grande taille") + ", " + ui("Petite (une ligne)") + ", " + ui("Réduire quand il n'y a rien à faire") + ", " + ui("Rester à l'écran quand la boutique est fermée") + " et " + ui("Masquer cette barre") + ". <code>/bff bar</code> l'affiche ou la masque.</p>"
                "<p>Les mêmes options sont dans les Réglages : " + ui("Afficher la barre à une touche") + " (Général), " + ui("Petite barre d'action (une ligne)") + ", " + ui("Réduire la barre quand il n'y a rien à faire") + " et " + ui("Garder la barre à l'écran quand la boutique est fermée") + " (Apparence).</p>"),
      ("default", "Affichée, grande taille, réduite quand il n'y a rien à faire, masquée quand la boutique est fermée."),
      ("limits", "L'addon ne lance jamais un sort, n'échange jamais et ne retire jamais personne de lui-même. Le jeu ne permet ces actions qu'à partir d'un appui de touche ou d'un clic, donc chaque étape en demande un."))

entry("desk-shop", "Boutique ouverte ou fermée",
      "Un seul interrupteur qui décide si l'addon agit pour vous ou se contente d'observer.",
      ("does", "<p>Ouverte : l'addon travaille à votre <a href=\"#set-automation\">niveau d'automatisation</a>. Fermée : les demandes sont toujours listées sur le Comptoir, mais rien n'est chuchoté et personne n'est invité.</p>"
               "<p>Un petit bouton reste à l'écran et dit si la boutique est ouverte : OUVERT en vert ou FERMÉ en rouge. Cliquez dessus pour ouvrir ou fermer, faites-le glisser pour le déplacer, faites un clic droit pour la fenêtre.</p>"),
      ("where", "<p>Le bouton de boutique, <code>/bff open</code> et <code>/bff close</code>, ou le bouton " + ui("Boutique : ouverte") + " du Comptoir.</p><p>Masquez ou affichez le bouton avec Réglages &gt; Apparence &gt; " + ui("Afficher le bouton boutique ouverte/fermée") + " ou <code>/bff shop</code>.</p>"),
      ("default", "Boutique ouverte. Bouton affiché."))

entry("desk-away", "Absent du clavier",
      "Garde l'addon silencieux tant que le jeu vous marque absent.",
      ("when", "Le jeu signale votre personnage comme ABS."),
      ("does", "Continue de lister les demandes mais ne fait rien de lui-même : pas d'invitation, pas de chuchotement. La fenêtre du client dit « Vous êtes ABS : pas invité ». À votre retour, ceux qui vous ont chuchoté dans les trois dernières minutes sont traités aussitôt ; pas les demandes du chat public, car quelqu'un d'autre les a déjà prises."))

entry("desk-services", "Un interrupteur et un prix par service",
      "Active ou désactive chaque chose que vous vendez sans rien changer d'autre.",
      ("does", "Chaque service a son propre interrupteur. Désactivé : ses demandes sont toujours listées, mais personne ne reçoit de réponse ni d'invitation pour lui, et il sort de votre annonce."),
      ("ex", "Décochez Eau pour ne plus répondre aux demandes d'eau tout en continuant à vendre des portails."),
      ("where", "<p>L'onglet Comptoir a une rangée de vos services, chacun avec un interrupteur OUI / NON ; cliquez sur le prix pour le changer.</p><p>Réglages &gt; Ce que je vends contient la ligne complète de chaque service : " + ui("Je vends : &hellip;") + ", " + ui("Comment le prix est fixé") + ", " + ui("Montant") + ", " + ui("payer d'abord") + " et " + ui("Dire le prix à ma façon :") + ". Voir <a href=\"#cust-pricing\">les modes de prix</a>.</p>"),
      ("default", "Chaque service d'un module actif est activé, au prix " + ui("Pourboire seulement") + ". Les enchantements commencent sur les composants du client."))

entry("desk-alert", "Son et fenêtre pour une nouvelle demande",
      "Vous signale une nouvelle demande quand la fenêtre est fermée.",
      ("when", "Une nouvelle demande arrive."),
      ("does", "Joue le son que vous avez choisi : l'un des vingt sons du jeu, entendu dès que vous le choisissez, ou aucun. Aucun son quand l'addon a déjà répondu à la demande à votre place, par un « je ne peux pas » ou l'enchantement le plus proche que vous avez. Si la fenêtre principale est fermée, affiche une petite carte avec qui c'est, ce qu'il a écrit, ce qui a été compris, et trois boutons : " + ui("Inviter") + ", " + ui("Discussion") + ", " + ui("Écarter") + ". La carte disparaît d'elle-même après 12 secondes."),
      ("where", "Réglages &gt; Général : " + ui("Son à chaque nouvelle demande") + " et " + ui("Fenêtre pour les nouvelles demandes") + "."),
      ("default", "Les deux activés."))

entry("desk-group", "Les invitations et le groupe",
      "Invite les clients, et sort de votre groupe les clients servis pour faire de la place.",
      ("when", "Une demande que vous pouvez servir arrive (niveau d'automatisation 2 ou 3), ou vous cliquez sur " + ui("Inviter") + "."),
      ("does", "<p>Invite le joueur et lui dit ce qu'il reçoit et le prix. Une fois servi, un client reste dans le groupe pendant une durée fixée, pour qu'il puisse prendre le portail. Ensuite la barre à une touche propose " + ui("Retirer les clients servis du groupe") + " ; votre prochain appui de touche le fait. Quand quelqu'un d'autre dirige le groupe, la barre propose à la place " + ui("Quitter le groupe : tout le monde est servi") + ".</p>"
               "<p>Si le groupe est plein, le client reçoit un chuchotement lui disant qu'il sera invité dans un instant.</p>"
               "<p>Un client pris qui n'est pas dans votre groupe sans invitation en attente (il était dans un autre groupe, l'invitation a expiré, ou il est parti) retrouve " + ui("Inviter") + " à la place de " + ui("Servir ensuite") + ", sur sa ligne du Comptoir et dans sa fenêtre de discussion. L'étape indique " + ui("Dans un autre groupe") + " quand le jeu l'a dit. Réinviter ne chuchote rien.</p>"),
      ("where", "Réglages &gt; Automatisation : " + ui("Chuchoter au client en l'invitant") + ", " + ui("Retirer les clients servis de mon groupe") + ", " + ui("Les clients servis restent dans mon groupe pendant") + " (10 s à 5 min)."),
      ("default", "Chuchotement à l'invitation : activé. Retirer les clients servis : activé, après 45 s."),
      ("limits", "Les invitations automatiques demandent que vous meniez le groupe. Quand vous n'êtes pas chef, cliquer sur " + ui("Inviter") + " demande au chef de l'inviter (le jeu le transmet comme une suggestion) et l'addon affiche « Demande envoyée au chef de groupe pour inviter Anna. » Retirer un joueur demande toujours votre appui de touche. Transformer un groupe plein en raid n'est <a href=\"#wip\">pas encore essayé en jeu</a>."))

entry("desk-mark", "Une icône de raid sur votre client",
      "Place une icône de raid au-dessus de la tête d'un client, pour retrouver dans la foule celui avec qui échanger.",
      ("when", "Un client est dans votre groupe. Vous cliquez sur le bouton icône de sa fenêtre de conversation, ou vous faites l'étape suivante pour lui avec le réglage activé."),
      ("does", "<ul>"
               "<li><b>Le bouton icône</b> est dans les deux tailles d'une fenêtre de conversation, à gauche des icônes d'envoi, pour toute personne de votre groupe. Étoile grise : pas marqué. Un clic le marque, un autre clic retire la marque. Une fois marqué, le bouton montre l'icône qu'il porte.</li>"
               "<li><b>" + ui("Marquer le client quand j'ouvre l'échange") + "</b> : quand l'étape suivante pour lui est d'ouvrir l'échange, votre clic sur le bouton de l'étape suivante de sa fenêtre, ou votre touche unique, place aussi l'icône. Une pression pour le marquer, rejoignez-le, une autre pour échanger.</li>"
               "<li><b>Elle s'enlève d'elle-même après une minute</b>, avec votre prochaine pression sur la barre à une touche ou sur un bouton d'étape suivante qui n'est pas un sort. Elle disparaît aussitôt quand il quitte votre groupe.</li>"
               "<li>Chaque client reçoit la prochaine icône libre parmi l'étoile, le cercle, le losange, le triangle, la lune et le carré. Jamais la croix ni le crâne, et jamais l'icône que " + ui("Me trouver") + " place au-dessus de votre propre tête.</li>"
               "</ul>"),
      ("where", "Réglages &gt; Automatisation : " + ui("Marquer le client quand j'ouvre l'échange") + "."),
      ("default", "Désactivé. Le bouton est toujours là."),
      ("limits", "Le jeu ne laisse un addon placer une icône de raid que sur un clic ou une touche de votre part : personne n'est donc marqué à l'instant où il rejoint le groupe, et une icône s'enlève elle aussi sur une pression, pas par un minuteur. En raid, seuls le chef et les assistants peuvent marquer. Six clients peuvent porter une icône en même temps."))

entry("desk-where", "Où se trouve le client",
      "N'invite pas quelqu'un qui est dans une autre ville, quelle que soit sa demande : un portail, un enchantement, une fabrication.",
      ("when", "Une demande arrive, vous cliquez sur " + ui("Inviter") + ", ou un client rejoint votre groupe."),
      ("does", "<p>Quatre façons de le savoir, dans cet ordre :</p><ul>"
               "<li><b>Ses mots.</b> « cherche enchanteur à IF », « portail de IF à Darn », ou un portail vers la ville même où vous êtes : listé sur le Comptoir, pas invité.</li>"
               "<li><b>Le jeu, de lui-même.</b> Il dit où sont vos amis. Il le sait aussi pour les personnes avec qui vous avez été en groupe récemment, une fois sa propre liste des alliés récents ouverte.</li>"
               "<li><b>Le /who du jeu.</b> Votre clic sur " + ui("Inviter") + " le cherche, la même question qu'un Maj-clic sur un nom dans le chat. S'il est ailleurs, vous en êtes averti, et un deuxième clic l'invite quand même.</li>"
               "<li><b>Dans le groupe.</b> Celui qui rejoint depuis une autre ville est prié une fois, dans le chat de groupe, de venir. Sa commande attend et reprend d'elle-même à son arrivée.</li></ul>"
               "<p>Celui qui vous chuchote depuis une autre ville reçoit une ligne qui dit où vous êtes, et il est invité quand il écrit qu'il est là.</p>"),
      ("ex", chat("[Commerce] Anna : <code>cherche portail de IF à Darn</code>") + "<p>Vous êtes à Hurlevent : la demande est listée avec « à Forgefer », personne n'est invité.</p>"),
      ("where", "Réglages &gt; Automatisation &gt; " + ui("Un client qui est dans une autre ville") + " : " + ui("Ne pas inviter") + ", " + ui("Seulement après mon clic") + " (personne n'est invité tout seul sans savoir qu'il est ici) ou " + ui("Inviter quand même") + ". Les deux lignes sont dans la fenêtre Textes."),
      ("default", "Ne pas inviter."),
      ("limits", "Le jeu ne permet /who que sur un clic de votre part : un inconnu qui ne dit pas où il est est donc vérifié quand il rejoint, ou quand vous cliquez sur Inviter. Les mages qui se téléportent vers les clients ne sont pas arrêtés : pour eux, un membre du groupe qui se trouve dans une autre ville fait de <b>Aller à Forgefer</b> la première étape, et le clic lance la téléportation quand ils la connaissent. Une demande dans Général, dite ou criée près de vous vient de votre ville, et rien n'est cherché pour elle."))

entry("desk-first", "L'invitation d'abord",
      "Envoie l'invitation avant tout le reste, et seulement pour ce que vous avez.",
      ("when", "Une demande apparaît dans un canal public."),
      ("does", "<p>Dans cet ordre :</p><ol><li>Lire la ligne. Un objet qui porte le nom d'un enchantement, d'une ville ou de l'eau n'est pas une demande : Fiery War Axe, Crusader's Chain Helm, Globe of Water.</li><li>L'avez-vous ?</li><li>Est-ce dans votre ville, si ce réglage est actif.</li><li>Peut-on contacter la personne : pas bloquée, n'a pas refusé ni quitté le groupe à l'instant.</li><li><b>L'invitation.</b></li><li>Tout le reste : le chuchotement, les fenêtres, le son, le journal.</li></ol>"),
      ("ex", "<p>" + chat("[Commerce] Anna : <code>cherche enchanteur</code>") + " est invité aussitôt. " + chat("[Commerce] Bob : <code>cherche enchanteur mangouste</code>") + " nomme quelque chose que l'addon ne sait pas lire : il demande d'abord quel enchantement il faut.</p>"),
      ("where", "Réglages &gt; Ce que je vends &gt; " + ui("Quand ils ne disent pas lequel") + " : " + ui("inviter et chuchoter") + " est le plus rapide. Avec " + ui("chuchoter seulement") + ", l'invitation part après leur réponse."),
      ("default", "Inviter et chuchoter."),
      ("limits", "Le journal (<code>/bff log</code>) dit combien de millisecondes ont passé entre le message et l'invitation."))

entry("desk-guess", "Quand il n'y a qu'une supposition",
      "Demande si votre enchantement ou objet le plus proche est bien celui qu'il leur faut, ou fait ce que vous avez réglé.",
      ("when", "Quelqu'un demande quelque chose que vous n'avez pas à la lettre, et l'addon ne peut que deviner lequel des vôtres il veut."),
      ("does", "<p>Un seul chuchotement pose la question, avec le lien de la recette. Un « oui » et la personne est invitée, avec cette commande.</p><p>Quand une partie de la demande est claire et que vous l'avez, la personne est invitée aussitôt, même si le reste du message est deviné. L'invitation ne nomme que la partie claire ; la supposition attend sur la commande avec un « ? ».</p>"),
      ("ex", chat("[Commerce] Anna : <code>LF enchanter 6 stats chest</code>") + "<p>Vous avez Plastron - Caractéristiques supérieures (+4). L'addon demande à Anna : « c'est bien [l'enchantement] qu'il te faut ? »</p>" + chat("Bob chuchote : <code>8 stam on chest and 6 stats on chest?</code>") + "<p>L'endurance est claire : Bob est invité.</p>"),
      ("where", "Réglages &gt; Ce que je vends &gt; " + ui("Quand je ne peux que deviner lequel") + " : " + ui("chuchoter seulement") + ", " + ui("inviter et chuchoter") + " ou " + ui("ne rien faire") + ". Un choix par service."),
      ("default", "Chuchoter seulement."),
      ("limits", "Ce qui peut être un objet du même nom (« WTB fiery sword » dans le canal Commerce) est listé et rien n'est dit."))

entry("desk-leader", "Quand un autre dirige le groupe",
      "Demande au chef de groupe d'inviter vos clients.",
      ("when", "Vous êtes dans un groupe que vous ne dirigez pas, et quelqu'un demande quelque chose que vous avez."),
      ("does", "<p>Le jeu demande au chef s'il faut inviter la personne. Le client ne reçoit aucun chuchotement avant de rejoindre, car le chef peut refuser ; le prix est dit dans le chat de groupe une fois qu'il est là. Chaque client est proposé une seule fois.</p>"),
      ("ex", "<p>Vous êtes dans le groupe d'Anna et Bob demande un portail : Anna voit une question pour inviter Bob.</p>"),
      ("where", "Réglages &gt; Automatisation &gt; " + ui("Pas chef de groupe : demander au chef d'inviter mes clients") + "."),
      ("default", "Actif, quand votre boutique est ouverte. Désactivé : seulement quand vous cliquez sur Inviter."),
      ("limits", "Pas quand le groupe est plein, ni dans un donjon ou un raid."))

entry("desk-left", "Un client qui est parti",
      "Laisse tranquille quelqu'un qui était dans votre groupe et l'a quitté.",
      ("when", "Quelqu'un qui vous avait rejoint quitte le groupe, et sa demande revient dans le chat."),
      ("does", "<p>Ni invitation ni chuchotement pour ce qui était déjà demandé. Peu importe que vous n'ayez pas pu le faire, que vous l'ayez écarté ou que la personne ait changé d'avis. La demande est seulement listée sur le Comptoir, avec la raison, sans son ni fenêtre.</p><p>La personne redevient cliente dès qu'elle demande autre chose ou vous chuchote. " + ui("Inviter") + " sur le Comptoir fonctionne comme toujours.</p>"),
      ("ex", "<p>Anna rejoint pour Croisé, que vous n'avez pas, et part. Son prochain " + chat("[Commerce] Anna : <code>cherche enchanteur croisé</code>") + " est laissé tranquille. " + chat("[Commerce] Anna : <code>cherche enchanteur arme flamboyante</code>") + " est invité.</p>"),
      ("default", "Cinq minutes."),
      ("where", "Réglages &gt; Automatisation &gt; " + ui("Après leur départ du groupe, les laisser tranquilles pendant") + ", de aucune pause à une heure."),
      ("limits", "Seulement pour les personnes qui étaient dans votre groupe pendant que l'addon tournait."))

entry("desk-missed", "Un portail que le client a raté",
      "Remet un sort sur votre liste quand un client était couvert par lui mais ne l'a pas pris.",
      ("when", "Un portail se ferme (il reste ouvert une minute) et un client auquel il était destiné se tient encore à côté de vous."),
      ("does", "<p>Un client qui rejoint le groupe alors que votre portail est encore ouvert est couvert par lui : aucun second sort n'est demandé. Quand le portail se ferme, l'addon vérifie qui il couvrait. Toute personne encore dans le groupe et encore visible à côté de vous ne l'a pas pris. Sa ligne de portail se rouvre, la barre à une touche redemande le sort, et ce qu'elle a déjà payé reste sur sa commande.</p>"),
      ("ex", "<p>Otto reste là jusqu'à la fermeture de votre portail. L'addon affiche l'une de ces lignes :</p>" +
             chat("<code>Otto n'a pas pris un portail pour Hurlevent avant sa fermeture : c'est de nouveau sur votre liste. Pas de second paiement.</code>",
                  "<code>Otto n'a pas pris un portail pour Hurlevent avant sa fermeture : c'est de nouveau sur votre liste, et 20pa s'ajoute à ce qu'il doit.</code>")),
      ("where", "Réglages &gt; File d'attente &gt; " + ui("Refacturer quand un client rate ce que j'ai lancé pour lui") + "."),
      ("default", "Désactivé : le second portail est à votre charge."),
      ("limits", "Si le jeu ne peut pas dire si le client est encore près de vous, l'addon suppose qu'il a pris le portail et ne fait rien. Un client qui a quitté le groupe compte comme parti."))

# ------------------------------------------------------------------------------------------------ Chats
section("chats", "Discussions", "BFF", "t-core",
        "Ce que l'addon dit pour vous, où il le dit, et les fenêtres qui gardent la conversation de chaque client au même endroit.")

entry("chats-windows", "Les fenêtres de discussion",
      "Une petite fenêtre par client avec sa conversation, sa commande et les boutons pour agir dessus.",
      ("when", "Vous cliquez sur " + ui("Discussion") + " sur une ligne du Comptoir, une fenêtre de nouvelle demande ou une fiche client. Quand " + ui("Depuis les conversations") + " est choisi, une fenêtre s'ouvre aussi d'elle-même quand un client est invité ou vous chuchote."),
      ("does", "<p>Chaque client a une fenêtre séparée. Toutes forment un seul bloc, l'une sous l'autre, du côté droit de l'écran. Faites glisser n'importe laquelle : tout le bloc va où vous le déposez, et y reste.</p>"
               "<p>Les fenêtres <b>vertes</b> sont les clients de votre groupe, les <b>violettes</b> n'y sont pas (encore). Les vertes viennent toujours en premier, et dans chaque couleur le même service reste ensemble. Rien ne bouge tant que la souris est sur les fenêtres, que vous écrivez ou que vous êtes en combat.</p>"
               "<p>Une fenêtre s'ouvre <b>petite</b> : le nom et où en est la commande, l'étape suivante en un grand bouton, " + ui("Échanger") + ", ce que veut le client et la dernière chose qu'il a dite. " + ui("Écarter") + " dans son coin retire la commande de votre liste et ferme la fenêtre, aussi pour quelqu'un de votre groupe ; rien n'est dit au client, et Maj-clic n'affiche plus jamais ce joueur. Le X ferme seulement la fenêtre, même en combat. Environ cinq tiennent l'une sous l'autre. Le bouton dans le coin la rend <b>grande</b>. Les clients pour qui il n'y a plus de place ont une ligne chacun sous les fenêtres ; un clic sur une ligne l'ouvre.</p>"
               "<p>Une grande fenêtre montre :</p><ul>"
               "<li>le nom, et « à servir » pour le prochain servi ;</li>"
               "<li>où en est sa commande, et ce qu'il doit ou a payé ;</li>"
               "<li>la conversation, le plus récent en bas : ses lignes à gauche avec un bord doré, les vôtres à droite avec un bord bleu. Quand la demande a été entendue dans un canal, en /dire ou en /crier, ce message figure parmi ses lignes, marqué de l'endroit où il a été entendu, par ex. (Commerce) ; les mêmes mots ne s'affichent qu'une fois et cela ne compte jamais comme un nouveau message. Vos lignes du chat de groupe vont au client à qui elles s'adressaient : une ligne que l'addon a dite pour lui, une ligne qui le nomme, ou votre réponse quand il était le seul du groupe à avoir parlé dans la dernière minute. Toute autre ligne de groupe à vous s'affiche dans la fenêtre de chaque membre de votre groupe, en gris et marquée (à tout le groupe). Quelqu'un qui n'est pas dans votre groupe ne reçoit jamais vos lignes de groupe ;</li>"
               "<li>les mêmes boutons que sa ligne du Comptoir : " + ui("Inviter") + ", " + ui("Écarter") + ", " + ui("Servir ensuite") + ", " + ui("Attente") + ", et " + ui("+ Enchant.") + " quand le module Enchantement est actif ;</li>"
               "<li>un grand bouton qui fait la prochaine chose pour ce client (inviter, lancer le sort, ouvrir l'échange ou y placer sa commande), avec " + ui("Échanger") + " à côté ;</li>"
               "<li>une ligne par chose voulue, marquée « suivante » ou « à faire ». Cliquer sur une ligne fait cette chose maintenant, quoi que la file aurait fait en premier. La croix la retire de la commande. Une ligne avec un « ? » est une supposition : la coche l'accepte, la croix l'écarte. L'icône de bulle sur une ligne d'enchantement ou de fabrication envoie au client le lien de la recette ;</li>"
               "<li>deux onglets, " + ui("Discussion") + " et " + ui("Composants") + ". Composants liste ce qu'il apporte et ce qui vient de vos sacs, avec ce qui est arrivé, ce qui manque et le prix à l'hôtel des ventes quand Auctionator est installé. " + ui("Auctionator") + " cherche le tout à l'hôtel des ventes ou, loin de celui-ci, l'enregistre comme liste de courses et lance la recherche à la prochaine ouverture de l'hôtel des ventes. " + ui("Envoyer au client") + " lui envoie la liste. L'onglet est là pour chaque client ;</li>"
               "<li>ses visites et son total d'après sa fiche ;</li>"
               "<li>vos réponses rapides, et un champ pour écrire. La petite liste devant le champ dit où cela part, " + ui("Chuchoter") + " ou " + ui("Groupe") + ", et le change pour ce client. À son bout droit, de petites icônes d'envoi : le lien de votre livre d'Enchantement, le lien de votre livre de métier (le métier de sa commande d'abord). Un clic droit sur l'icône d'un livre envoie une rubrique du livre (Brassards, Plastron, Potions...) en liens de recettes, ou le livre entier d'un autre métier ; ouvrez une fois chaque fenêtre de métier pour enregistrer ses rubriques, et les composants de sa commande en liens d'objets, seulement ce qui manque encore si une partie est arrivée (clic droit pour une seule commande parmi plusieurs) ;</li>"
               "<li>deux petits boutons pour " + ui("Fenêtres de discussion plus petites") + " et " + ui("Fenêtres de discussion plus grandes") + ", et un coin à faire glisser pour une fenêtre plus large ou plus haute (clic droit pour la taille habituelle).</li></ul>"
               "<p>Une fenêtre se ferme quand son client, après avoir été dans votre groupe, le quitte, quand vous écartez sa demande, et quand il n'est jamais venu et que la demande a expiré. Elle ne se ferme pas pendant que vous lui écrivez, et une conversation que vous avez ouverte vous-même avec quelqu'un qui ne demandait rien reste. La conversation peut être rouverte depuis sa fiche.</p>"
               "<p>Les conversations sont gardées d'une session à l'autre : demain, vous voyez encore ce qu'un client a commandé aujourd'hui.</p>"),
      ("ex", "Anna a demandé de l'eau et un portail. Sa fenêtre liste deux lignes. Vous cliquez sur la ligne du portail pour ouvrir le portail avant de remettre l'eau."),
      ("where", "<p>Réglages &gt; Apparence :</p><ul>"
                "<li>" + ui("Conversations avec les clients") + " : " + ui("Fenêtres séparées") + " ou " + ui("Une fenêtre à onglets") + " (une seule fenêtre plus grande avec une bande de noms, quatre au plus) ;</li>"
                "<li>" + ui("Une fenêtre de discussion s'ouvre") + " : " + ui("Petit") + " ou " + ui("Grand") + " ;</li>"
                "<li>" + ui("Discussions ouvertes à la fois") + " : " + ui("Un client à la fois") + " (le prochain servi a la fenêtre, les autres une ligne), " + ui("Autant que possible") + " ou " + ui("Toutes, côte à côte") + " ;</li>"
                "<li>" + ui("Ordre des discussions") + " : " + ui("Même service ensemble") + " ou " + ui("Le prochain servi d'abord") + " (avec le numéro dans la file) ;</li>"
                "<li>" + ui("Ce que j'écris à un client de mon groupe") + " : " + ui("Va dans le groupe") + " ou " + ui("Est chuchoté") + " ;</li>"
                "<li>" + ui("Taille des fenêtres de discussion") + " (80 % à 200 %) et " + ui("Taille du texte des discussions") + " (Petit, Moyen, Grand) ;</li>"
                "<li>" + ui("Ouvrir les discussions clients en combat") + " ;</li>"
                "<li>" + ui("Garder l'onglet d'un client après son départ du groupe") + ".</li></ul>"
                "<p>Réglages &gt; Données &gt; " + ui("Garder les conversations entre les sessions") + ".</p>"),
      ("default", "Fenêtres séparées, petites, autant que possible, le même service ensemble, chat de groupe pour les clients de votre groupe, 100 %, texte Moyen. Pas d'ouverture en combat : une fenêtre qui voulait s'ouvrir pendant un combat s'ouvre à la fin du combat. Fermée quand le client quitte le groupe. Conversations gardées entre les sessions."),
      ("limits", "Au plus 40 conversations de 60 lignes chacune sont gardées. Supprimer les données clients dans Réglages &gt; Données supprime aussi les conversations."))

entry("chats-mode", "Depuis le Comptoir ou depuis les conversations",
      "Choisit si les fenêtres de conversation s'ouvrent d'elles-mêmes.",
      ("does", "<table class=\"vals\"><tbody><tr><th scope=\"row\">Depuis le Comptoir</th><td>Une seule liste de tout le monde : en cours, en attente, en demande. Rien ne s'ouvre tout seul ; vous cliquez sur " + ui("Discussion") + " sur une ligne quand vous voulez la conversation.</td></tr>"
               "<tr><th scope=\"row\">Depuis les conversations</th><td>Une fenêtre de conversation s'ouvre pour chaque client quand il est invité ou vous chuchote. Sa commande, les boutons pour agir dessus et la liste des enchantements sont dans cette fenêtre.</td></tr></tbody></table>"),
      ("where", "Le troisième écran de la configuration, ou Réglages &gt; Général &gt; " + ui("Ma façon de travailler") + "."),
      ("default", "Depuis le Comptoir."))

entry("chats-one-whisper", "Un seul chuchotement par visite",
      "Limite à un seul message ce que l'addon chuchote à un client.",
      ("when", "L'addon accepte un client."),
      ("does", "<p>Envoie un seul chuchotement : l'invitation, ou l'unique réponse qui la remplace. Tout le reste est dit dans le chat de groupe, et seulement une fois le client dans votre groupe. S'il n'est pas dans le groupe, ce n'est pas dit du tout. Un client déjà dans votre groupe reçoit sa réponse dans le chat de groupe et jamais de chuchotement.</p>"
               "<p>L'exception est une question de sa part : quand l'addon a demandé quel enchantement et qu'il en nomme un que vous n'avez pas, la réponse le lui dit, avec le plus proche que vous ayez. Chaque chose est refusée une seule fois, trois au plus par visite.</p>"
               "<p>Si le chuchotement d'invitation est désactivé, le client est invité sans un mot et reçoit le prix une fois dans le chat de groupe quand il rejoint.</p>"),
      ("ex", chat("<span class=\"c-me\">À Anna : <code>salut Anna, je t'invite pour un portail pour Hurlevent - pourboire bienvenu</code></span>",
                  "<span class=\"c-note\">Modèle : <code>salut {name}, je t'invite pour {service} - {price}</code>. Anna ne reçoit pas de second chuchotement pendant cette visite.</span>")),
      ("where", "Réglages &gt; Automatisation &gt; " + ui("Chuchoter au client en l'invitant") + ". Les textes sont dans la fenêtre Textes."),
      ("limits", "Au <a href=\"#set-automation\">niveau d'automatisation 1</a>, rien n'est chuchoté tant que vous ne cliquez pas sur un bouton. Les chuchotements que vous tapez vous-même ne sont pas limités, et la liste des composants qu'un client demande avec « liste compos » ne compte pas."))

entry("chats-name", "Le nom de l'addon dans vos messages",
      "Met « (via l'addon Mage's BFF) » derrière une ligne, une fois par jour et par client.",
      ("when", "Le premier chuchotement à un client part : l'invitation, ou la question qui la remplace (« quel enchantement veux-tu ? »). Quand il n'y en a pas eu, ou qu'il n'y avait pas la place, la prochaine de ces lignes le porte : votre merci après le paiement, une liste de compos, l'avis que sa commande est prête, ou le mot disant que vous finissez une autre commande."),
      ("does", "<p>L'addon ajoute son nom derrière la ligne terminée : cela marche donc aussi avec vos propres textes. Un client le lit une fois par jour ; dit dans le chat de groupe, il compte comme lu pour tout le groupe. Un texte qui nomme déjà Mage's BFF ne reçoit rien de plus.</p>"),
      ("ex", chat("<span class=\"c-me\">À Anna : <code>salut Anna, je t'invite pour un portail pour Hurlevent - pourboire bienvenu (via l'addon Mage's BFF)</code></span>")),
      ("where", "Réglages &gt; Automatisation &gt; " + ui("Nommer l'addon une fois par jour et par client") + "."),
      ("default", "Actif."),
      ("limits", "Jamais dans votre annonce ou un canal public, et jamais quand cela ferait deux messages au lieu d'un."))

entry("chats-texts", "La fenêtre Textes",
      "Liste chaque ligne que l'addon peut dire pour vous, pour que vous puissiez reformuler ou couper chacune.",
      ("does", "<p>Chaque ligne montre où le texte est dit (Chuchotement, Groupe ou Annonce), quand il est dit, une case à cocher pour l'activer ou le désactiver, un champ pour le reformuler, un bouton " + ui("Défaut") + ", et sous le champ le texte tel qu'un client le lirait (" + ui("Ils lisent") + ") avec un compteur par rapport à la limite de 255 caractères.</p>"
               "<p>Les mots entre accolades sont remplis à l'envoi : <code>{name}</code> le joueur, <code>{service}</code> ce qu'il reçoit, <code>{price}</code> comment c'est tarifé, <code>{dests}</code> les villes que vous pouvez ouvrir, <code>{offer}</code> tout ce que vous vendez avec les prix, <code>{reason}</code> pourquoi une chose ne peut pas être faite. D'autres lignes utilisent <code>{dest}</code>, <code>{gold}</code>, <code>{pos}</code> et <code>{zone}</code>.</p>"
               "<p>L'anglais et le français se modifient séparément avec le bouton " + ui("Édition : anglais") + " / " + ui("Édition : français") + ". Les modules ajoutent leurs propres lignes.</p>"
               "<p>La même fenêtre contient vos <a href=\"#desk-words\">mots déclencheurs et mots à ignorer</a>, vos <a href=\"#chats-quick\">réponses rapides</a> et le <a href=\"#chats-whisper-tabs\">nettoyage des onglets de chuchotement</a>.</p>"),
      ("ex", "Changez le chuchotement d'invitation de <code>salut {name}, je t'invite pour {service} - {price}</code> en <code>{name} : invitation envoyée, {price}</code>. La ligne sous le champ montre comment un client le lit."),
      ("where", "<code>/bff texts</code> (aussi <code>/bff messages</code>), ou Réglages &gt; Général &gt; " + ui("Modifier tous les textes envoyés par l'addon") + " &gt; " + ui("Ouvrir les textes") + "."),
      ("default", "Les lignes marquées « désactivé sauf si coché » sont désactivées. Les autres sont activées."))

entry("chats-quick", "Les réponses rapides et « Vous tapez souvent »",
      "Met sur des boutons, dans la fenêtre de conversation, les courtes lignes que vous tapez toute la journée.",
      ("when", "Vous cliquez sur un bouton de réponse rapide dans la fenêtre de discussion d'un client."),
      ("does", "<p>Envoie cette ligne au client : dans le chat de groupe quand il est dans votre groupe, en chuchotement sinon, ou selon le choix devant la ligne de saisie. Les boutons sont dans la langue du client.</p>"
               "<p>L'addon compte aussi les courtes lignes que vous tapez vous-même aux clients. Une ligne que vous avez tapée trois fois ou plus, et qui n'est pas encore une réponse rapide, est proposée dans la fenêtre Textes après " + ui("Vous tapez souvent :") + ". Trois suggestions au plus sont affichées. Un clic en place une dans la première case de réponse rapide vide, ou dans la dernière case si aucune n'est vide.</p>"),
      ("ex", "Vous tapez sans cesse <code>rdv à la banque</code>. La ligne apparaît comme suggestion ; un clic en fait un bouton de réponse rapide."),
      ("where", "La fenêtre Textes, section " + ui("Réponses rapides") + ". Une case vide retire son bouton."),
      ("default", "Français : <code>j'arrive</code>, <code>une seconde</code>, <code>quelle ville ?</code>, <code>merci !</code>, <code>échange-moi</code>, <code>viens vers moi stp</code>."),
      ("limits", "Six réponses rapides par langue. Une fenêtre trop petite pour deux rangées montre les trois premières."))

entry("chats-pacing", "Le rythme des chuchotements et les longues lignes",
      "Garde l'addon dans les limites de chat du jeu.",
      ("when", "L'addon a plusieurs lignes à envoyer, ou une ligne plus longue que ce que le jeu accepte."),
      ("does", "Envoie une ligne toutes les 0,6 seconde, pour qu'une minute chargée ne déclenche pas la limite anti-flood du jeu. Une ligne de plus de 255 octets part en plusieurs morceaux, coupée entre les mots et jamais à l'intérieur d'un lien, d'un code de couleur ou d'un caractère."))

entry("chats-answers", "Les réponses aux questions",
      "Répond à une question chuchotée qui arrive sans commande.",
      ("when", "Quelqu'un vous chuchote une question de prix comme « combien ? » et rien d'autre. Avec les réponses facultatives cochées : « tu vends quoi », « tu es où » ou « tu peux faire X »."),
      ("does", "<p>Chuchote une seule réponse. Pour une question de prix, c'est toute votre offre avec les prix. Chaque joueur reçoit au plus une réponse de ce genre toutes les deux minutes.</p>"),
      ("ex", chat("Otto chuchote : <code>combien ?</code>", "<span class=\"c-me\">À Otto : <code>salut Otto, des portails pour Hurlevent / Forgefer (20pa + pourboire si vous voulez), eau &amp; nourriture (pourboire bienvenu) - chuchote-moi ce qu'il te faut</code></span>")),
      ("where", "La fenêtre Textes : " + ui("Quand on me demande mes prix") + ", " + ui("Quand on me demande ce que je vends (désactivé sauf si coché)") + ", " + ui("Quand on me demande où je suis (désactivé sauf si coché)") + ", et les deux lignes " + ui("Quand on me demande si je peux faire quelque chose &hellip;") + "."),
      ("default", "Réponse sur les prix : activée. Les autres réponses : désactivées."),
      ("limits", "Envoyées seulement au niveau d'automatisation 2 ou 3, boutique ouverte. Ces réponses ne sont jamais autre chose que des chuchotements, et chacune compte comme l'unique chuchotement de ce client."))

entry("chats-queue-msgs", "Lignes de groupe et avis facultatifs",
      "Des lignes supplémentaires à activer si vous voulez que l'addon en dise plus.",
      ("does", "<p>Chacune est désactivée tant que vous ne la cochez pas dans la fenêtre Textes :</p><ul>"
               "<li>" + ui("Quand je commence à lancer un portail") + " : <code>j'ouvre le portail pour {dest}</code> dans le chat de groupe ;</li>"
               "<li>" + ui("Leur place dans la file quand ils arrivent derrière d'autres") + " : <code>{name}, tu es numéro {pos}, ce ne sera pas long</code>, une fois ;</li>"
               "<li>" + ui("Quand on me chuchote une demande pendant que je finis une commande") + " : <code>salut {name}, je finis une commande, deux minutes</code>, une fois par commande, comme unique chuchotement ;</li>"
               "<li>" + ui("Invitation pour un habitué qui demande toujours la même chose") + " ;</li>"
               "<li>" + ui("Quand un métier annonce que leur commande est prête") + ".</li></ul>"),
      ("default", "Toutes désactivées. Sans elles, l'addon ne dit rien quand un portail s'ouvre."))

entry("chats-language", "La langue du client",
      "Répond à chaque client en anglais ou en français.",
      ("when", "Une demande est lue."),
      ("does", "Détecte le français d'après des mots de la ligne ; tout le reste compte comme de l'anglais. Le client reçoit votre texte pour cette langue."),
      ("where", "Réglages &gt; Langue &gt; " + ui("Les clients reçoivent les réponses en") + " : " + ui("leur langue") + ", " + ui("toujours en anglais") + " ou " + ui("toujours en français") + "."),
      ("default", "leur langue."))

entry("chats-thanks", "Le merci après le paiement",
      "Dit merci une fois qu'un client a payé ou laissé un pourboire.",
      ("when", "Un échange avec de l'argent se termine."),
      ("does", "Dit <code>merci !</code> dans le chat de groupe après une courte pause, pour que cela ne fasse pas machine. Chaque client qui paie est remercié, même deux qui paient à quelques secondes d'écart. Quand un autre client est dans le groupe, le nom vient devant, <code>Anna: merci !</code>, pour que chacun sache que c'est pour lui."),
      ("where", "La fenêtre Textes, ligne " + ui("Après le paiement") + "."),
      ("limits", "L'addon ne réclame jamais de pourboire, et personne n'est marqué impayé faute de pourboire."))

entry("chats-whisper-tabs", "Le nettoyage des onglets de chuchotement",
      "Ferme les onglets de chuchotement temporaires du jeu une fois qu'ils sont devenus silencieux.",
      ("when", "La boutique est ouverte et un onglet de chuchotement est resté silencieux pendant le nombre de minutes que vous avez fixé."),
      ("does", "Ferme cet onglet. Jamais un onglet avec des messages non lus, jamais celui dans lequel vous écrivez, jamais en combat."),
      ("where", "La fenêtre Textes, section " + ui("Onglets de chuchotement") + " : cochez " + ui("Quand la boutique est ouverte, fermer les onglets de chuchotement du jeu restés silencieux depuis") + " et tapez les minutes."),
      ("default", "Désactivé. 5 minutes."),
      ("limits", "Cela repose sur des parties du client de jeu qui n'ont pas été confirmées sur WoW Forever. Si elles manquent, rien n'est fermé."))

# ------------------------------------------------------------------------------------------------ Customers
section("customers", "Clients et gains", "BFF", "t-core",
        "Une fiche pour chaque personne avec qui vous traitez, le fonctionnement des prix et des paiements, et le relevé de ce que vous avez gagné.")

entry("cust-card", "Les fiches clients",
      "Garde une fiche par client, conservée d'une session à l'autre.",
      ("when", "Premier contact : vous avez invité quelqu'un, ou il vous a chuchoté pour quelque chose."),
      ("does", "<p>Crée une fiche tout de suite, pour que le joueur puisse être retrouvé, annoté, étiqueté et contacté avant que le moindre argent change de mains. L'onglet Clients liste tout le monde à gauche et montre la fiche choisie à droite : visites, total payé, première et dernière visite, sa commande habituelle, ses étiquettes, " + ui("Comment je le traite") + ", " + ui("Ma note (affichée au Comptoir et dans la discussion)") + ", et ses paiements.</p>"
               "<p>Les noms de WoW Forever ont deux mots et le jeu ne les écrit pas toujours de la même façon (« Anna », « Anna Stone », « Anna-Market »). L'addon compare d'abord le nom entier, puis son premier mot : un joueur, c'est donc une fiche et une conversation.</p>"),
      ("where", "L'onglet " + ui("Clients") + ". Boutons d'une fiche : " + ui("Discussion") + ", " + ui("Inviter") + ", " + ui("Bloquer") + ", " + ui("Supprimer") + " (cliquez deux fois)."),
      ("limits", "Au plus 1 500 fiches. Les contacts qui n'ont jamais acheté, payé, ni reçu de note ou d'étiquette sont retirés d'eux-mêmes après deux semaines."))

entry("cust-tags", "Les étiquettes et les règles clients",
      "Des étiquettes sur une fiche qui peuvent changer le prix ou la place dans la file.",
      ("does", "<p>Sept étiquettes. Cinq peuvent être posées par règle et sont recalculées chaque fois que quelque chose change : " + ui("Habitué") + ", " + ui("Gros pourboires") + ", " + ui("Membre de la guilde") + ", " + ui("Ami") + ", " + ui("Mauvais payeur") + ". Deux ne se posent qu'à la main : " + ui("Gratuit") + " et " + ui("Paie d'abord") + ". Une étiquette posée à la main reste : une règle ne la change jamais.</p>"
               "<p>Une étiquette peut porter une condition de prix : le prix normal, rien, ou 10 %, 20 %, 25 % ou 50 % de moins. Un client étiqueté " + ui("Gratuit") + " ne paie rien.</p>"),
      ("ex", "Anna atteint trois visites et reçoit " + ui("Habitué") + " par règle. Avec " + ui("Les clients marqués « habitué » passent d'abord") + " activé, elle est servie avant des inconnus qui ont demandé plus tôt."),
      ("where", "Les étiquettes se posent sur la fiche. Les règles sont dans la fenêtre " + ui("Règles clients") + " de l'onglet Clients : " + ui("Habitué après ce nombre de visites") + ", " + ui("Gros pourboires quand le pourboire moyen par visite atteint") + ", et la condition de prix par étiquette."),
      ("default", "Habitué après 3 visites. Gros pourboires à partir d'un pourboire moyen de 50pa par visite."))

entry("cust-returning", "Les clients de retour",
      "Montre ce que vous savez d'un joueur partout où vous le croisez.",
      ("when", "Vous survolez un joueur n'importe où dans le jeu, ou un client connu vous écrit."),
      ("does", "Ajoute une ligne à l'infobulle du jeu : visites, total payé, étiquettes, ce qu'il doit (en rouge) et s'il est bloqué. La fenêtre de discussion et la ligne du Comptoir montrent les mêmes détails de la fiche et votre note."),
      ("ex", "Avec l'accueil facultatif activé, un client dont les trois dernières visites étaient toutes un portail pour Hurlevent est invité avec sa commande habituelle (« encore Hurlevent ? »)."),
      ("where", "La fenêtre " + ui("Règles clients") + " : " + ui("Afficher la fiche client dans les infobulles des joueurs") + " et " + ui("Accueillir un habitué avec sa commande habituelle (« encore Hurlevent ? »)") + "."),
      ("default", "Ligne d'infobulle : activée. Accueil avec la commande habituelle : désactivé."))

entry("cust-block", "Le blocage et les commandes impayées",
      "Traite le cas d'un client qui part sans payer un prix fixe.",
      ("when", "Un client quitte votre groupe alors qu'il doit encore un prix fixe."),
      ("does", "<p>Affiche « Otto est parti en devant 20pa. » et propose un choix : le bloquer, " + ui("Pas maintenant") + ", ou " + ui("Il a payé autrement") + " (la dette est oubliée et rien n'est ajouté à vos gains). Les demandes d'un joueur bloqué ne sont jamais affichées et il n'est jamais invité ni contacté.</p>"
               "<p>Si un joueur bloqué paie plus tard ce qu'il devait, l'addon demande s'il faut le débloquer.</p>"),
      ("where", ui("Bloquer") + " / " + ui("Débloquer") + " sur la fiche du client. Sur une ligne du Comptoir, Maj-clic sur le bouton de retrait pour ne plus jamais afficher ce joueur."),
      ("limits", "Seul un prix fixe peut être dû. Les pourboires ne sont jamais réclamés : sur un service au pourboire seulement, personne n'est donc jamais marqué comme devant quelque chose."))

entry("cust-pricing", "Les modes de prix",
      "Chaque service a un mode de prix ; la formulation, le devis et le contrôle du paiement en découlent.",
      ("does", "<table class=\"vals\"><thead><tr><th>Mode</th><th>Le client paie</th><th>Il lit</th></tr></thead><tbody>"
               "<tr><th scope=\"row\">Gratuit</th><td>Rien.</td><td><code>gratuit</code></td></tr>"
               "<tr><th scope=\"row\">Pourboire seulement</th><td>Rien ; un pourboire est bienvenu.</td><td><code>pourboire bienvenu</code></td></tr>"
               "<tr><th scope=\"row\">Prix fixe</th><td>Le montant.</td><td><code>20pa</code></td></tr>"
               "<tr><th scope=\"row\">Prix + pourboire libre</th><td>Le montant ; un pourboire en plus est bienvenu.</td><td><code>20pa + pourboire si vous voulez</code></td></tr>"
               "<tr><th scope=\"row\">Leurs compos, pourboire seul</th><td>Apporte les composants ; un pourboire est bienvenu.</td><td><code>vos compos, pourboire bienvenu</code></td></tr>"
               "<tr><th scope=\"row\">Leurs compos + mon tarif</th><td>Apporte les composants et paie le montant.</td><td><code>vos compos + 50pa</code></td></tr>"
               "<tr><th scope=\"row\">Mes compos + mon tarif</th><td>Le coût de vos composants plus le montant.</td><td><code>mes compos : 4po 50pa</code></td></tr></tbody></table>"
               "<p>" + ui("payer d'abord") + " coché : le client paie avant d'être servi. Décoché : vous servez d'abord et la barre à une touche propose l'échange ensuite.</p>"
               "<p>" + ui("Dire le prix à ma façon :") + " remplace la formulation de l'addon par la vôtre, pour la langue dans laquelle vous jouez. Écrivez <code>{price}</code> à l'endroit où doit aller le montant.</p>"),
      ("ex", "Tapez <code>20pa, pourboire bienvenu :)</code> et les clients lisent cela au lieu de <code>20pa + pourboire si vous voulez</code>."),
      ("where", "Réglages &gt; Ce que je vends, pour chaque service. Les montants se tapent dans trois champs : or, argent et cuivre. Les modules peuvent ajouter un prix par objet : par ville et par rang (Mage), par enchantement, par recette."),
      ("default", ui("Pourboire seulement") + " pour un nouveau service."),
      ("limits", "Tous les modes ne sont pas proposés pour tous les services ; chaque module liste les modes qui ont un sens pour lui."))

entry("cust-quote", "Un seul devis par visite",
      "Donne à un client un seul prix pour tout ce qu'il a commandé et le garde pour cette visite.",
      ("when", "Un client est accepté."),
      ("does", "Calcule le prix de chaque ligne et le dit en une seule phrase : une formulation unique quand toutes les lignes sont du même genre de service, une courte liste sinon. Le devis reste ce qu'il était même si vous changez votre liste de prix pendant que le client est en route. Une ligne dont l'objet change ensuite (une autre ville, un autre enchantement) reçoit un nouveau devis."))

entry("cust-payment", "Les paiements comparés au prix",
      "Note ce que chaque échange a rapporté et le compare à ce qui était dû.",
      ("when", "Un échange se termine. Rien n'est compté avant."),
      ("does", "<p>Note ce que chaque côté a remis. L'argent est réparti sur les lignes du ticket dans l'ordre, chaque ligne jusqu'à ce qu'elle coûte encore ; ce qui reste est le pourboire. Le résultat est l'un de ceux-ci :</p>"
               "<table class=\"vals\"><tbody><tr><th scope=\"row\">Payé</th><td>La part exigée est couverte. Tout ce qui dépasse est un pourboire.</td></tr>"
               "<tr><th scope=\"row\">Incomplet</th><td>Moins que ce qui était exigé. C'est le seul résultat qui compte comme impayé.</td></tr>"
               "<tr><th scope=\"row\">Pourboire</th><td>Rien n'était exigé et quelque chose est venu.</td></tr>"
               "<tr><th scope=\"row\">Rien</th><td>Rien n'était exigé et rien n'est venu. C'est normal, jamais réclamé.</td></tr></tbody></table>"
               "<p>Un seul échange peut régler toute une commande mixte, et un pourboire qui arrive après le portail est quand même ajouté à cette visite.</p>"),
      ("ex", "Anna doit 20pa pour un portail et échange 50pa. L'addon affiche « Anna a payé 50pa. », inscrit 20pa pour le portail et 30pa comme pourboire."))

entry("cust-guards", "L'alerte d'argent baissé",
      "Vous avertit, vous et vous seul, quand un client baisse l'argent qu'il propose dans une fenêtre d'échange.",
      ("when", "Une fenêtre d'échange est ouverte et l'argent de son côté diminue."),
      ("does", "<p>Affiche une ligne rouge au-dessus de la fenêtre d'échange et un texte du style avertissement de raid quand la somme plus basse reste un instant (en tapant un prix, on passe par de plus petits), et aussitôt quand il accepte avec elle. Les changements de composants ne donnent aucune alerte : ce qu'il pose est compté, et ce qui manque est dans l'onglet " + ui("Composants") + " de sa fenêtre.</p>"),
      ("ex", chat("<code>Otto a baissé l'or : 5pa, c'était 20pa.</code>")),
      ("where", "La fenêtre " + ui("Règles clients") + " de l'onglet Clients, une case à cocher."),
      ("limits", "Rien n'est jamais dit au client, et l'addon n'accepte ni n'annule jamais un échange pour vous."))

entry("cust-earnings", "L'onglet Recettes",
      "Montre ce qui est rentré, par paiement, par commande, par service et par jour.",
      ("does", "<p>Le haut de l'onglet montre ce qui est rentré aujourd'hui, cette semaine et au total, et ce qui reste après les coûts. En dessous, " + ui("Afficher") + " bascule entre cinq vues. L'onglet s'ouvre sur l'analyse de l'activité.</p>"
               "<table class=\"vals\"><tbody><tr><th scope=\"row\">Paiements</th><td>Chaque paiement avec le client et sa répartition sur les services. Cliquez sur l'un d'eux pour ouvrir la conversation.</td></tr>"
               "<tr><th scope=\"row\">Analyse de l'activité</th><td>Sur les 7, 30 ou 120 derniers jours : recettes, coûts, bénéfice et marge, l'évolution par rapport aux jours d'avant, le paiement moyen, le bénéfice par jour travaillé et par heure d'ouverture de la boutique. Un graphique des bénéfices et pertes jour par jour (les recettes en vert au-dessus de la ligne, les coûts en rouge en dessous, une marque blanche pour le bénéfice du jour), le bénéfice par service, les meilleures ventes, les meilleurs jours et heures, les clients revenus et ce que les commandes impayées ont laissé sur la table.</td></tr>"
               "<tr><th scope=\"row\">Commandes</th><td>Chaque commande terminée avec son issue : servie, payée, impayée ou renvoyée.</td></tr>"
               "<tr><th scope=\"row\">Répartition</th><td>L'argent par service, par ville ou objet, ou par heure de la journée. Un pourboire est partagé entre les services de son échange.</td></tr>"
               "<tr><th scope=\"row\">Jours</th><td>Les 30 derniers jours, coûts déduits pour le net.</td></tr></tbody></table>"
               "<p>Les coûts sont les runes que vous avez utilisées et les composants que vous avez fournis. Un " + ui("Objectif de la session") + " montre où vous en êtes par rapport à un montant que vous tapez en or.</p>"),
      ("where", "L'onglet " + ui("Recettes") + ". Pour sortir un paiement des comptes (un remboursement, ou un échange qui n'était pas une vente), faites deux fois un clic droit dessus."),
      ("default", "Pas d'objectif de session."),
      ("limits", "Les 500 derniers paiements sont gardés, et les totaux par jour pendant quatre mois. L'analyse ne connaît que les coûts que l'addon enregistre lui-même : une rune par portail vendu et les composants d'enchantement que vous avez fournis. Le temps d'ouverture de la boutique est compté à partir de la version 0.4.0."))

entry("cust-export", "Recherche, tri, export et import",
      "Retrouve un client et transfère la liste des clients d'un compte à l'autre sous forme de texte.",
      ("does", "<p>L'onglet Clients a un champ " + ui("Chercher un nom") + ", une liste " + ui("Tri") + " et un filtre par étiquette.</p>"
               "<p>" + ui("Exporter les clients") + " donne la liste sous forme de texte à copier avec Ctrl+C. " + ui("Importer les clients") + " lit un texte collé : un nouveau nom reçoit une fiche, un nom connu garde les totaux les plus élevés, les étiquettes et les blocages sont ajoutés, et votre propre note est conservée. Importer deux fois le même texte ne change rien. Le résultat est affiché sous la forme « Importé : 4 nouveaux, 2 fusionnés, 0 ignorés. »</p>"),
      ("limits", "L'import lit chaque champ comme du texte ou comme un nombre. Rien dans le texte collé n'est jamais exécuté."))

# ------------------------------------------------------------------------------------------------ Adverts
section("adverts", "Annonces", "BFF", "t-core",
        "La ligne que vous postez dans Commerce pour trouver des clients : écrite par vous, complétée par l'addon, envoyée uniquement par votre clic.")

entry("ads-list", "Mes annonces",
      "Une liste de huit annonces au plus, chacune avec un nom et un interrupteur Active. Les annonces actives passent à tour de rôle.",
      ("when", "Vous cliquez sur " + ui("Annoncer (la suivante)") + ", sur le bouton Annoncer du Comptoir, ou sur votre propre macro. Chaque clic envoie l'annonce active dont c'est le tour, puis le tour passe à la suivante."),
      ("does", "<p>Le côté gauche de l'onglet Annonces liste vos annonces. Chaque ligne montre le nom de l'annonce, son canal, et si elle est " + ui("ACTIVE") + " ou " + ui("au repos") + ". La coche devant une ligne la fait passer de l'un à l'autre. Cliquez sur une ligne pour ouvrir cette annonce dans l'éditeur à droite.</p>"
               "<p>Une annonce au repos est gardée mais jamais envoyée. Une annonce active qui porte sur une chose que vous ne vendez pas en ce moment attend d'elle-même. L'annonce qui part ensuite est marquée « suivante ».</p>"
               "<p>" + ui("+ Nouvelle annonce") + " en ajoute une. La première fois que vous ouvrez l'onglet, une annonce est créée pour vous, afin qu'il y ait quelque chose à regarder.</p>"),
      ("ex", "Vous gardez une annonce de portails, une annonce d'enchantement et une pour une seule épée. Ce soir, vous mettez l'annonce de l'épée au repos. Chaque clic sur Annoncer envoie maintenant l'annonce de portails, puis l'annonce d'enchantement, puis de nouveau l'annonce de portails."),
      ("where", "L'onglet " + ui("Annonces") + ", section " + ui("Mes annonces") + "."),
      ("default", "Une annonce, active, envoyée dans Commerce."),
      ("limits", "Huit annonces au plus. Une annonce n'est jamais envoyée autrement que par votre propre clic ou appui de touche ; le jeu ne laisse pas un addon poster dans les canaux publics sur une minuterie."))

entry("ads-builder", "L'éditeur d'annonces",
      "Construit le texte d'une annonce à partir de cinq choix, pour que vous n'ayez pas à l'écrire.",
      ("does", "<p>Le côté droit de l'onglet Annonces est l'éditeur de l'annonce choisie dans la liste :</p>"
               "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">1. Elle commence par</th><td>Vends, Je propose, Dispo :, Ouvert :, ou rien.</td></tr>"
               "<tr><th scope=\"row\">2. Elle annonce</th><td>" + ui("Tout ce que je vends") + ", ou une ou plusieurs des choses que vous vendez (Mage, Enchantement, Métiers), ou " + ui("Seulement des liens") + ". Ce que vous cochez est complété avec vos prix et suit ce qui est activé au Comptoir.</td></tr>"
               "<tr><th scope=\"row\">3. Liens dedans</th><td>" + ui("Mon livre d'Enchantement") + ", " + ui("Mes enchantements étoilés") + ", et des objets à l'unité (voir <a href=\"#ads-items\">Des annonces pour un seul objet</a>).</td></tr>"
               "<tr><th scope=\"row\">4. Elle finit par</th><td>/w moi, chuchotez-moi ce qu'il vous faut, MP, pourboire bienvenu, /w moi, ou rien.</td></tr>"
               "<tr><th scope=\"row\">5. Elle part dans</th><td>Commerce, Général, Dire ou Crier.</td></tr></tbody></table>"
               "<p>" + ui("Nom :") + " est un nom pour vous seul ; les clients ne le voient jamais. Le grand bouton en haut à droite fait passer l'annonce de " + ui("ACTIVE") + " à " + ui("au repos") + ". " + ui("Dupliquer") + " copie l'annonce, " + ui("Supprimer") + " la retire.</p>"
               "<p>" + ui("Ou écrivez-la vous-même :") + " contient le texte produit par les choix. Tapez-y pour écrire le vôtre ; l'annonce est alors marquée comme écrite à la main, et n'importe quel choix au-dessus la reconstruit à partir des choix.</p>"),
      ("ex", "<p>Commence par Vends, annonce tout, finit par /w moi, pour un mage qui vend des portails et de l'eau :</p>" +
             chat("<span class=\"c-me\">[Commerce] Vous : <code>Vends des portails pour Hurlevent / Forgefer (20pa + pourboire si vous voulez), eau &amp; nourriture (pourboire bienvenu) - /w moi</code></span>")),
      ("where", "L'onglet " + ui("Annonces") + "."),
      ("limits", "Les liens d'Enchantement demandent le module Enchantement. Dans un client français, les débuts et les fins sont proposés en français."))

entry("ads-items", "Des annonces pour un seul objet",
      "Met dans une annonce le lien d'une chose que vous fabriquez : une épée, un sac, un enchantement.",
      ("when", "Vous cliquez sur " + ui("+ Un objet que je fabrique...") + " dans l'éditeur, ou vous faites Maj-clic sur un objet ou une recette (dans vos sacs ou une fenêtre de métier) pendant que l'onglet Annonces est ouvert."),
      ("does", "<p>" + ui("+ Un objet que je fabrique...") + " liste vos métiers, puis leurs recettes, 18 à la fois. L'objet que vous choisissez est ajouté à l'annonce sous forme de lien. Quatre objets au plus tiennent dans une annonce ; " + ui("Retirer le dernier objet") + " en enlève un.</p>"
               "<p>Cochez " + ui("Seulement des liens") + " à l'étape 2 pour une annonce qui ne nomme que l'objet, sans le reste de ce que vous vendez.</p>"),
      ("ex", "<p>Un forgeron garde une annonce par arme, toutes actives, et elles passent à tour de rôle avec l'annonce générale :</p>" +
             chat("<span class=\"c-me\">[Commerce] Vous : <code>Je propose [Espadon en thorium] - MP</code></span>")),
      ("where", "L'onglet " + ui("Annonces") + ", étape " + ui("3. Liens dedans") + "."),
      ("limits", "La liste des recettes vient des modules Métiers et Enchantement : ouvrez donc d'abord une fois votre fenêtre de métier."))

entry("ads-preview", "Les gens liront",
      "Montre l'annonce exactement comme elle sera postée.",
      ("does", "<p>Sous l'éditeur, " + ui("Les gens liront :") + " montre le texte complété de l'annonce que vous construisez, sa longueur, et ce qu'elle a rapporté. " + ui("Envoyer celle-ci") + " envoie cette annonce quel que soit le tour. Après tout envoi, les boutons décomptent " + ui("Attendre <i>N</i> s") + " pendant 30 secondes, durant lesquelles un autre clic ne fait rien.</p>"
               "<p>L'annonce est construite d'après ce qui est vrai à cet instant : les portails que vous pouvez ouvrir, vos prix, les services activés. Un service désactivé ou en rupture de stock n'y figure pas.</p>"),
      ("limits", "Quand il n'y a rien à vendre, l'addon affiche « Rien à annoncer : aucun service n'est prêt. » et n'envoie rien. Si vous n'êtes pas dans le canal choisi, il affiche que l'annonce n'a pas été envoyée."))

entry("ads-macro", "Annoncer depuis vos barres d'action",
      "Une macro qui envoie la prochaine annonce active, à placer sur n'importe quelle barre d'action ou touche.",
      ("when", "Vous cliquez sur la macro ou appuyez sur sa touche."),
      ("does", "<p>" + ui("Bouton pour mes barres") + " crée une macro nommée « BFF Ad » et la met sur votre curseur : déposez-la sur une barre d'action. Le texte de la macro est <code>/bff ad</code>, vous pouvez donc aussi écrire cette ligne dans une macro à vous.</p>"),
      ("where", "L'onglet " + ui("Annonces") + ", sous la liste. Ou tapez <code>/bff ad</code>."),
      ("limits", "La macro ne peut pas être créée en combat, et il faut un emplacement de macro libre. L'attente de 30 secondes entre deux annonces s'applique toujours."))

entry("ads-fit", "Tenir sur une ligne de chat",
      "Garde une annonce dans les 255 octets que le jeu accepte sur une ligne.",
      ("when", "Pendant que vous tapez, et quand l'annonce est envoyée."),
      ("does", "Affiche un compteur sous l'annonce que vous construisez, par exemple « 187 sur 255 ». Quand le texte complété est trop long, les derniers éléments de l'offre sont retirés un par un, puis les derniers liens ; un lien n'est jamais coupé. Le compteur dit alors combien de morceaux ont été laissés de côté pour que cela tienne. Une longue annonce écrite avec vos propres mots qui ne tient toujours pas est envoyée en plusieurs lignes, et le compteur dit combien."),
      ("limits", "Un lien compte avec son code caché : une annonce avec beaucoup de liens se remplit donc plus vite qu'il n'y paraît."))

entry("ads-results", "Ce qu'une annonce a rapporté",
      "Compte les demandes qui suivent chaque annonce.",
      ("when", "Une nouvelle demande arrive dans les trois minutes qui suivent une annonce."),
      ("does", "Attribue la demande à cette annonce. Sous " + ui("Les gens liront :") + ", l'onglet montre combien de fois l'annonce a été envoyée et combien de demandes ont suivi, par exemple « envoyée 4, demandes ensuite 3 »."),
      ("limits", "Changer le texte d'une annonce remet son compteur à zéro : les chiffres appartiennent à un texte. Le compteur ne peut pas dire si une demande venait vraiment de l'annonce."))

entry("ads-market", "Le panneau du marché",
      "Montre quand les gens demandent, quel jour et à quelle heure, ce qu'ils demandent et si vous l'avez, et qui d'autre vend.",
      ("does", "<ul>"
               "<li><b>Demandes par heure de la journée</b>, en barres dorées, avec l'heure la plus chargée.</li>"
               "<li><b>Quand ouvrir : par jour et par heure</b> : une grille des sept jours sur 24 heures. Chaque jour est nuancé par rapport à sa propre heure la plus chargée, qui est la case la plus claire et est écrite au bout de la ligne. Survolez un jour pour son total ; cliquez sur un jour et les barres du dessus montrent ce jour seul, cliquez de nouveau pour tous les jours. Les trois heures les plus chargées de la semaine sont nommées sous la grille.</li>"
               "<li><b>Le plus demandé, vous l'avez</b> (vert) et <b>Le plus demandé, vous ne l'avez pas</b> (rouge) : six lignes chacun, avec le nombre de fois. Une recette que vous connaissez mais dont les composants vous manquent compte comme la vôtre. Une demande qui ne nomme rien (« LF enchanter ») n'est dans aucune des deux listes.</li>"
               "<li><b>Demandé ailleurs, dernière heure</b> : ce que les vendeurs équipés de l'addon ont entendu dans les autres zones.</li>"
               "<li><b>Invitations, 7 derniers jours</b> : combien d'invitations sont parties, combien ont été acceptées, combien de joueurs étaient déjà dans un groupe (et combien de ceux-là avaient été invités aussitôt, dans la seconde suivant leur ligne), combien ont refusé. Tous services confondus.</li>"
               "<li><b>Les autres vendeurs</b> vus en train d'annoncer dans les 15 dernières minutes, avec le prix le plus bas et le plus haut qu'ils ont donné par service.</li>"
               "</ul><p>Le bouton en haut à droite passe d'un de vos services à l'autre ; toutes les vues le suivent.</p>"),
      ("where", "Le bouton " + ui("Marché") + " du Comptoir, " + ui("Demande par heure") + " en bas de l'onglet Annonces, ou <code>/bffmarket</code>."),
      ("limits", "<p>Vos chiffres sont les demandes que votre propre addon a entendues pendant que vous étiez connecté, boutique ouverte ou fermée, gardées 30 jours. Une demande pour un service que vous avez désactivé est comptée aussi, une fois par personne et par chose en dix minutes.</p><p>Ce que les autres vendeurs rapportent des autres zones est gardé aussi, à part des vôtres et jamais ajouté : cela s'affiche en fines lignes bleues sur les barres horaires, chacune à sa propre échelle. Deux vendeurs d'une même ville entendent la même discussion : le nombre le plus élevé est gardé, pas la somme. Les annonces des autres vendeurs ne sont gardées que pour la session.</p>"))

entry("ads-materials", "Offres de composants et stock souhaité",
      "Trouvez des vendeurs pour vos besoins et des acheteurs pour vos surplus sur Commerce, même boutique fermée.",
      ("where", ui("Marché") + " &gt; " + ui("Offres de composants") + " ou <code>/bff mats</code>. Activez Commerce dans Réglages &gt; Écoute."),
      ("does", "Dans " + ui("Stock souhaité") + ", faites Maj-clic sur un objet ou entrez son identifiant et la quantité à garder. Zéro efface l’objectif. BFF met de côté les composants des clients et ceux des commandes acceptées, puis garde le maximum entre votre objectif et votre liste d’achats d’enchantement. " + ui("Offres du commerce") + " affiche les annonces pour un seul objet. " + ui("Chuchoter") + " ouvre une discussion vide. Activez " + ui("Alertes locales") + " pour être prévenu."),
      ("ex", "Avec 50 poussières, dont 5 confiées par un client, 10 pour les commandes et 20 à garder, vous pouvez en vendre 15. Pour <code>Achète 100 poussières 40pa pièce</code>, BFF compare les prix sur ces 15 unités."),
      ("limits", "Jusqu’à 80 offres en mémoire pendant 15 minutes. " + ui("Mieux que l’HV") + " exige un prix unitaire explicite plus avantageux que le dernier relevé Auctionator, hors frais. Vérifiez le prix et la quantité. L’assistant n’envoie aucun message et ne lance aucun échange."))

entry("ads-network", "Les vendeurs s'entraident",
      "Les copies de l'addon se passent les demandes qu'elles ne peuvent pas servir, et partagent ce qui est demandé.",
      ("when", "On vous chuchote une demande que vous ne pouvez pas faire, par exemple un portail que vous n'avez pas appris, et un autre vendeur avec l'addon est dans votre zone, boutique ouverte, et capable de le faire. Quand la personne ne le nomme qu'après que votre addon a demandé lequel (« LF enchanter », puis « demonslaying »), elle n'est pas passée automatiquement, car elle peut prendre le plus proche que vous proposez : elle est listée dans l'activité, avec un bouton pour la passer."),
      ("does", "<p>L'acheteur reçoit votre court « désolé » habituel. En arrière-plan, votre addon demande aux autres qui peut, et passe la demande à l'un de ceux qui répondent : un membre de votre <a href=\"#ads-community\">communauté</a> d'abord, puis un favori, puis le premier à répondre, jamais un vendeur que vous avez bloqué. Elle apparaît sur le Comptoir de ce vendeur, et son addon invite ou chuchote selon ses propres réglages, avec une ligne comme « salut Nora, Mara m'a dit que tu cherches un portail pour Darnassus ».</p><p>Toutes les cinq minutes, chaque addon partage aussi le nombre de demandes entendues autour de lui. Le panneau du marché montre ce qui a été demandé dans les autres zones pendant la dernière heure.</p>"),
      ("where", ui("Réglages") + " &gt; " + ui("Automatisation") + " &gt; " + ui("Travailler avec les autres vendeurs BFF") + ", activé par défaut. L'onglet " + ui("Entraide") + " liste les vendeurs et qui a passé qui."),
      ("limits", "Les addons se parlent par un canal de discussion caché ; rien n'apparaît dans le chat de qui que ce soit. Envoyé : le service demandé, votre zone, votre classe, ce que vous vendez et si votre boutique est ouverte, si vous vous téléportez vers les clients des autres villes, des nombres (demandes, clients passés cette semaine, remerciements reçus), une empreinte de chacune de vos communautés, les noms de celles que vous listez (<a href=\"#ads-community\">la liste des communautés</a>), et le nom du seul acheteur au seul vendeur qui le prend. Jamais envoyé : prix, recettes, conversations, votre liste de clients. Une recommandation est un service : rien n'est dû et rien n'est compté comme une dette. Seules les demandes qu'on vous chuchote sont passées, et seulement dans une même zone."))

entry("ads-community", "Les communautés de vendeurs",
      "Les vendeurs de confiance, en un groupe : les clients que vous ne pouvez pas servir vont d'abord chez eux, et les leurs viennent à vous.",
      ("when", "Vous ouvrez l'onglet " + ui("Entraide") + ". Les autres vendeurs y apparaissent quand leur addon dit bonjour sur le canal caché, toutes les cinq minutes."),
      ("does", "<ul>"
               "<li><b>Fondez ou rejoignez une communauté</b> en tapant son nom, ou choisissez-en une sous " + ui("Communautés") + ". Tous ceux qui ont tapé le même nom sont membres. Son emblème vient du nom : chaque membre voit le même.</li>"
               "<li><b>Communautés</b> : la liste des communautés à rejoindre. Chaque ligne montre l'emblème, le nom, le nombre de membres et combien sont en ligne, ce qu'ils vendent, et " + ui("Rejoindre") + " (si vous êtes déjà dans trois, il demande laquelle quitter). Les vôtres sont en dessous. Une communauté est dans la liste tant qu'un de ses membres la liste, ce qui est le réglage par défaut : son nom passe alors sur le canal. " + ui("Options") + " &gt; " + ui("Montrer … dans la liste des communautés") + " retire la vôtre de la liste : seule une empreinte du nom passe, et seuls ceux qui connaissent le nom peuvent entrer.</li>"
               "<li><b>Jusqu'à trois communautés.</b> Elles sont en rang en haut de l'onglet, dans l'ordre : les clients que vous ne pouvez pas servir vont d'abord aux membres de la première, puis de la deuxième, puis de la troisième. " + ui("Options") + " &gt; " + ui("Premier choix pour mes clients") + " en met une en tête ; " + ui("+ En rejoindre une autre") + " en ajoute une. Une invitation quand vous êtes déjà dans trois demande laquelle quitter pour elle.</li>"
               "<li><b>Se téléporte</b> : un mage peut dire aux autres qu'il se téléporte vers les clients des autres villes (" + ui("Options") + " &gt; " + ui("Je me téléporte vers les clients des autres villes") + "). Sa ligne indique " + ui("se téléporte") + ", tout comme les menus pour passer un client, et la liste des communautés les compte. La plupart des vendeurs ne peuvent pas aller vite dans une autre ville : c'est bon à savoir.</li>"
               "<li><b>Invitez</b> un vendeur en ligne, ou n'importe qui par son nom : son addon lui demande s'il veut entrer. Le nom n'est envoyé qu'à ce vendeur.</li>"
               "<li><b>Membres</b> : qui est en ligne et où, si sa boutique est ouverte, ce qu'il vend (en icônes), combien de clients il a passés cette semaine, les remerciements reçus, et combien de clients vous vous êtes passés. Un clic lui chuchote, lui passe un client que vous n'avez pas pu servir, ou le met en favori ou le bloque.</li>"
               "<li><b>Ce que nous couvrons</b> : une pastille par service vendu par les membres, verte tant que l'un d'eux est en ligne, et les services que personne ne vend encore : de quoi inviter un vendeur. <b>Les plus serviables cette semaine</b> classe les membres par clients passés.</li>"
               "<li><b>Activité</b> : les chuchotements que vous n'avez pas pu servir dans la dernière heure, chacun avec " + ui("Passer") + " ; les clients passés dans chaque sens, avec " + ui("Merci") + " ; les remerciements ; les membres qui arrivent et qui partent ; les invitations, avec " + ui("Rejoindre") + ".</li>"
               "<li><b>Autres vendeurs</b> : tous les autres rencontrés, avec une étoile pour les favoris, et bloquer, inviter ou oublier d'un clic. " + ui("Ajouter un favori :") + " prend un nom que vous connaissez mais pas encore rencontré ici.</li></ul>"
               "<p>Quand un client qu'un autre vendeur vous a envoyé paie, votre addon remercie ce vendeur tout seul, une fois : une ligne dans son chat dit que vous avez servi le client.</p>"),
      ("ex", chat("<span class=\"c-note\">Dans le chat de Mara, après qu'Anna a payé Elara : <code>Elara a servi Anna et vous remercie.</code></span>")),
      ("where", "L'onglet " + ui("Entraide") + ". Son bouton " + ui("Options") + ", pour la communauté affichée : " + ui("Premier choix pour mes clients") + ", " + ui("Montrer … dans la liste des communautés") + ", la quitter, " + ui("Je me téléporte vers les clients des autres villes") + " (mages), " + ui("Seuls les membres et les favoris reçoivent mes clients") + ", " + ui("Remercier tout seul quand un client envoyé paie") + "."),
      ("default", "Pas de communauté. Une communauté fondée ou rejointe : dans la liste. Se téléporter vers les autres villes : désactivé. Remercier tout seul : activé. Seuls les membres et les favoris : désactivé."),
      ("limits", "Trois communautés par personnage. La liste montre les communautés qu'un membre a listées dans la dernière semaine ; celles d'un vendeur bloqué en sont absentes. Les invitations durent une demi-heure et n'atteignent que les vendeurs qui utilisent l'addon. Un client passé à la main n'est pris que par un vendeur qui vous a dans sa communauté ou ses favoris, et son addon invite ou chuchote le client selon ses propres réglages. Les chiffres des autres membres sont ce que leur addon a dit en dernier : au plus cinq minutes de retard tant qu'ils sont en ligne."))

# ------------------------------------------------------------------------------------------------ Mage
section("mage", "Mage", "BFF_Mage", "t-mage",
        "Portails, téléportations, eau et nourriture invoquées. Actif pour un personnage mage.")

entry("mage-reading", "La lecture des demandes de portail",
      "Trouve quelle ville veut un client d'après la façon dont les joueurs écrivent vraiment.",
      ("does", "<p>Connaît les villes par leur nom, par leur forme courte (SW, IF, Darn, Org, UC, TB) et par les fautes de frappe courantes, et de nombreuses graphies de « portail » (port, tp, prt, protal, portail&hellip;). Ensuite :</p><ul>"
               "<li><strong>Là où il se trouve n'est pas là où il va.</strong> Une ville après « from », « in », « at », « near », « depuis » ou « je suis à » est l'endroit où se tient le joueur : « i am at sw » ne demande rien pour Hurlevent.</li>"
               "<li><strong>Un trajet.</strong> Quand deux villes sont reliées par un tiret, « to » ou « &gt; », la première est l'endroit où il se trouve et la dernière celui où il veut aller.</li>"
               "<li><strong>Un choix.</strong> « SW or IF » veut dire que l'une ou l'autre convient : l'addon en choisit une que vous pouvez ouvrir, et pas la ville où vous vous tenez.</li>"
               "<li><strong>Pas de ville.</strong> La demande est listée comme « Portail ? » et le client se voit demander où il va, avec la liste des villes que vous pouvez ouvrir.</li>"
               "<li><strong>Pas pour un mage.</strong> Les lignes qui parlent d'invocation de joueurs ou d'un démoniste sont ignorées.</li></ul>"),
      ("ex", chat("[Commerce] Otto : <code>port SW - Darn</code>") + "<p>Lu comme un portail pour Darnassus, de la part d'un joueur qui se tient à Hurlevent.</p>" +
             chat("Anna chuchote : <code>portail svp</code>", "<span class=\"c-me\">À Anna : <code>salut Anna, tu vas où ? (Hurlevent, Forgefer) - pourboire bienvenu</code></span>")),
      ("where", "Les textes « tu vas où » sont " + ui("Quand la ville n'est pas précisée") + " et " + ui("Dans le groupe, quand il me manque la ville") + " dans la fenêtre Textes."),
      ("limits", "Un chuchotement est lu souplement, mais il doit quand même ressembler à une demande : une ligne courte, un mot de demande ou une question, ou un mot de portail à côté d'une ville."))

entry("mage-tab", "L'onglet Mage",
      "Un tableau de tous les sorts de portail, de téléportation et d'invocation, qui dit si vous pouvez les lancer maintenant.",
      ("does", "<p>Liste " + ui("Portails") + ", " + ui("Téléportations (vous seul)") + " et " + ui("Invocation") + " avec le <a href=\"#desk-verdict\">verdict</a> de chacun, et une ligne comme « Mage niveau 43. Prochain portail : Darnassus au niveau 50. » L'onglet contient aussi " + ui("Le stock que je garde prêt") + ", le " + ui("Plan d'invocation") + ", les " + ui("Options de ravitaillement") + " et " + ui("À apprendre ensuite") + ".</p>"
               "<p>Une demande pour un portail que vous ne pouvez pas ouvrir est quand même listée, avec la raison. Un joueur qui chuchote pour ce portail reçoit une seule réponse courte et pas d'invitation.</p>"),
      ("where", "L'onglet " + ui("Mage") + ". " + ui("Barre et extras...") + " dans cet onglet, ou <code>/magebff</code>, ouvre les options du mage."))

entry("mage-bar", "La barre de portails",
      "La barre d'action propre au mage : un bouton par ville, plus l'invocation.",
      ("does", "<p>Un bouton par ville : le clic gauche lance le portail, le clic droit lance votre propre téléportation. Aussi le meilleur rang d'eau et de nourriture que vous connaissez, la gemme de mana, " + ui("Annoncer") + " et " + ui("Me trouver") + ". La barre reste visible en combat. Chaque ville peut aussi être lancée depuis un raccourci clavier.</p>"),
      ("where", "<p>Options du mage (<code>/magebff</code>, ou clic droit sur la poignée de la barre), section " + ui("Barre d'actions") + " : " + ui("Afficher la barre") + ", " + ui("La verrouiller") + ", " + ui("Verticale") + ", " + ui("La masquer quand la boutique est fermée") + ", " + ui("Montrer les sorts non appris") + " (grisés, avec la raison dans l'infobulle), " + ui("Lignes") + ", " + ui("Taille") + ". <code>/magebff bar</code> l'affiche ou la masque.</p>"),
      ("default", "Affichée, une ligne, horizontale, non verrouillée. Les sorts que vous n'avez pas appris ne sont pas montrés."),
      ("limits", "Les boutons sont sécurisés : leurs sorts ne peuvent donc pas changer en combat. Un changement attend la fin du combat. Cette barre est distincte de la <a href=\"#desk-bar\">barre à une touche</a>."))

entry("mage-shared", "Les portails partagés",
      "Sert plusieurs clients pour la même ville avec un seul portail et une seule rune.",
      ("when", "Deux clients ou plus de votre groupe attendent le même portail."),
      ("does", "<p>Liste le sort une seule fois et propose le portail tout de suite ; chaque client paie ensuite, comme pour un portail destiné à une seule personne.</p><p>Si le réglage ci-dessous est coché et que le prix est fixe, la barre à une touche ouvre d'abord un échange avec chacun d'eux à tour de rôle (« Encaisser 20pa de Anna », avec un compteur comme « 1 sur 3 ont payé ») et ne propose le portail que lorsque tous ont payé. " + ui("Ouvrir quand même") + " cesse d'attendre et propose le portail tout de suite ; celui qui n'a pas payé est marqué comme devant le prix.</p>"
               "<p>Un client qui rejoint le groupe alors que le portail est encore ouvert est couvert par lui et n'a pas besoin d'un second sort. Voir <a href=\"#desk-missed\">un portail que le client a raté</a>.</p>"),
      ("ex", chat("<span class=\"c-me\">[Groupe] Vous : <code>20pa chacun avant le portail Hurlevent svp, je vous échange un par un</code></span>")),
      ("where", "Réglages &gt; Automatisation &gt; " + ui("Encaisser tout le monde avant un portail partagé") + " (sous Plus d'options). La ligne de groupe est " + ui("Avant un portail partagé par plusieurs") + " dans la fenêtre Textes. Le paiement avant ou après se règle par service avec " + ui("payer d'abord") + "."),
      ("default", "Encaisser d'abord : désactivé. Les clients sont souvent dispersés dans la ville, et attendre chacun d'eux retarde le portail."))

entry("mage-clock", "Le minuteur de portail",
      "Un petit minuteur pour le portail que vous venez d'ouvrir.",
      ("when", "Vous ouvrez un portail."),
      ("does", "Décompte la minute pendant laquelle le portail reste ouvert et liste les membres du groupe qui ont demandé cette ville et sont encore à côté de vous (« Encore là : Otto »). Quand ils sont tous partis, il affiche « Tous ceux qui l'ont demandé sont partis. » Le bouton " + ui("Rappel") + " dit une courte ligne dans le chat de groupe : le portail se ferme, avec les noms de ceux qui sont encore là."),
      ("where", "Options du mage, section " + ui("Me trouver et minuteur de portail") + " : " + ui("Afficher le minuteur de portail") + ". Faites glisser le minuteur pour le déplacer."),
      ("limits", "Le rappel n'est dit que lorsque vous cliquez dessus."))

entry("mage-runes", "Le compteur de runes et le réassort chez le marchand",
      "Suit vos Runes des portails et vos Runes de téléportation, et peut en racheter.",
      ("when", "Vos sacs changent, ou vous ouvrez un marchand qui vend des runes."),
      ("does", "<p>Affiche les deux compteurs sur la barre de portails et dans l'onglet Mage. À trois runes ou moins, il affiche un avertissement comme « Plus que 2 Runes des portails. », et à zéro « Vous n'avez plus de Runes des portails. » Sans rune, une demande de portail reçoit le verdict " + ui("Pas de composant") + " et n'est pas servie. Chaque rune utilisée pour un client est inscrite comme un coût, pour que les Recettes puissent montrer le net.</p>"
               "<p>Avec le réassort activé, ouvrir un marchand qui en vend achète des runes jusqu'à vos quantités cibles et dit ce qui a été acheté.</p>"),
      ("where", "Options du mage, section " + ui("Réassort chez le marchand") + " : " + ui("Acheter des runes quand un marchand en vend") + ", " + ui("Runes des portails à garder") + ", " + ui("Runes de téléportation à garder") + ", " + ui("Limite d'or par visite") + ". <code>/magebff restock</code> achète tout de suite quand un marchand est ouvert."),
      ("default", "Réassort désactivé. Quantités cibles quand il est activé : 20 Runes des portails, 10 Runes de téléportation, au plus 5 po par visite."),
      ("limits", "Ne dépense jamais plus que la limite d'or en une visite. Le prix est lu chez le marchand, pas supposé."))

entry("mage-supply", "Les demandes d'eau et de nourriture",
      "Lit les quantités et les niveaux, et invoque le rang que le client peut réellement utiliser.",
      ("does", "<p>L'eau et la nourriture sont des services distincts, avec chacun son interrupteur et son prix, tarifés par pile. Dans une demande, l'addon lit :</p><ul>"
               "<li><strong>Les quantités.</strong> « 2 stacks », « 3 piles » et « 2x stack » sont des piles. Un nombre seul compte des objets : « 40 water », c'est deux piles.</li>"
               "<li><strong>Les niveaux.</strong> « lvl 45 », « level 45 » ou « niveau 45 » est le niveau du client, pas une quantité.</li></ul>"
               "<p>Quand le niveau du client est connu, le bouton d'invocation lance le meilleur rang que ce niveau peut boire ou manger. Un client de niveau 20 ne peut pas utiliser de l'eau de niveau 45.</p>"),
      ("ex", chat("[Commerce] Anna : <code>niveau 45 besoin de 2 piles d'eau</code>") + "<p>Deux piles d'eau, du meilleur rang qu'un personnage de niveau 45 peut boire.</p>"),
      ("limits", "Une commande est plafonnée à 60 piles."))

entry("mage-stock", "Le stock et le plan d'invocation",
      "Garde de l'eau et de la nourriture prêtes, et planifie les sorts pour les commandes en route.",
      ("when", "Personne n'attend d'être servi et vous avez moins de piles que votre quantité cible, ou des commandes sont en route."),
      ("does", "<p>La barre à une touche propose « Invoquer : eau pour le stock (1 sur 2 piles) ». Le " + ui("Plan d'invocation") + " de l'onglet Mage montre les sorts nécessaires par sorte (commandés, pour le stock, dans les sacs), le mana nécessaire par rapport à ce que vous avez, et les emplacements de sac libres. Si le mana ne couvre pas le prochain sort, la barre dit de boire d'abord ; si les sacs sont pleins, elle le dit.</p>"),
      ("where", "L'onglet Mage, " + ui("Le stock que je garde prêt") + " : cliquez sur un bouton pour plus de piles, clic droit pour moins, 0 pour jamais."),
      ("default", "Eau : 2 piles. Nourriture : 1 pile."),
      ("limits", "0 à 6 piles par sorte. Un sort lancé est compté comme une pile."))

entry("mage-big", "Les commandes plus grandes qu'un échange",
      "Remet une grosse commande d'eau ou de nourriture sur plusieurs échanges.",
      ("when", "Une commande dépasse les six piles qu'un échange peut contenir."),
      ("does", "Place jusqu'à six piles dans chaque échange et tient le compte, affiché sous la forme « 6 sur 20 donnés ». La ligne reste ouverte jusqu'à ce que chaque pile ait été remise, que cela prenne un échange ou quatre. Si vos sacs sont pleins alors qu'il y a quelque chose à remettre, la remise passe en premier parce qu'elle fait de la place."),
      ("limits", "Au <a href=\"#set-automation\">niveau d'automatisation 3</a>, les piles sont placées pour vous dans la fenêtre d'échange ; sinon la barre propose un bouton pour le faire."))

entry("mage-prices", "Des prix particuliers par ville et par rang",
      "Fixe un prix différent pour une ville ou pour un rang d'eau ou de nourriture.",
      ("does", "Un montant tapé pour une ville ou un rang remplace le prix normal du service pour cet élément. Vide veut dire le prix normal ; 0 veut dire gratuit."),
      ("ex", "Les portails coûtent 20pa, mais vous tapez <code>1g</code> pour Darnassus."),
      ("where", "Options du mage, section " + ui("Prix particuliers") + ". Écrivez <code>50s</code>, <code>1g 20s</code> ou <code>0</code>. L'eau et la nourriture sont par pile, selon le rang."))

entry("mage-extras", "Les options de ravitaillement",
      "Trois comportements facultatifs pour l'eau et la nourriture.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">Ravitaillement de raid : gratuit pour ma guilde et mon raid</th><td>L'eau et la nourriture ne coûtent rien aux membres de votre guilde ou de votre raid qui sont dans votre groupe. Chaque joueur a droit à une part par session, pour qu'un seul joueur ne puisse pas vous vider.</td></tr>"
               "<tr><th scope=\"row\">Cadeau pour un gros pourboire</th><td>Un client de votre groupe qui donne un pourboire d'un montant fixé ou plus reçoit des piles supplémentaires : dans le même échange quand l'addon remplit les échanges pour vous, dans le suivant sinon.</td></tr>"
               "<tr><th scope=\"row\">M'avertir si je me déconnecte avec du stock invoqué</th><td>L'eau et la nourriture invoquées disparaissent après 15 minutes de déconnexion. L'avertissement est affiché quand le décompte de déconnexion commence.</td></tr></tbody></table>"),
      ("where", "L'onglet Mage, " + ui("Options de ravitaillement") + "."),
      ("default", "Ravitaillement de raid : désactivé (part de 2 piles chacun). Cadeau : désactivé (2 piles pour un pourboire à partir de 1 po). Avertissement de déconnexion : activé."))

entry("mage-findme", "Me trouver",
      "Dit à votre groupe où vous vous tenez.",
      ("when", "Vous cliquez sur " + ui("Me trouver") + " sur la barre de portails ou tapez <code>/magebff find</code>."),
      ("does", "Place une marque de raid au-dessus de votre tête et dit votre zone et votre sous-zone dans le chat de groupe, avec un repère de carte quand le client les gère et des coordonnées sinon."),
      ("where", "Options du mage, section " + ui("Me trouver et minuteur de portail") + " : " + ui("Marque") + ", " + ui("Ajouter un repère de carte à la ligne") + ", " + ui("Donner ma position au message d'invitation avec {where}") + "."),
      ("default", "Repère de carte : activé. Position dans le chuchotement d'invitation : désactivé."),
      ("limits", "Jamais automatique. Vous devez être dans un groupe, et en raid seul le chef ou un assistant peut poser une marque. Le repère de carte n'est <a href=\"#wip\">pas encore essayé en jeu</a>."))

entry("mage-guide", "Le guide du mage et ce qu'il faut apprendre ensuite",
      "Une référence des rangs d'invocation pour WoW Forever, et un rappel quand un nouveau sort est disponible.",
      ("does", "<p>L'onglet " + ui("Guide du mage") + " liste chaque rang de " + ui("Eau invoquée") + " et de " + ui("Nourriture invoquée") + " avec le niveau auquel vous l'apprenez et le niveau qu'il faut à un client pour l'utiliser, les " + ui("Gemmes de mana") + ", et des choses facultatives " + ui("À collectionner") + " avec la provenance de chacune. Les lignes vertes, vous les avez ; les lignes grises ne sont pas encore à votre niveau. Un clic sur une ligne donne son lien Wowhead à copier.</p>"
               "<p>" + ui("À apprendre ensuite") + " dans l'onglet Mage dit ce qui vient ensuite, par exemple « Portail : Darnassus dans 3 niveaux ». À chaque niveau gagné, l'addon affiche ce que votre maître peut maintenant vous apprendre.</p>"),
      ("where", "Options du mage : " + ui("Me dire ce que le maître propose à chaque niveau") + "."),
      ("limits", "Un addon ne peut pas ouvrir une page web : les liens sont donc donnés sous forme de texte à copier."))

# ------------------------------------------------------------------------------------------------ Enchanting
section("enchanting", "Enchantement", "BFF_Enchanting", "t-ench",
        "Les commandes d'enchantement comparées à votre propre livre de recettes. Actif pour un personnage qui connaît l'Enchantement.")

entry("ench-book", "La lecture de votre livre d'Enchantement",
      "Apprend quels enchantements vous pouvez lancer d'après votre propre fenêtre de métier.",
      ("when", "Vous ouvrez votre livre d'Enchantement. Une recette que vous apprenez chez le maître ou par une formule est ajoutée aussitôt, livre ouvert ou non."),
      ("does", "Enregistre vos recettes par personnage, avec leurs composants, pour que les demandes soient reconnues livre fermé. Les recettes sont ajoutées et actualisées, jamais retirées. L'addon affiche combien il en a lu, par exemple « BFF a lu 42 enchantements dans votre livre d'Enchantement. » Les bâtonnets, les baguettes et les huiles sont laissés de côté : seuls les enchantements posés sur un objet sont un service."),
      ("where", "Ouvrez le livre une fois. Jusque-là, l'onglet Enchantement affiche « Ouvrez une fois votre livre d'Enchantement pour que BFF puisse lire vos recettes. »"),
      ("limits", "Ce que vous pouvez lancer vient toujours de votre propre livre. L'addon embarque une liste des noms d'enchantements classiques uniquement pour pouvoir nommer un enchantement que vous n'avez pas appris quand quelqu'un le demande."))

entry("ench-matching", "Faire correspondre une demande à un enchantement",
      "Lit une demande en emplacement, effet, palier et valeur, et trouve la recette qui convient.",
      ("does", "<p>Un nom de recette comme « Enchantement de bracelets (Force supérieure) » et une demande comme « +7 force brassards » sont lus de la même façon : ils peuvent donc être comparés quelle que soit la formulation. La reconnaissance gère les formes courtes des paliers (« gr str », « sup striking »), les enchantements connus par leur propre nom (« WTB crusader »), les enchantements donnés en lien, et un nombre qui est de l'argent plutôt qu'une caractéristique. En anglais et en français.</p>"
               "<p>Quand rien ne correspond exactement, la recette la plus proche est proposée comme supposition et marquée d'un « ? » jusqu'à ce que vous la preniez ou qu'ils disent oui (voir <a href=\"#desk-guess\">quand il n'y a qu'une supposition</a>). Une demande d'enchantement qui n'en nomme aucun en particulier est listée comme « n'a pas dit lequel » et la question est posée au client.</p>"
               "<p>La liste des enchantements est celle de WoW Forever, 179 en tout, avec les colliers, les objets de main gauche et les enchantements que le jeu classique n'a pas. Un mot mal orthographié (« agilte », « forse ») reste compris, et les formes courtes des rangs aussi (« inf », « lsr », « gr », « sup », « maj »). Une pièce que personne ne peut enchanter (un anneau, un casque) ne correspond jamais au même enchantement sur une autre pièce, et un enchantement nommé que vous n'avez pas (Bottes - Vitesse quand vous ne connaissez que Vitesse mineure) n'invite personne. Quand ils donnent la pièce et la caractéristique sans la puissance (« stam on boots »), c'est une commande pour le plus fort que vous avez, et l'invitation contient son lien. Une caractéristique pour deux pièces (« stam to chest and boots »), ce sont deux commandes.</p>"
               "<p>Un chuchotement n'a pas besoin d'un mot comme « enchant » : un court qui nomme une pièce, une caractéristique et sa puissance (« superior stam chest », « +8 endu torse ») est une commande, et un plus long qui en demande plusieurs aussi (« can i get superior stam for chest, advanced mining for gloves? ive got the mats »). La salutation, l'endroit où la personne se trouve, ses composants et le pourboire ne comptent pas dans la longueur : « yo fiery, im at if » est une commande. Le bavardage n'en est pas une : « nice fiery on that axe ».</p>"
               "<p>D'autres mots pour la même chose sont connus : dex pour l'agilité, back pour la cape, wrist pour les brassards, hands pour les gants, feet pour les bottes. « Back » ne compte qu'à côté d'une caractéristique ou d'un enchantement : « im back » et « port back to sw » restent ce qu'ils sont.</p>"
               "<p>Le nom que le jeu donne à un enchantement suffit dans un chuchotement, sans la pièce et même avec une faute de frappe : « hey, can you do supewrior impact? » est Impact excellent, qui n'existe que pour les armes à deux mains. Quand plusieurs pièces peuvent l'avoir (« greater strength ») et que vous l'avez pour certaines, la pièce est demandée au client, et « bracers pls » suffit alors comme réponse.</p>"),
      ("ex", chat("[Commerce] Otto : <code>cherche enchanteur +7 force brassards</code>") + "<p>Associé à Enchantement de bracelets (Force supérieure), s'il est dans votre livre.</p>"),
      ("limits", "Les lignes qui vendent ou recrutent, et les lignes qui parlent d'acheter une formule, des composants ou un bâtonnet, ou de désenchantement, ne sont pas lues comme des demandes d'enchantement."))

entry("ench-orders", "Les commandes d'enchantement",
      "Suit les enchantements que chaque client attend.",
      ("when", "Un client avec une commande d'enchantement est prêt."),
      ("does", "<p>L'étape suivante est d'ouvrir un échange, parce que le client doit poser l'objet dans la fenêtre d'échange. Quand l'échange s'ouvre, l'addon affiche une ligne qui dit quoi lancer. Vous lancez l'enchantement vous-même. Quand l'échange se termine, les enchantements lancés pendant celui-ci sont marqués comme faits, et un sort différent de celui du ticket clôt quand même une ligne d'enchantement ouverte, sous son vrai nom.</p>"
               "<p>L'onglet Enchantement liste les " + ui("Commandes d'enchantement en cours") + " de tous les clients. Dans la fenêtre de discussion d'un client, " + ui("+ Enchant.") + " ouvre une liste, avec recherche, des enchantements que vous connaissez ; un clic en ajoute un à sa commande, et la liste reste ouverte pour en ajouter plusieurs.</p>"),
      ("where", "L'onglet " + ui("Enchantement") + ", vue " + ui("Commandes et livre") + "."),
      ("limits", "L'enchantement lui-même n'est jamais lancé pour vous."))

entry("ench-mats", "Le calcul des composants et « Demander les compos »",
      "Calcule ce qu'il faut pour une commande, ce que le client a remis, et ce qui manque encore.",
      ("when", "Un client apporte ses propres composants pour un enchantement."),
      ("does", "Compte ce qu'il faut pour la commande, ce qui a été reçu dans les échanges terminés et ce qui se trouve dans la fenêtre d'échange en ce moment. Survolez une ligne de commande pour voir le nécessaire, le reçu, le manquant et le coût. Le bouton de demande de composants envoie une ligne qui ne nomme que les composants encore manquants : dans le chat de groupe quand le client est dans votre groupe, sinon en chuchotement. L'invitation lui dit aussi comment la demander : <code>chuchote \"liste compos\" pour la liste des compos</code>. Quand il le fait (ou demande « quels compos ? » à sa façon), l'addon lui envoie la liste en liens d'objets."),
      ("where", "La fenêtre Textes : " + ui("Ajouté à l'invitation quand il apporte les compos ; l'addon y répond avec la liste (décochez pour n'avoir ni l'un ni l'autre)") + "."),
      ("ex", chat("<span class=\"c-me\">[Groupe] Vous : <code>&hellip; 2x[Grand éclat brillant] 1x[Orbe de piété]</code></span>",
                  "<span class=\"c-note\">Seul ce qui manque encore est nommé.</span>")),
      ("limits", "Seul ce qu'utilisent les enchantements ouverts du client est compté comme composants ; les autres composants sont <a href=\"#prof-trade\">cherchés dans vos recettes</a>, et tout ce qu'il remet d'autre est traité comme un paiement en nature. La ligne sur « liste compos » est omise quand il a dit avoir les composants, quand il ne manque rien, ou quand l'invitation ne tiendrait plus en un seul message. Un deuxième jeu complet pour un enchantement commandé (tous ses composants, encore une fois) remet cet enchantement sur la commande, jusqu'à trois de plus, et une ligne dans votre chat le dit : retirez-le dans sa fenêtre si c'était un pourboire. Pour un enchantement d'un seul composant, seul un multiple exact compte. Les commandes des Métiers font les mêmes calculs : voir <a href=\"#prof-mats\">leurs composants</a>."))

entry("ench-partial", "Les réponses partielles",
      "Dit quelle partie d'une demande vous pouvez faire quand vous ne pouvez pas tout faire.",
      ("when", "Un client demande plusieurs enchantements et seuls certains sont dans votre livre."),
      ("does", "L'unique chuchotement nomme les deux : ce que vous pouvez faire et ce que vous ne pouvez pas."),
      ("ex", chat("<span class=\"c-me\">À Otto : <code>salut Otto, je peux faire brassards +7 force, pas cape +5 résistance - je t'invite, vos compos, pourboire bienvenu</code></span>",
                  "<span class=\"c-note\">Modèle : <code>salut {name}, {partial} - je t'invite, {price}</code></span>")),
      ("where", "La fenêtre Textes : " + ui("Invitation quand seule une partie de la demande est possible") + "."))

entry("ench-prices", "Comment les enchantements sont tarifés",
      "Fixe une règle générale pour les enchantements et, là où vous le voulez, un tarif ou un prix par enchantement.",
      ("does", "<p>" + ui("Comment je vends mes enchantements") + " vaut " + ui("Leurs compos, pourboire seul") + ", " + ui("Leurs compos + mon tarif") + " ou " + ui("Mes compos + mon tarif") + ". Chaque enchantement peut avoir son propre tarif (quand le client apporte les composants) et son propre prix complet (quand vous utilisez les vôtres) ; vide veut dire la règle générale.</p>"
               "<p>Pour vos propres composants, l'addon a besoin du prix des composants. Si l'addon Auctionator est chargé, les prix viennent de son dernier scan et vous ne tapez un prix que pour ce qu'il ne connaît pas. Sinon, vous tapez ce que chaque composant vous coûte. Les composants que vous avez fournis sont inscrits comme un coût dans les Recettes.</p>"),
      ("ex", "Avec " + ui("Donner les deux prix : leurs compos, ou les miens") + " activé et le coût connu, un client qui n'a pas dit qui apporte les composants lit : <code>vos compos, pourboire bienvenu. mes compos : 4po 50pa</code>."),
      ("where", "L'onglet Enchantement : la règle et les champs par enchantement dans " + ui("Commandes et livre") + " ; " + ui("Prix des composants") + ", " + ui("Mon tarif en plus de mes compos :") + " et les interrupteurs dans " + ui("Prix et options") + "."),
      ("default", "Les enchantements commencent sur les composants du client. Donner les deux prix : désactivé."))

entry("ench-stars", "Enchantements étoilés, décochés et lançables",
      "Marque quels enchantements vous mettez en avant, lesquels vous ne vendez pas, et lesquels vous pouvez lancer tout de suite.",
      ("does", "<p>Chaque ligne de " + ui("Mes enchantements") + " a une étoile, une case à cocher, le nombre de fois où vous pouvez le lancer avec le contenu de vos sacs, ses composants, combien de fois vous l'avez lancé pour un client et combien de fois il a été demandé. Un clic sur une ligne met le lien de l'enchantement dans la ligne de chat.</p><ul>"
               "<li><strong>Étoile.</strong> Les enchantements étoilés sont nommés, sous forme de liens, partout où le texte de votre annonce contient <code>{featured}</code>.</li>"
               "<li><strong>Décocher.</strong> Un enchantement que vous connaissez mais ne voulez pas vendre. Ses demandes sont traitées comme celles d'un enchantement que vous ne pouvez pas faire.</li></ul>"
               "<p>L'onglet liste aussi " + ui("Demandés, pas dans votre livre :") + " pour que vous voyiez quoi apprendre.</p>"),
      ("where", "L'onglet Enchantement. Cherchez dans la liste comme le ferait un client : <code>4% speed</code>, <code>crus</code>, <code>15 agi</code>. Options : " + ui("N'annoncer que ce que je peux lancer maintenant") + " et " + ui("N'inviter automatiquement que pour les enchantements étoilés") + "."),
      ("default", "Les deux options désactivées."))

entry("ench-booklink", "Votre livre d'Enchantement en lien dans l'annonce",
      "Permet aux clients de cliquer sur un lien de votre annonce pour parcourir tous les enchantements que vous connaissez.",
      ("when", "Une annonce qui inclut l'enchantement est construite."),
      ("does", "L'annonce affiche [Enchantement] en lien cliquable à la place du mot « enchantements ». Le lien est celui enregistré la dernière fois que votre livre était ouvert. <code>{book}</code> place ce même lien n'importe où dans un texte. Le bouton du livre dans l'onglet Enchantement met le lien dans la ligne de chat que vous êtes en train d'écrire."),
      ("ex", chat("<span class=\"c-me\">[Commerce] Vous : <code>Vends [Enchantement] (vos compos, pourboire bienvenu) ! /w moi ce qu'il vous faut</code></span>")),
      ("where", "Onglet Enchantement &gt; " + ui("Prix et options") + " &gt; " + ui("Lier mon livre d'Enchantement dans mon annonce") + "."),
      ("default", "Activé."),
      ("limits", "Ouvrez votre livre une fois pour que le lien soit enregistré ; sans lien enregistré, l'annonce utilise le mot simple."))

entry("ench-browse", "Parcourir vos enchantements par chuchotement (!ench)",
      "Permet aux clients de chercher ce que vous vendez par un chuchotement, sans rien commander.",
      ("when", "Quelqu'un vous chuchote une ligne qui commence par <code>!</code>, comme <code>!ench</code> ou <code>!bottes</code>."),
      ("does", "<p><code>!ench</code> envoie un seul menu avec les pièces disponibles. <code>!aide</code> donne un exemple tiré de votre livre et explique comment commander.</p>"
               "<ul><li><code>!plastron</code> ou <code>!bottes</code> regroupe les enchantements par caractéristique.</li>"
               "<li><code>!plastron intel</code> donne les rangs disponibles. <code>!agi</code> cherche l'agilité sur toutes les pièces.</li>"
               "<li><code>!plastron intel 8</code> affiche la recette et les liens des composants disponibles. Tapez <code>!ajouter</code> pour la mettre au panier ou <code>!panier</code> pour voir vos choix. <code>!compos plastron intel 8</code> affiche les composants pour une fois.</li>"
               "<li><code>!populaire</code> affiche jusqu'à cinq favoris. Pour la suite d'une longue liste, envoyez la commande indiquée, par exemple <code>!arme p2</code>.</li></ul>"
               "<p>Seuls les enchantements connus et en vente figurent dans les réponses. Le réglage " + ui("N'annoncer que ce que je peux lancer maintenant") + " s'applique aussi au livre. La recherche ne déclenche ni commande ni invitation et ne compte pas dans le panneau Marché. Votre offre et <code>{book}</code> indiquent <code>!ench</code> si la place le permet. Quand vous partagez tout votre livre depuis une discussion ou avec " + ui("BFF : envoyer mon livre") + ", <code>Chuchotez !ench</code> vient en premier ; un lien de livre très long suit sur sa propre ligne.</p>"),
      ("where", "Onglet Enchantement &gt; " + ui("Prix et options") + " &gt; " + ui("Parcourir mes enchants avec !ench") + ". En dessous, " + ui("Tester les réponses privées") + " et " + ui("Toutes les pièces") + " affichent les réponses dans votre propre discussion, et " + ui("Mon livre") + " ouvre votre livre dans Shopper's BFF ; <code>/bff enchtest</code> et <code>/bff test !plastron</code> font de même. Rien n'est envoyé."),
      ("ex", 'Utilisez le <a href="ench.html#builder">simulateur d’enchantements</a> pour voir les commandes et le total des composants.'),
      ("default", "Activé."),
      ("limits", "La boutique doit être ouverte, les enchantements en vente, les chuchotements écoutés et les réponses automatiques activées. Aucune réponse si vous êtes absent ou si le client est bloqué. Une recherche par seconde et par client, cinq secondes entre deux recherches identiques et 12 messages en 10 secondes au total."))

entry("ench-cart", "Un panier d'enchantements par client",
      "Les clients peuvent garder leurs choix pendant la recherche et demander une seule invitation quand ils sont prêts.",
      ("when", "Le client chuchote une commande du panier quand " + ui("Parcourir mes enchants avec !ench") + " est activé."),
      ("does", "<p>Utilisez <code>!ajouter &lt;enchant&gt; &lt;quantité&gt;</code> avec le nom exact indiqué. Dans <code>!ajouter plastron 8 intel 2</code>, le bonus est de +8 intelligence et la quantité est de deux. Après une recette précise, <code>!ajouter</code> suffit pour en garder une. <a href=\"ench.html\">Guide des commandes et panier interactif</a>.</p>"
               "<ul><li><code>!panier</code> affiche les enchantements et les quantités. <code>!compos</code> additionne tous les composants.</li>"
               "<li><code>!retirer arme flamboyante 1</code> retire un exemplaire. <code>!vider</code> vide le panier.</li>"
               "<li><code>!commander</code> regroupe le panier en une commande au comptoir et respecte vos réglages d'invitation. Modifier le panier ne déclenche aucune invitation.</li></ul>"
               "<p>Avec Shopper's BFF 0.3.0, " + ui("Ajouter") + " laisse le livre ouvert. " + ui("Voir panier") + " permet de modifier les quantités et de voir tous les composants, ceux à fournir et ceux en sac. " + ui("Passer commande") + " envoie le même chuchotement. La liste de courses complète reste disponible avec <code>/shopper</code> après la commande.</p>"),
      ("where", "Le client peut tout faire par chuchotement sans installer d'addon. Le livre de Shopper's BFF utilise le même panier."),
      ("limits", "Le panier contient jusqu'à 12 enchantements. Le vendeur le garde pendant 30 minutes après la dernière action. Si les prix changent ou si le vendeur manque de composants, le client peut modifier son panier avant de commander."))

entry("ench-shopping", "La liste de courses",
      "Calcule quoi acheter pour les enchantements pour lesquels vous voulez des composants.",
      ("does", "Sous " + ui("Enchantements pour lesquels je veux des compos") + ", vous fixez combien de lancers de chaque enchantement vous voulez. Le côté droit liste ce que cela vous fait acheter : nécessaire, dans les sacs, à acheter, et le coût quand les prix sont connus. " + ui("Tout chercher à l'hôtel des ventes") + " cherche les composants : par Auctionator quand il est chargé, sinon le premier nom va dans le champ de recherche. " + ui("Lancer sur mon équipement") + " affiche un bouton pour cet enchantement au milieu de l'écran : cliquez dessus, puis sur l'objet sur votre personnage ou dans vos sacs."),
      ("where", "L'onglet Enchantement, vue liste de courses."),
      ("limits", "L'hôtel des ventes doit être ouvert pour chercher."))

# ------------------------------------------------------------------------------------------------ Professions
section("professions", "Métiers", "BFF_Professions", "t-prof",
        "Un seul moteur pour tous les métiers d'artisanat sauf l'Enchantement, qui a son propre module.")

entry("prof-engine", "La lecture de vos fenêtres de métier",
      "Apprend vos recettes d'après la fenêtre de métier que vous ouvrez, quelle qu'elle soit.",
      ("when", "Vous ouvrez l'une de vos propres fenêtres de métier. Une recette que vous apprenez est ajoutée aussitôt."),
      ("does", "<p>Enregistre les recettes par personnage et par métier, avec les composants et ce que chacune fabrique. Les noms des recettes viennent de votre propre livre, parce que les noms de WoW Forever peuvent différer des anciens. Les demandes sont reconnues dans cet ordre de confiance : un lien de chat (exact), puis les noms et descriptions de vos recettes lues, puis les surnoms intégrés. Les mots des joueurs pour un type de pièce comptent aussi (plastron pour une cuirasse, gants pour des gantelets), donc « devilsaur legs and gloves » fait deux commandes. Un artisan qui fait sa publicité (« can craft Arcanite Reaper », « LFW ») n'est jamais lu comme une demande.</p>"
               "<p>Des lots de surnoms sont fournis pour l'Alchimie, la Forge, la Cuisine, l'Ingénierie, le Travail du cuir et la Couture. Chaque métier que vous avez devient un service à part, avec un interrupteur et un prix.</p>"),
      ("where", "Ouvrez la fenêtre une fois. Jusque-là, l'onglet affiche « Ouvrez une fois une fenêtre de métier pour que BFF puisse lire vos recettes. »"),
      ("limits", "Une fenêtre de métier qui n'est pas la vôtre (un lien, celle de la guilde, celle d'un PNJ) n'est pas lue."))

entry("prof-selling", "Trois façons de vendre",
      "Vend une fabrication sur les composants du client, sur les vôtres, ou comme objets finis sortis de vos sacs.",
      ("does", "<p>Pour chaque métier, vous choisissez " + ui("Leurs compos, pourboire seul") + ", " + ui("Leurs compos + mon tarif") + " ou " + ui("De mon étal, un prix pièce") + ". Chaque recette peut être réglée à part : auto (la règle du métier), les leurs, les miens ou stock, avec un tarif par pièce ou un prix complet par pièce. Avec vos composants et sans prix tapé, le prix est le coût des composants plus le tarif du métier.</p>"
               "<p>L'étagère de stock liste chaque objet fini à vous dans les sacs, avec sa quantité et son prix. Décochez une recette que vous connaissez mais ne voulez pas vendre ; ses demandes sont alors traitées comme celles d'une recette que vous ne pouvez pas faire.</p>"),
      ("where", "L'onglet " + ui("Métiers") + ". Cliquez sur une recette pour fixer le prix des composants, la fabriquer ou prendre une commande."),
      ("limits", "Ce que dit le client sur qui apporte les composants l'emporte sur le réglage de la recette, qui l'emporte sur la règle du métier."))

entry("prof-orders", "Les commandes et la file de fabrication",
      "Une seule liste de tout ce qu'il vous reste à fabriquer ou à remettre.",
      ("does", "<p>" + ui("Commandes et file de fabrication") + " réunit les commandes ouvertes de chaque client et vos commandes en lot : pour qui c'est, combien de pièces restent à remettre, combien de fabrications restent à faire, et ce qui manque dans vos sacs (« À acheter pour la file : &hellip; »). L'étape suivante d'un ticket est de remettre ce qui est fabriqué ou en stock, sinon de fabriquer, sinon, pour une commande sur les composants du client, d'ouvrir un échange pour qu'il puisse y poser les composants.</p>"
               "<p>" + ui("Meilleur profit d'abord") + " trie les recettes par le prix de vente d'une fabrication moins le coût de ses composants, avec les prix d'Auctionator ou ceux que vous avez tapés.</p>"),
      ("limits", "Le jeu ne fabrique que depuis la fenêtre de métier ouverte et seulement sur un clic : " + ui("Fabriquer") + " demande donc que cette fenêtre soit ouverte sur le bon métier. La fabrication ne démarre pas en combat, pendant un temps de recharge ou sans composants."))

entry("prof-mats", "Ses composants : la liste, « Demander les compos » et sa liste de courses",
      "Dit au client exactement quoi apporter, en liens d'objets, comme pour les enchantements.",
      ("when", "Un client commande une fabrication sur ses propres composants."),
      ("does", "<p>Compte ce qu'il faut encore à la commande (ce qui reste à fabriquer, fois les composants de la recette), ce qu'il a remis dans les échanges terminés et ce qui se trouve dans la fenêtre d'échange en ce moment. Une fabrication pour lui consomme ce qu'elle demande. Dans la liste " + ui("Commandes et file de fabrication") + ", une commande sur ses composants à laquelle il manque encore quelque chose affiche " + ui("Demander les compos") + " à la place de " + ui("Fabriquer") + " : une ligne qui ne nomme que ce qui manque, dans le chat de groupe quand il est dans votre groupe, sinon en chuchotement. S'il utilise Shopper's BFF, la même liste y arrive comme liste de courses.</p>"
               "<p>Dans les chuchotements et les lignes de groupe, ce qu'il a commandé est le lien de la recette, pour qu'il clique dessus et voie ce qu'elle demande. L'invitation dit comment obtenir la liste, et « liste compos » y répond, comme pour les <a href=\"#ench-mats\">enchantements</a>.</p>"),
      ("ex", chat("<span class=\"c-me\">[Groupe] Vous : <code>compos à apporter : 60x[Gromsang] 20x[Huile d'écailles de pierre] 2x[Lotus noir] 2x[Fiole de cristal]</code></span>",
                  "<span class=\"c-note\">Quand une partie est arrivée : <code>il manque encore : &hellip;</code></span>")),
      ("limits", "Seul ce qu'utilisent ses commandes ouvertes sur ses composants est compté ; tout ce qu'il remet d'autre est traité comme un paiement en nature, sauf les jeux complets en plus : les composants pour plus de fabrications que commandé (cinq potions commandées, les composants pour dix) augmentent la quantité de la commande, jusqu'à vingt fabrications de plus, et une ligne dans votre chat le dit. Pour une recette d'un seul composant, seul un multiple exact compte. Les recettes doivent avoir été lues une fois depuis votre fenêtre de métier, avec leurs composants."))

entry("prof-closest", "Pas dans votre livre : le plus proche que vous ayez",
      "Propose la recette la plus proche que vous connaissez quand il en demande une que vous n'avez pas.",
      ("when", "Un client demande une recette d'un de vos métiers que vous n'avez pas."),
      ("does", "Le seul chuchotement « désolé, je ne peux pas » nomme la plus proche que vous ayez : une recette du même métier avec les mêmes mots qui comptent, le même genre d'objet d'abord, puis la force la plus proche de la sienne. S'il répond oui, elle devient sa commande."),
      ("ex", chat("<span class=\"c-me\">À Otto : <code>désolé Otto, je n'ai pas potion de soins supérieure - le plus proche que j'ai : [Potion de soins majeure], ça te va ?</code></span>",
                  "<span class=\"c-note\">Modèle : " + ui("Quand on me chuchote un enchantement ou une fabrication que je n'ai pas, et que j'en ai un proche (un oui de leur part en fait leur commande)") + " dans la fenêtre des textes.</span>")),
      ("limits", "Seule une recette avec les mêmes mots dans son nom est proposée : un autre flacon n'est pas « proche » de celui qu'il a demandé."))

entry("prof-trade", "Des composants pour ce qui n'est pas commandé",
      "Trouve ce qu'un client veut d'après les composants qu'il remet, pour les enchantements et les fabrications.",
      ("when", "Un échange avec un membre de votre groupe se termine et il a donné des composants que rien dans sa commande n'utilise."),
      ("does", "<p>L'addon cherche les recettes que vous connaissez et qui demandent exactement ces composants :</p><ul>"
               "<li>une seule recette : elle est ajoutée à sa commande, composants comptés. Une recette d'un seul composant est ajoutée comme supposition, car ce pourrait être un pourboire : cliquez sur la coche pour l'accepter ou sur la croix pour l'écarter ;</li>"
               "<li>plusieurs recettes : on lui demande laquelle, par exemple <code>j'ai bien 2x[Poussière d'illusion] - c'est pour ... ou ... ?</code> ;</li>"
               "<li>aucune : on lui demande <code>j'ai bien 3x[Grand éclat brillant] - c'est pour quoi ?</code>. Les composants lui sont gardés, et sa réponse les utilise.</li></ul>"),
      ("where", "La fenêtre Textes contient les deux questions ; décochez-en une et elle n'est pas posée."),
      ("limits", "Les composants donnés dans l'échange même où vous l'avez servi sont un pourboire, et personne n'est interrogé. Seules les recettes que l'addon a lues dans vos propres livres sont regardées."))

entry("prof-cooldowns", "Le suivi des temps de recharge",
      "Se souvient des fabrications à temps de recharge de chaque personnage du compte.",
      ("when", "Vous fabriquez quelque chose qui a un temps de recharge, comme une transmutation."),
      ("does", "Commence à le suivre. L'onglet Métiers liste chaque temps de recharge suivi, ce personnage en premier et le plus proche en premier. Quand l'un d'eux se termine, une ligne apparaît dans votre propre fenêtre de chat, une fois."),
      ("where", "Onglet Métiers &gt; " + ui("Avis de recharge") + "."),
      ("default", "Activé."),
      ("limits", "L'avis est local : rien n'est dit à personne d'autre."))

entry("prof-batch", "Les commandes en lot avec un acompte",
      "Prend une commande plus importante, à retirer plus tard.",
      ("does", "Pour une recette sélectionnée, vous remplissez " + ui("Commande pour :") + ", " + ui("Qté") + ", " + ui("Acompte") + " et " + ui("Dû (h)") + ", puis cliquez sur " + ui("Ajouter") + ". La commande rejoint la file de fabrication. Ce qui reste à payer au retrait est le prix du lot moins l'acompte. Ce que vous remettez dans les échanges suivants est déduit de la commande."),
      ("ex", chat("<span class=\"c-me\">À Anna : <code>salut Anna, ta commande (&hellip;) est prête à récupérer</code></span>",
                  "<span class=\"c-note\">Envoyé de lui-même seulement si vous avez coché ce message.</span>")),
      ("where", "Le chuchotement de retrait est " + ui("When a batch order (deposit, due time) is ready for pickup") + " dans la fenêtre Textes."),
      ("default", "Chuchotement de retrait : désactivé."))

entry("prof-alts", "Les recettes de vos autres personnages",
      "Sait ce que vos autres personnages peuvent fabriquer.",
      ("does", "Chaque personnage publie un petit catalogue de ses recettes pour le compte. Avec l'option activée, les demandes pour des choses que seul un autre de vos personnages fabrique sont aussi affichées, avec le nom de ce personnage."),
      ("ex", chat("<span class=\"c-me\">À Otto : <code>salut Otto, c'est mon autre perso qui fait &hellip;, une minute je change</code></span>",
                  "<span class=\"c-note\">Facultatif, et seulement à quelqu'un qui vous a écrit, jamais à un inconnu du chat public.</span>")),
      ("where", "Onglet Métiers &gt; " + ui("Répondre pour mes autres personnages") + ". Le chuchotement est " + ui("When they ask for something only one of my other characters makes") + " dans la fenêtre Textes."),
      ("default", "Chuchotement : désactivé."))

# ------------------------------------------------------------------------------------------------ Settings
section("settings", "Réglages et données", "BFF", "t-core",
        "La configuration de l'addon, ce qu'il peut faire seul, et ce qu'il enregistre.")

entry("set-setup", "La première configuration",
      "Trois écrans qui rendent une nouvelle installation fonctionnelle.",
      ("when", "La première fois que vous vous connectez avec l'addon, ou quand vous la relancez."),
      ("does", "<ol><li>Ce que vous vendez.</li><li>Vos prix.</li><li>Ce que l'addon peut faire de lui-même, et si vous travaillez depuis les conversations ou depuis le Comptoir.</li></ol><p>Chaque réponse s'applique aussitôt et peut être changée plus tard dans les Réglages.</p>"),
      ("where", "<code>/bff setup</code>, ou Réglages &gt; Général &gt; " + ui("Répondre à nouveau aux premières questions") + "."),
      ("limits", "Si aucun module n'est actif pour le personnage, la configuration le dit : installez ou activez un module, ou connectez-vous avec un personnage qui peut vendre quelque chose."))

entry("set-automation", "Les niveaux d'automatisation",
      "Un seul choix qui fixe ce que l'addon fait sans vous.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">1. Seulement afficher</th><td>Les demandes apparaissent sur le Comptoir. Rien n'est chuchoté et personne n'est invité tant que vous ne cliquez pas.</td></tr>"
               "<tr><th scope=\"row\">2. Répondre et inviter pour moi</th><td>Les clients sont invités et reçoivent le prix. Vous appuyez sur une touche pour les servir.</td></tr>"
               "<tr><th scope=\"row\">3. Remplir aussi les échanges</th><td>Comme ci-dessus, et leur eau, leur nourriture ou leurs marchandises sont placées dans la fenêtre d'échange.</td></tr></tbody></table>"
               "<p>Une boutique fermée, ou un personnage marqué absent, se comporte comme au niveau 1 quel que soit votre choix.</p>"),
      ("where", "Réglages &gt; Automatisation, sous " + ui("Ce que BFF peut faire tout seul") + "."),
      ("default", "Niveau 2."),
      ("limits", "À tous les niveaux, lancer un sort, ouvrir un échange et retirer un joueur demandent votre appui de touche ou votre clic. Une lecture faible d'un message ne déclenche jamais d'invitation ni de chuchotement."))

entry("set-sections", "L'onglet Réglages",
      "De courtes sections au lieu d'une longue page, avec un champ de recherche.",
      ("does", "<p>Dix sections : Général, Ce que je vends, Écoute, Annonce, Automatisation, File d'attente, Apparence, Données, Préréglages, Langue. Chacune montre les quelques options que la plupart des gens changent et replie le reste sous " + ui("Plus d'options") + ". Chaque option est une phrase simple avec un exemple dans son infobulle. Les changements s'appliquent aussitôt. Chaque section a un bouton " + ui("Valeurs par défaut") + " qui ne réinitialise que cette section.</p>"
               "<p>" + ui("Chercher une option") + " trouve une option par un mot de sa phrase ou de son exemple et y va directement.</p>"),
      ("ex", "Tapez <code>son</code> dans le champ de recherche et appuyez sur Entrée pour aller à " + ui("Son à chaque nouvelle demande") + "."),
      ("where", "L'onglet " + ui("Réglages") + ", ou <code>/bff settings</code>. <code>/bff settings look</code> ouvre directement une section d'après le début de son nom."))

entry("set-look", "L'apparence",
      "Couleur, taille et comportement des fenêtres de l'addon.",
      ("does", "Utilise le cadre de fenêtre, les onglets, les boutons et les polices du jeu."),
      ("where", "Réglages &gt; Apparence : " + ui("Couleur d'accent") + ", " + ui("Taille de la fenêtre") + ", " + ui("Opacité de la fenêtre") + ", " + ui("Verrouiller la fenêtre à sa place") + ", " + ui("Remettre la fenêtre au milieu, à sa taille habituelle") + " (aussi <code>/bff reset</code>). Réglages &gt; Général : " + ui("Cacher la fenêtre pendant que je suis en combat") + "."),
      ("default", "Accent or, taille 100 %, entièrement opaque, non verrouillée. Pas cachée en combat."))

entry("set-stations", "Les préréglages",
      "Des configurations enregistrées entre lesquelles vous passez en un clic.",
      ("does", "Un préréglage est une copie enregistrée de votre configuration ; rien ne tourne tout seul. Il retient quels services sont activés, le niveau d'automatisation, où part l'annonce et si la barre s'affiche. Chaque préréglage se modifie sur place : son nom est un champ où vous tapez, chaque service a une icône sur laquelle cliquer pour l'activer ou le désactiver dans ce préréglage, et une liste règle son niveau d'automatisation. Celui qui est utilisé est marqué, et le modifier change votre configuration aussitôt. " + ui("Utiliser") + " passe à un préréglage, " + ui("Supprimer") + " le retire sans changer votre configuration actuelle. " + ui("Partager ma configuration") + ", en haut de la section, crée un texte avec toute votre configuration, qu'un ami importe dans Réglages &gt; Données : prix, messages, annonces, tous les interrupteurs et préréglages, et les réglages de chaque module. Les clients, les recettes et les conversations n'en font jamais partie, et l'ami a besoin de la version 0.4.3 ou plus."),
      ("ex", "« Stand de portails » active les portails et désactive tout le reste en un clic."),
      ("where", "Réglages &gt; Préréglages, ou la liste " + ui("Préréglage") + " du Comptoir. Pour en ajouter un : réglez vos services comme vous le voulez, cliquez sur " + ui("Enregistrer comme nouveau préréglage") + " ; sans nom, il porte celui de ce qui est activé, comme « Portails + Enchantements »."),
      ("default", "Une nouvelle installation commence avec " + ui("Stand de portails") + ", " + ui("Établi d'enchantement") + " et " + ui("Ravitaillement de raid") + ", chacun seulement si un module qui vend son service est installé."),
      ("limits", "Douze préréglages au plus. Ils sont communs au compte ; en utiliser un ne change que les interrupteurs du personnage actuel. Avant la 0.4.1, ils s'appelaient des postes."))

entry("set-share", "Partager une configuration avec un autre joueur",
      "Exporte vos prix, vos messages et vos interrupteurs en une ligne de texte.",
      ("does", "Cliquez sur " + ui("Exporter") + " et copiez le texte avec Ctrl+C. L'autre joueur le colle et clique sur " + ui("Importer") + ". L'addon indique ce qu'il a repris, par exemple « Repris : 3 prix, 5 messages, et les interrupteurs. »"),
      ("where", "Réglages &gt; Données &gt; " + ui("Partager ma configuration avec un autre joueur (export, import)") + "."),
      ("limits", "Les clients et les gains n'en font jamais partie. Lire un texte partagé n'exécute jamais de code : chaque champ est vérifié avant d'être repris, et un texte abîmé est refusé."))

entry("set-data", "Ce qui est enregistré, et comment le supprimer",
      "Tout ce que l'addon garde se trouve dans les fichiers de variables sauvegardées du jeu, sur votre ordinateur.",
      ("does", "<p>Réglages &gt; Données affiche le compte de ce qui est enregistré : clients, paiements, jours de totaux, conversations. Chaque sorte a son propre bouton de suppression, à cliquer deux fois pour confirmer :</p><table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\">Contacts sans achat</th><td>Ceux qui ont été invités ou vous ont chuchoté sans jamais acheter, payer ni recevoir de note.</td></tr>"
               "<tr><th scope=\"row\">Tous les clients</th><td>Toutes les fiches, notes, étiquettes et blocages. Les paiements restent dans Recettes.</td></tr>"
               "<tr><th scope=\"row\">Conversations</th><td>Toutes les conversations enregistrées. Les fiches et paiements restent.</td></tr>"
               "<tr><th scope=\"row\">Historique des paiements</th><td>Tous les paiements enregistrés et les totaux par jour. Les fiches restent, avec leurs totaux à zéro.</td></tr>"
               "<tr><th scope=\"row\">Tout</th><td>Réglages, prix, messages, clients et paiements : retour à une installation neuve. L'interface se recharge.</td></tr></tbody></table>"),
      ("limits", "L'addon fait le ménage à la connexion : au plus 1 500 fiches clients, 500 paiements, 120 jours de totaux et 40 conversations. Les contacts sans achat sont retirés après deux semaines."))

entry("set-scope", "Par personnage et par compte",
      "Dit quelles données appartiennent à un personnage et lesquelles sont communes.",
      ("does", "Ce que vous vendez, vos prix, vos recettes et votre stock appartiennent au personnage. Les clients, les joueurs bloqués et les gains sont communs à tous vos personnages. " + ui("Copier ce que vend un autre personnage et ses prix") + " démarre un deuxième personnage avec la configuration du premier, y compris les quantités de stock cibles et le niveau d'automatisation."),
      ("where", "Réglages &gt; Ce que je vends &gt; " + ui("Copier depuis") + "."))

entry("set-log", "Le journal des actions",
      "Une liste de ce que l'addon a fait, pour remonter à la source d'un problème.",
      ("does", "<p>Note les invitations, les chuchotements, les sorts et les échanges avec l'heure à la milliseconde, le plus récent en premier, avec un filtre par sorte. Par exemple « À Anna : portail pour Hurlevent, 20pa ». Une invitation dit combien de temps après le message elle est partie, et « Anna est déjà dans un groupe » est une ligne à part : le temps entre les deux montre combien la réponse a mis à revenir.</p><p>" + ui("Copier") + " met les lignes affichées dans une zone de texte, toutes sélectionnées : appuyez sur Ctrl+C pour les copier. Le jeu ne donne à un addon aucun accès au presse-papiers.</p>"),
      ("where", "<code>/bff log</code>, ou Réglages &gt; Général &gt; " + ui("Voir ce que l'addon a fait (invitations, chuchotements, échanges)") + ". Réglages &gt; Données &gt; " + ui("Garder les 100 dernières lignes du journal à la déconnexion") + "."),
      ("limits", "300 lignes par session."))

entry("set-language", "La langue",
      "Les fenêtres de l'addon sont en anglais ou en français.",
      ("does", "Les fenêtres suivent la langue du jeu. Vous pouvez choisir l'autre ; le changement s'applique après le rechargement de l'interface."),
      ("where", "Réglages &gt; Langue &gt; " + ui("Langue des fenêtres de l'addon") + ", puis " + ui("Recharger maintenant") + ". La langue dans laquelle les clients reçoivent les réponses est un <a href=\"#chats-language\">réglage séparé</a>."),
      ("default", ui("Suivre le jeu") + "."))

entry("set-commands", "Les commandes slash",
      "Toutes les commandes qu'ajoute l'addon.",
      ("does", "<table class=\"vals\"><tbody>"
               "<tr><th scope=\"row\"><code>/bff</code></th><td>Ouvrir ou fermer la fenêtre.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff open</code>, <code>/bff close</code></th><td>Ouvrir ou fermer la boutique. Aussi <code>on</code> et <code>off</code>.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff shop</code></th><td>Afficher ou masquer le bouton boutique ouverte/fermée.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff bar</code></th><td>Afficher ou masquer la barre à une touche.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff ad</code></th><td>Envoyer la prochaine annonce.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff texts</code></th><td>Ouvrir la fenêtre Textes. Aussi <code>messages</code>.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff test &lt;message&gt;</code></th><td>Montrer comment une ligne du chat est lue.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff settings [section]</code></th><td>Ouvrir les Réglages, éventuellement à une section. Aussi <code>options</code>.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff setup</code></th><td>De nouveau les premières questions.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff log</code></th><td>Ouvrir le journal des actions.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff news</code></th><td>Ce qui a changé dans cette version. S'ouvre aussi une fois après une mise à jour.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff reset</code></th><td>Remettre la fenêtre à sa taille et sa place par défaut.</td></tr>"
               "<tr><th scope=\"row\"><code>/bff help</code></th><td>Un court rappel des commandes.</td></tr>"
               "<tr><th scope=\"row\"><code>/magebff</code></th><td>Options du mage. <code>/magebff bar</code>, <code>/magebff find</code>, <code>/magebff restock</code>.</td></tr></tbody></table>"))

# ------------------------------------------------------------------------------------------------ page
CONCEPTS = [
    ("c-request", "Demande", "Une ligne du chat dans laquelle un joueur demande quelque chose que vous vendez. L'addon la lit et la liste sur le Comptoir. Rien n'est encore convenu."),
    ("c-customer", "Client, ticket", "Un joueur avec qui vous traitez. Tout ce qu'un client veut pendant une visite est regroupé en un seul <em>ticket</em>, de la première ligne du chat jusqu'à servi et payé. Un client a aussi une <em>fiche</em> qui est gardée d'une session à l'autre."),
    ("c-line", "Ligne", "Une chose que veut un client : un portail pour Hurlevent, deux piles d'eau, un enchantement. Un ticket a une ou plusieurs lignes."),
    ("c-stage", "Étape", "Où en est un ticket : en demande, en route, en attente, prêt, en cours, paiement, terminé. Voir <a href=\"#desk-stages\">Les étapes</a>."),
    ("c-queue", "File d'attente", "Les tickets que vous avez pris, dans l'ordre où ils seront servis."),
    ("c-desk", "Le Comptoir", "Le premier onglet de la fenêtre. Il montre la file et, en dessous, les demandes entendues dans le chat que vous n'avez pas encore prises."),
    ("c-shop", "Boutique ouverte, boutique fermée", "Ouverte : l'addon peut répondre et inviter pour vous. Fermée : il se contente de lister les demandes et reste silencieux."),
    ("c-next", "Action suivante", "La chose la plus utile à faire à cet instant : lancer un portail, invoquer, ouvrir un échange, retirer du groupe les clients servis. Une touche la fait."),
    ("c-module", "Module", "La suite compte quatre addons. <span class=\"tag t-core\">BFF</span> est le cœur : comptoir, file, discussions, clients, gains, annonces, réglages. <span class=\"tag t-mage\">BFF_Mage</span>, <span class=\"tag t-ench\">BFF_Enchanting</span> et <span class=\"tag t-prof\">BFF_Professions</span> ajoutent chacun les services d'une activité. Un module n'est actif que pour un personnage qui peut l'utiliser."),
]

# Captures en haut d'une section (fichier dans site/img/shots, titre, texte, alt). js/gallery.js les ouvre en grand.
PRE = "../"
SHOTS = {
    "chats": [("trade", "Une vraie vente", "La fenêtre de conversation du client à côté de la fenêtre d'échange, avec le prochain clic sur son bouton : Enchanter : Arme Arme flamboyante. Montré avec l'accord du client ; les noms des autres joueurs sont floutés.",
               "Capture d'écran en jeu : la fenêtre d'échange, la liste des enchantements d'arme à côté, et la fenêtre de conversation du client.")],
    "customers": [("customers", "Onglet Clients", "Une fiche par client : visites, sommes payées et pourboires, étiquettes, votre note et chaque paiement. Les noms sont floutés.", "Capture d'écran de l'onglet Clients"),
                  ("earnings", "Onglet Recettes", "L'analyse de l'activité : recettes, coûts et bénéfice sur la période, et un graphique des bénéfices et pertes jour par jour.", "Capture d'écran de l'analyse de l'activité dans l'onglet Recettes")],
    "adverts": [("adverts", "Onglet Annonces", "Une annonce composée en quelques choix ou écrite à la main, avec exactement ce que les gens liront et les demandes qu'elle a rapportées.", "Capture d'écran de l'onglet Annonces")],
    "mage": [("mage", "Onglet Mage", "Les portails et téléportations que vous pouvez lancer, les runes, les rangs d'invocation, le stock à garder prêt et ce que vous apprendrez ensuite.", "Capture d'écran de l'onglet Mage"),
             ("mage-guide", "Onglet Guide du mage", "Chaque eau, nourriture et gemme de mana invoquées, avec le niveau pour l'apprendre et l'utiliser, et les sorts et parchemins de mage à collectionner.", "Capture d'écran de l'onglet Guide du mage")],
    "enchanting": [("enchanting", "Onglet Enchantement", "Votre livre d'enchantement lu en entier : prix et composants de chaque enchantement, combien de fois il a été fait et demandé, et ce qu'on vous a demandé que vous n'avez pas.", "Capture d'écran de l'onglet Enchantement")],
    "professions": [("professions", "Onglet Métiers", "Les recettes de vos autres métiers avec prix, bénéfice et composants, les objets que vous gardez prêts à vendre, et ce qu'on vous a demandé que vous ne savez pas fabriquer.", "Capture d'écran de l'onglet Métiers")],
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

HEAD = '''<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Fonctions de Mage's BFF</title>
<meta name="description" content="Ce que fait Mage's BFF aujourd'hui : comptoir et file d'attente, discussions, clients et gains, annonces, mage, enchantement, métiers, réglages et données.">
<link rel="canonical" href="https://wow-bff.com/fr/features.html">
<link rel="alternate" hreflang="en" href="https://wow-bff.com/features.html">
<link rel="alternate" hreflang="fr" href="https://wow-bff.com/fr/features.html">
<meta property="og:image" content="https://wow-bff.com/img/hero-og.jpg">
<meta name="theme-color" content="#0c0a11">
<link rel="icon" href="../favicon.png" type="image/png">
<link rel="stylesheet" href="../css/site.css?v=20261211">
<link rel="stylesheet" href="../css/docs.css">
<script src="../js/gallery.js" defer></script>
<script src="../js/search.js?v=1" defer></script>
<script src="../js/docs.js?v=2" defer></script>
</head>
<body>
<a class="skip" href="#main">Aller au contenu</a>
<header class="site-header">
  <div class="wrap">
    <a class="brand" href="../fr/index.html"><img src="../favicon.png" alt="" width="32" height="32">Mage's BFF</a>
    <nav class="site-nav" aria-label="Principal">
      <ul>
        <li><a href="../fr/index.html">Accueil</a></li>
        <li><a href="../fr/features.html" aria-current="page">Fonctions</a></li>
        <li><a href="ench.html" title="Acheter des enchantements">!ench</a></li>
        <li><a href="../fr/feedback.html">Retours</a></li>
        <li class="lang"><a href="../features.html" lang="en" hreflang="en" title="English version of this page">English</a></li>
      </ul>
    </nav>
  </div>
</header>
'''

FOOT = '''<footer class="site-footer">
  <div class="wrap">
    <nav aria-label="Pied de page">
      <ul>
        <li><a href="../fr/index.html">Accueil</a></li>
        <li><a href="../fr/features.html">Fonctions</a></li>
        <li><a href="../fr/feedback.html">Retours</a></li>
        <li><a href="../features.html" lang="en" hreflang="en">English</a></li>
      </ul>
    </nav>
    <p>Mage's BFF est un addon créé par des fans. Il n'est ni affilié à Blizzard Entertainment, ni approuvé ou sponsorisé par Blizzard Entertainment. World of Warcraft et Blizzard Entertainment sont des marques commerciales ou déposées de Blizzard Entertainment, Inc.</p>
    <p>Logiciel libre sous licence MIT. Version 0.9.2, bêta. Les règles de détection des demandes, les listes d'alias de villes et les identifiants de sorts et d'objets classiques de BFF_Mage sont adaptés de l'addon Portal Forever (licence MIT). Les crédits complets se trouvent dans le fichier CREDITS.md du téléchargement.</p>
    <p>Ce site n'utilise ni cookies, ni traceurs, ni ressources externes.</p>
  </div>
</footer>
</body>
</html>
'''

o = [HEAD]
o.append('''<main id="main">
<div class="wrap wrap-docs">
<section class="page-head" aria-labelledby="top">
  <h1 id="top">Fonctions</h1>
  <p class="lead">Une référence pour la version 0.9.2 : chaque fonction, quand elle agit, ce qu'elle fait, et où se trouve son réglage.</p>
  <div class="feature-search" role="search" hidden>
    <div class="feature-field">
      <svg aria-hidden="true" width="21" height="21" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="10" cy="10" r="7"/><path d="m15 15 6 6"/></svg>
      <input type="search" aria-label="Rechercher une fonction" placeholder="Rechercher une fonction…" aria-controls="feature-hits" aria-keyshortcuts="/" maxlength="100" autocomplete="off" spellcheck="false">
      <kbd aria-hidden="true">/</kbd><button type="button" aria-label="Effacer la recherche" hidden>×</button>
    </div>
    <div class="feature-results" hidden><div role="status"></div><ol id="feature-hits"></ol></div>
  </div>
  <div class="notice" role="note"><p><strong>Bêta.</strong> Tout ce qui figure ici est en place, mais l'addon est récent et encore en cours de test en jeu. Ce qui n'est fait qu'en partie est listé <a href="#wip">en bas de page</a>, pas ici.</p></div>
</section>

<div class="docs">
<nav class="docs-nav" aria-label="Sur cette page">
  <p class="docs-nav-title">Sur cette page</p>
  <ol>
    <li><a href="#concepts">Notions</a></li>
''')
for sid, title, tag, tcls, intro, entries in S:
    o.append('    <li><a href="#%s">%s</a>\n      <ol>\n' % (sid, title))
    for eid, etitle, what, rows in entries:
        o.append('        <li><a href="#%s">%s</a></li>\n' % (eid, etitle))
    o.append('      </ol>\n    </li>\n')
o.append('    <li><a href="#wip">Pas encore essayé en jeu</a></li>\n  </ol>\n</nav>\n\n<div class="docs-body">\n')

o.append('<section class="docs-section" id="concepts" aria-labelledby="concepts-h">\n  <h2 id="concepts-h">Notions</h2>\n'
         '  <p class="section-intro">Les mots qu\'utilise le reste de cette page.</p>\n  <dl class="terms">\n')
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
  <h2 id="wip">Construit, pas encore essayé en jeu</h2>
  <div class="panel">
  <p>Ces fonctions sont construites mais pas encore essayées dans le vrai jeu. Dites-nous comment elles se comportent chez vous.</p>
  <ul>
    <li>Transformer un groupe plein en raid pour continuer à inviter.</li>
    <li>L'ouverture de coffres et le service « venir à vous » par parchemin pour les mages.</li>
    <li>Le repère de carte dans la ligne « me trouver ».</li>
  </ul>
  </div>
</section>
</div>
</div>
</div>
</main>
''')
o.append(FOOT)

# French typography: a non-breaking space (U+00A0) before : ; ? ! and inside « ». The source above is written with
# plain spaces; this pass is applied to text only, never inside a tag.
def typo(text):
    text = re.sub(r" ([:;?!»])", "\u00a0\\1", text)
    text = text.replace("« ", "«\u00a0")
    return re.sub(r"(\d) %", "\\1\u00a0%", text)
page = "".join(o)
page = "".join(part if part.startswith("<") else typo(part) for part in re.split(r"(<[^>]*>)", page))
with open(OUT, "w", encoding="utf-8") as f:
    f.write(page)
print("sections", len(S), "entries", sum(len(s[5]) for s in S), [(s[0], len(s[5])) for s in S])
