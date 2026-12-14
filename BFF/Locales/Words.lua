-- The words every service shares, English and French. Written in plain a-z: the text is folded first (Text.lua),
-- so "quelqu'un" is "quelqu un" and "achète" is "achete" here.
local ADDON, ns = ...
local P = ns.Parser

-- Someone is asking.
P.AddWords("ask", { "wtb", "lf", "lfg", "need", "needs", "needed", "buy", "buying", "any", "anyone", "anybody", "someone",
	"somebody", "pls", "plz", "please", "pliz", "can", "could", "looking", "want", "wanna", "who", "where",
	"would like", "would love", "d like", "d love", "id like", "id love" })
P.AddWords("ask", { "cherche", "recherche", "ch", "rech", "besoin", "qqn", "qqun", "quelqu un", "quelqun", "svp", "stp",
	"veux", "voudrais", "voudrait", "aimerais", "aimerait", "achete", "achat", "dispo", "qui", "peut", "peux", "pourrait", "pourrais" })
-- Asking us in a whisper whether we have it is asking for it: "do you have +65 sp", "u got crusader". Whispers only:
-- in public chat these are mostly said to someone else ("nice ench u got there").
P.AddWords("askDirect", { "do you have", "do u have", "do ya have", "you have", "u have", "have you got", "have u got",
	"you got", "u got", "got any", "do you do", "do u do" })
P.AddWords("askDirect", { "tu as", "t as", "as tu", "avez vous", "vous avez", "tu aurais", "aurais tu", "t aurais",
	"tu fais", "vous faites" })

-- A sale advert or a group search: the line is not a request for us.
-- Another crafter looking for work ("LFW [Enchanting]"): never a request, whispered to us or not.
P.AddWords("advert", { "lfw", "lf work", "lfwork", "looking for work", "lf customers", "looking for customers",
	"cherche du travail", "cherche travail" })
P.AddWords("reject", { "wts", "wtt", "selling", "sell", "sells", "offering", "lfm", "lf1m", "lf2m", "lf3m", "lf4m", "tank",
	"healer", "healers", "heals", "dps", "guild", "recruit", "recruiting", "whisper", "tips" })
-- how sellers talk about tips and about what they have: "portals to IF and SW from Darnassus - tip what you can"
P.AddWords("reject", { "tip what you", "tip what u", "tip what ya", "for tip", "tip only", "tip appreciated", "tip welcome",
	"tip if you", "your tip", "donation", "donations", "portals to", "portals from", "portals for", "ports to", "ports from",
	"porting", "free port", "free ports", "free portal", "free portals", "portal service", "mage services", "mage service" })
P.AddWords("reject", { "portails vers", "portails pour", "portails depuis", "tp vers", "service de portail", "service mage",
	"portail gratuit", "portails gratuits", "don libre" })
P.AddWords("reject", { "vends", "vend", "vente", "propose", "recrute", "recrutement", "guilde", "soigneur", "heal",
	"pourboire", "pourboires", "mp moi", "chuchotez" })

P.AddWords("invite", { "inv", "invite", "invit", "inva", "invi", "inve", "invte" })
P.AddWords("invite", { "groupe moi", "groupez moi", "invitation" })

P.AddWords("price", { "how much", "how many gold", "price", "prices", "cost", "costs", "fee", "charge" })
P.AddWords("price", { "combien", "prix", "tarif", "tarifs", "cout", "coute" })
P.AddWords("priceHint", { "free", "tip", "tips", "gold", "silver", "gratuit", "gratis", "pourboire", "po", "pa" })

P.AddWords("thanks", { "thanks", "thank you", "thx", "ty", "tyvm", "cheers", "merci", "mrc", "mci" })

P.AddWords("level", { "lvl", "level", "lv", "niveau", "niv" })

-- A short yes to what we offered in place of what they asked ("the closest I have is +8 int, want that one?").
P.AddWords("yes", { "yes", "yea", "yeah", "yep", "yup", "ya", "ye", "sure", "ok", "okay", "okey", "k", "kk", "fine", "deal",
	"sounds good", "that works", "works for me", "do it", "go ahead", "go for it", "good", "perfect", "great", "alright",
	"aight", "np", "that one", "that s fine", "thats fine", "why not", "y", "yess", "yesss", "yeh", "yh", "sure thing" })
