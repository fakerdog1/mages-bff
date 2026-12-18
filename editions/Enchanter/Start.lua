-- OptionalDeps loads the full suite first when both products are enabled.
-- One core owns the UI, slash commands, event listeners, network and customer queue.
local _, bundle = ...
if not BFF then
	bundle.core = {
		edition = {
			name = "Enchanter's BFF", module = "enchanting", maxAutomation = 2,
			icon = "Interface\\Icons\\Trade_Engraving",
			account = "BFFEnchanterDB", character = "BFFEnchanterCharDB",
			action = "BFFEnchanterActionButton",
			changes = {
				"Open Market > Material deals or type /bff mats to find Trade buyers for spare materials and sellers for shortages, even with your shop closed.",
				"Set stock targets, include your enchanting shopping list and keep customer materials aside. Enable local alerts or filter for prices better than Auctionator's last scan.",
				"Matches stay local for 15 minutes. Whisper opens a conversation for you to type. The assistant never posts, invites or trades.",
				"BFF recognizes more spellings of Fiery Weapon and short chest enchant requests like +4 stats.",
			},
		},
	}
end
if not BFF or (BFF.modules and not BFF.modules.enchanting) then
	bundle.enchanting = { bookKey = "BFFEnchanterBookDB" }
end

local fr = GetLocale() == "frFR"
BINDING_HEADER_BFFENCHANTER = "Enchanter's BFF"
BINDING_NAME_BFFENCHANTER_TOGGLE = fr and "Ouvrir ou fermer la fenêtre" or "Open or close the window"
_G["BINDING_NAME_CLICK BFFEnchanterActionButton:LeftButton"] = fr and "Enchanter ou échanger avec le prochain client" or "Enchant or trade with the next customer"
