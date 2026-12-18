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
				"Optional audit mode. /bff audit stream turns on WoW's local chat log, including private messages. Use /bff audit off to stop logging started by BFF.",
				"Use /bff audit for live public message counts by channel. BFF reports the total every 500 messages and keeps only counters while streaming.",
				"A separate local collector can archive public messages and check them for requests. The usual /bff audit on sample still works on its own.",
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