P.AddWords("yes", { "oui", "ouais", "ouai", "ouep", "oe", "d accord", "daccord", "dac", "ca marche", "ca me va", "vas y", "va y", "parfait",
	"volontiers", "bien sur", "pourquoi pas", "celui la", "ok pour moi" })
P.AddWords("no", { "no", "nah", "nope", "not", "dont", "don t", "but", "rather", "instead", "only", "non", "pas", "mais",
	"plutot", "seulement" })

-- Words that say the line is French (the reply templates follow the customer's language).
P.AddFrenchHints({ "cherche", "recherche", "besoin", "qqn", "quelqu un", "svp", "stp", "veux", "voudrais", "achete",
	"combien", "prix", "merci", "pour", "vers", "je", "suis", "une", "des", "bonjour", "salut", "bjr", "slt", "niveau",
	"gratuit", "pourboire" })

P.AddFrenchHints({ "tu", "vous", "quoi", "t es", "c est", "j ai", "etes", "peux", "portail", "ou es" })

-- They are served already (said by someone who has a request with us): the request is dropped, nothing is said.
P.AddWords("cancel", { "nvm", "nevermind", "never mind", "got one", "got it already", "found one", "found a mage",
	"found someone", "all good", "no need", "not needed", "no longer need", "dont need", "don t need", "im good", "i m good",
	"all set", "sorted", "cancel", "no thanks", "no thx", "already got" })
P.AddWords("cancel", { "plus besoin", "pas besoin", "j ai trouve", "jai trouve", "c est bon", "cest bon", "c bon",
	"laisse tomber", "annule", "annuler", "non merci", "deja trouve", "trouve merci", "tout bon", "c est regle" })

-- Asking for the materials of their order: "link mats" (our invitation tells them to say it), or their own way of it.
P.AddWords("askMats", { "link mats", "link mat", "linkmats", "link the mats", "link me mats", "link me the mats", "link materials",
	"link the materials", "link me the materials", "mats link", "mat link", "mats list", "mat list", "list mats", "list the mats",
	"list of mats", "list of the mats", "list of materials", "material list", "materials list", "what mats", "wat mats", "which mats",
	"what materials", "which materials", "what are the mats", "whats the mats", "what s the mats", "what are the materials",
	"whats the materials", "what s the materials", "show mats", "show me the mats", "tell me the mats" })
P.AddWords("askMats", { "liste compos", "liste compo", "liste des compos", "liste de compos", "liste des composants", "lien compos",
	"lien des compos", "link compos", "link les compos", "lie les compos", "lie moi les compos", "quels compos", "quelles compos",
	"quel compos", "quels composants", "c est quoi les compos", "les compos c est quoi", "liste mats", "liste des mats", "lien mats",
	"quels mats", "c est quoi les mats" })
-- the same when it is all they say ("mats?")
P.AddWords("askMatsAlone", { "mats", "mat", "materials", "compos", "compo", "composants" })

-- Questions a customer whispers to a seller.
P.AddWords("askSell", { "what do you sell", "what do u sell", "what are you selling", "what are u selling", "what you sell",
	"what u sell", "what do you have", "what do u have", "what do you offer", "what do u offer", "what can you do",
	"what can u do", "what services" })
P.AddWords("askSell", { "tu vends quoi", "vous vendez quoi", "que vends tu", "que vendez vous", "qu est ce que tu vends",
	"tu proposes quoi", "vous proposez quoi", "tu fais quoi", "vous faites quoi", "quels services" })
P.AddWords("askWhere", { "where are you", "where are u", "where r u", "where r you", "where u at", "where you at",
	"wher are you", "where u", "your location" })
P.AddWords("askWhere", { "ou es tu", "tu es ou", "t es ou", "tes ou", "t ou", "vous etes ou", "ou etes vous", "t es a quel endroit",
	"tu te trouves ou" })
P.AddWords("askCan", { "can you", "can u", "could you", "could u", "do you have", "do u have", "do you do", "do u do",
	"are you able", "you can" })
P.AddWords("askCan", { "tu peux", "peux tu", "vous pouvez", "pouvez vous", "tu pourrais", "pourrais tu", "tu as", "as tu",
	"tu fais", "vous faites", "vous avez" })
