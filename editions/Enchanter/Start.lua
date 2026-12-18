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
				"Open Enchanting once to scan your recipes. Try /bff enchtest to preview the replies buyers see.",
				"Whisper !ench to browse, !add to put an enchant in the cart and !checkout to request one invitation.",
				"Join the same communities as other BFF sellers to share demand and refer customers.",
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
