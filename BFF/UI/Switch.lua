-- "Use BFF on this character?": asked once at the first login of a character (Core/Game.lua decides when), and
-- shown again by /bff on a character where the addon is off. Two buttons; the same switch is in Settings.
local ADDON, ns = ...
local L = ns.L
local frame

local function build()
	local f = CreateFrame("Frame", "BFFSwitch", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(420, 170)
	f:SetPoint("CENTER", 0, 120)
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	if f.SetBackdrop then
		f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
	end
	f.bffTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	f.bffTitle:SetPoint("TOP", 0, -18)
	f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	f.text:SetPoint("TOPLEFT", 22, -50)
	f.text:SetPoint("TOPRIGHT", -22, -50)
	if f.text.SetWordWrap then f.text:SetWordWrap(true) end
	f.text:SetJustifyH("LEFT")
	f.text:SetSpacing(3)
	f.on = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.on:SetSize(170, 24)
	f.on:SetPoint("BOTTOMLEFT", 22, 18)
	f.on:SetText(L["Turn on"])
	f.on:SetScript("OnClick", function()
		f:Hide()
		ns.Switch.Set(true)
	end)
	f.off = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	f.off:SetSize(170, 24)
	f.off:SetPoint("BOTTOMRIGHT", -22, 18)
	f.off:SetText(L["Keep it off"])
	f.off:SetScript("OnClick", function()
		f:Hide()
		ns.Switch.Set(false)
		ns.Print(L["BFF is off on this character. Type /bff to turn it on."])
	end)
	if ns.Look then pcall(ns.Look.Apply, f) end
	frame = f
end

function ns.Switch.Ask()
	if not CreateFrame then return false end
	if not frame then build() end
	local ok, name = pcall(UnitName, "player")
	frame.bffTitle:SetText(L["Use %s on %s?"]:format(ns.edition and ns.productName or "BFF", ok and type(name) == "string" and name or "?"))
	frame.text:SetText(L["BFF is installed for all your characters, and each one chooses. On: it reads chat for customers and shows its buttons here. Off: it does nothing on this character. Turning it on reloads the interface. You can change it later in Settings, or with /bff."])
	frame:Show()
	return true
end
function ns.Switch.Shown() return frame ~= nil and frame:IsShown() or false end

ns.AddStrings("frFR", {
	["Use %s on %s?"] = "Utiliser %s sur %s ?",
	["Turn on"] = "Activer", ["Keep it off"] = "Laisser désactivé",
	["BFF is off on this character. Type /bff to turn it on."] = "BFF est désactivé sur ce personnage. Tapez /bff pour l'activer.",
	["BFF is installed for all your characters, and each one chooses. On: it reads chat for customers and shows its buttons here. Off: it does nothing on this character. Turning it on reloads the interface. You can change it later in Settings, or with /bff."] = "BFF est installé pour tous vos personnages, et chacun choisit. Activé : il lit le chat pour trouver des clients et affiche ses boutons ici. Désactivé : il ne fait rien sur ce personnage. L'activer recharge l'interface. Vous pouvez changer d'avis plus tard dans les Réglages, ou avec /bff.",
})
