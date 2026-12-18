-- Build web commands with the addon's own full-book lookup and cart parser.
local core, E = {}, {}
for _, name in ipairs({ "NS", "Text", "Parser", "Pricing" }) do
	assert(loadfile("BFF/Core/" .. name .. ".lua"))("BFF", core)
end
for _, name in ipairs({ "Data", "Words", "Module", "Browse", "Cart" }) do
	assert(loadfile("BFF_Enchanting/" .. name .. ".lua"))("BFF_Enchanting", E)
end
local book, focused = {}, nil
for _, r in ipairs(E.CATALOG) do book[r.key], r.reagents = r, {} end
core.db = {}
core.Print = function() end
E.known = function() return E.CATALOG end
E.recipeOf = function(key) return book[key] end
E.Link = function() end
E.say = E.describe
E.Browse.Enabled = function() return true end
E.Browse.Offered = function() return true end
E.Cart.Focus = function(_, r) focused = r end

for _, r in ipairs(E.CATALOG) do
	local row = { r.id, r.slot, r.name }
	for _, lang in ipairs({ "en", "fr" }) do
		core.db.replyLang = lang
		local cmd = E.Browse.Command(r, lang)
		local cart = E.Browse.CartName(r, lang, cmd)
		focused = nil
		assert(E.Browse.Preview(cmd) and focused == r, cmd)
		local verb = lang == "en" and "add" or "ajouter"
		for _, qty in ipairs({ 1, 2, 12 }) do
			local text = cart .. " " .. qty
			local term = core.Text.normalize(text):match("^%s*(.-)%s*$")
			local q = E.Cart.Parse(verb, term, "!" .. verb .. " " .. text)
			local reply = E.Cart.Answer(q, E.CATALOG, lang)
			assert(reply:find("(" .. qty .. ")", 1, true), text .. " -> " .. reply)
			E.Cart.Answer({cart="clear"}, E.CATALOG, lang)
		end
		local label = E.describe(E.key("", r.alt and r.alt.effect or r.effect, r.tier), lang, r.amount, r.percent)
		for _, v in ipairs({ E.SLOT_NAME[lang][r.slot], label, cmd, "!" .. verb .. " " .. cart }) do
			row[#row + 1] = v
		end
	end
	print(table.concat(row, "\t"))
end
