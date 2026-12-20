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
				"If the Enchanting book won't open, whisper !ench. Each slot list shows an example you can send to add an enchant, like !add boots 7 agi.",
				"After each add, the reply shows your cart count, checkout command and other available slots. You can pick the next slot without scrolling back.",
				"Whisper !ench to switch slots before adding anything or to keep browsing after !cart. Both !add chest 4 stats and !add chest 4 all stats now work.",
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
