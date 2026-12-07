-- Look: accent colour, window scale, opacity and position lock. BFF.Look.Apply(frame) gives any of our windows the
-- chosen look, and applies it again whenever the choice changes.
local ADDON, ns = ...
local Lk = {}
ns.Look = Lk

Lk.ACCENTS = {
	{ "gold", "Gold", 1, 0.82, 0 }, { "blue", "Frost blue", 0.25, 0.78, 0.92 }, { "green", "Green", 0.3, 0.85, 0.4 },
	{ "purple", "Arcane purple", 0.72, 0.45, 1 }, { "red", "Red", 1, 0.35, 0.3 }, { "white", "White", 0.9, 0.9, 0.9 },
}
Lk.SCALES = { 0.8, 0.9, 1, 1.1, 1.2, 1.3 }
Lk.ALPHAS = { 1, 0.9, 0.8, 0.7, 0.6 }
Lk.DEFAULTS = { accent = "gold", scale = 1, alpha = 1, lock = false }

local frames = setmetatable({}, { __mode = "k" })
local tinted = setmetatable({}, { __mode = "k" }) -- textures and texts drawn in the accent colour -> alpha

function Lk.Get()
	local db = ns.db
	if not db then return Lk.DEFAULTS end
	if type(db.look) ~= "table" then db.look = {} end
	for k, v in pairs(Lk.DEFAULTS) do
		if db.look[k] == nil then db.look[k] = v end
	end
	return db.look
end
function Lk.Accent()
	local id = Lk.Get().accent
	for _, a in ipairs(Lk.ACCENTS) do
		if a[1] == id then return a[3], a[4], a[5] end
	end
	return 1, 0.82, 0
end
function Lk.Locked() return Lk.Get().lock and true or false end

-- A texture (SetColorTexture / SetVertexColor) or text in the accent colour, recoloured when the accent changes.
function Lk.Tint(region, alpha)
	if type(region) ~= "table" then return region end
	tinted[region] = alpha or 1
	local r, g, b = Lk.Accent()
	if region.SetTextColor then region:SetTextColor(r, g, b, alpha or 1)
	elseif region.SetColorTexture then region:SetColorTexture(r, g, b, alpha or 1) end
	return region
end

function Lk.Apply(frame)
	if type(frame) ~= "table" then return end
	frames[frame] = true
	local look = Lk.Get()
	local scale = math.max(0.6, math.min(1.5, tonumber(look.scale) or 1))
	local alpha = math.max(0.4, math.min(1, tonumber(look.alpha) or 1))
	-- a frame holding secure buttons may not be rescaled in combat; it is done when combat ends
	if not (InCombatLockdown and InCombatLockdown() and frame.IsProtected and frame:IsProtected()) then
		if frame.SetScale then frame:SetScale(scale) end
	end
	if frame.SetAlpha then frame:SetAlpha(alpha) end
	-- the position lock is honoured by each window's own drag handler: `if BFF.Look.Locked() then return end`
	local title = rawget(frame, "bffTitle") or frame.TitleText or (type(frame.TitleContainer) == "table" and frame.TitleContainer.TitleText)
	if type(title) == "table" and title.SetTextColor then title:SetTextColor(Lk.Accent()) end
end

-- After a change in Settings: every window and every accent-coloured piece follows.
function Lk.Refresh()
	for frame in pairs(frames) do Lk.Apply(frame) end
	for region, alpha in pairs(tinted) do Lk.Tint(region, alpha) end
	if ns.ChatWindows and ns.ChatWindows.ApplyLook then ns.ChatWindows.ApplyLook() end -- they have a size of their own on top
end
function Lk.Set(key, value)
	Lk.Get()[key] = value
	Lk.Refresh()
end
function Lk.Reset()
	ns.db.look = nil
	Lk.Refresh()
end
