-- The words of Shopper's BFF in the player's language: English, and French on a French game. A line without its
-- French shows in English.
local ADDON, S = ...

local FR = {
	["Shopping list"] = "Liste de courses",
	["From %s"] = "De %s",
	["From %s, for %s"] = "De %s, pour %s",
	["Click an item to search for it."] = "Cliquez sur un objet pour le chercher.",
	["At the auction house, click an item to search for it."] = "À l'hôtel des ventes, cliquez sur un objet pour le chercher.",
	["Everything is in your bags."] = "Tout est dans vos sacs.",
	["Auctionator list"] = "Liste Auctionator",
	["Makes this list in Auctionator's Shopping tab, with how many of each you still need. At the auction house it searches right away."] =
		"Crée cette liste dans l'onglet Achats d'Auctionator, avec combien de chaque il vous faut encore. À l'hôtel des ventes, la recherche part tout de suite.",
	["TSM search"] = "Recherche TSM",
	["Shows the search for TSM's Shopping tab: press Ctrl+C, then paste it into TSM's search box."] =
		"Affiche la recherche pour l'onglet Shopping de TSM : faites Ctrl+C, puis collez-la dans la recherche de TSM.",
	["Remove"] = "Retirer",
	["Removes this list."] = "Retire cette liste.",
	["Made \"%s\" in Auctionator: %d items."] = "« %s » créée dans Auctionator : %d objets.",
	["Nothing left to buy."] = "Plus rien à acheter.",
	["Waiting for the game to load the item names, one moment..."] = "Le jeu charge le nom des objets, un instant...",
	["Auctionator did not take the list."] = "Auctionator n'a pas pris la liste.",
	["Ctrl+C to copy, then paste it into TSM's Shopping search."] = "Ctrl+C pour copier, puis collez dans la recherche Shopping de TSM.",
	["%s sent you a shopping list%s. Type /shopper to see it."] = "%s vous a envoyé une liste de courses%s. Tapez /shopper pour la voir.",
	[" (%s)"] = " (%s)",
	["In your bags: %d of %d"] = "Dans vos sacs : %d sur %d",
	["Shift-click: link it in chat."] = "Maj-clic : le lier dans le chat.",
	["No shopping list yet. When an enchanter or crafter sends you the materials to bring, they show here."] =
		"Pas encore de liste. Quand un enchanteur ou un artisan vous envoie les composants à apporter, ils s'affichent ici.",
	["Reading lists from whispers and group chat: %s."] = "Lecture des listes dans les chuchotements et le groupe : %s.",
	["on"] = "oui", ["off"] = "non",
	["All lists removed."] = "Toutes les listes sont retirées.",
	["/shopper: show or hide the list.  /shopper chat: read lists from whispers on or off.  /shopper test: a sample list.  /shopper clear: remove all lists."] =
		"/shopper : afficher ou masquer la liste.  /shopper chat : lire les listes dans les chuchotements, oui ou non.  /shopper test : une liste d'essai.  /shopper clear : retirer toutes les listes.",
	["test"] = "essai",
	["Use /shopper book for the latest book or /shopper booktest to preview your scan or a sample."] =
		"/shopper livre ouvre le dernier livre reçu. /shopper testlivre affiche votre livre ou un exemple.",
	["My book (preview)"] = "Mon livre (aperçu)",
	["Ask an enchanter for a book or whisper !ench."] = "Demandez son livre à un enchanteur ou chuchotez-lui !ench.",
	["Book expired. Ask for a new copy."] = "Livre expiré. Demandez un nouvel exemplaire.",
	["Browse enchants"] = "Voir les enchantements",
	["This enchant is no longer available."] = "Cet enchantement n'est plus disponible.",
	["No reply. Retry or ask the enchanter."] = "Pas de réponse. Réessayez ou contactez l'enchanteur.",
	["Free"] = "Gratuit", ["Tips welcome"] = "Pourboire bienvenu",
	["Your mats, tips welcome"] = "Vos compos, pourboire bienvenu",
	["Your mats + %s"] = "Vos compos + %s",
	["Material cost + %s"] = "Prix des compos + %s",
	["%s + optional tip"] = "%s + pourboire facultatif",
	["Seller's mats included, %s"] = "Compos inclus, %s",
	[", your mats"] = ", avec vos compos", [", my mats"] = ", avec mes compos",
	["I'd like %s%s please."] = "Je voudrais %s%s svp.",
	["Equipment"] = "Équipement",
	["Search by name or stat, e.g. 7 agi"] = "Nom ou caractéristique, ex. 7 agi",
	["No enchants match this search."] = "Aucun enchantement ne correspond à cette recherche.",
	["In bags"] = "En sac", ["Refresh"] = "Actualiser", ["Make list"] = "Créer liste", ["Whisper order"] = "Commander",
	["All"] = "Tous", ["Other"] = "Autres",
	["%d enchants   •   %d / %d"] = "%d enchants   •   %d / %d",
	["Select an enchant to see its price and materials."] = "Choisissez un enchantement pour voir son prix et ses composants.",
	["Preview only. Orders are disabled."] = "Aperçu. Les commandes sont désactivées.",
	["Preview only. Hidden from customers."] = "Aperçu. Masqué pour les clients.",
	["Checking price and materials..."] = "Vérification du prix et des composants...",
	["Could not send. Whisper the seller directly."] = "Envoi impossible. Chuchotez au vendeur.",
	["Order whispered."] = "Commande envoyée par chuchotement.",
	["Refresh the price before ordering."] = "Actualisez le prix avant de commander.",
	["Choose whose materials to use."] = "Choisissez qui fournit les composants.",
	["Price and materials"] = "Prix et composants",
	["Materials"] = "Composants", ["Materials unknown"] = "Composants inconnus",
	["Enchanting book"] = "Livre d'Enchantement",
}
S.FR = FR -- the tests check that every English line has its French

S.L = setmetatable({}, { __index = function(_, key)
	if GetLocale and GetLocale() == "frFR" and FR[key] then return FR[key] end
	return key
end })
