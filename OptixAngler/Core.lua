-- Optix Angler: shared helpers, saved settings, and startup.
-- Works on its own; if Optix is installed it borrows Optix's font, bar
-- texture, and border color, and makes lures glow on Optix's action bars.
local ADDON, ns = ...
_G.OptixAngler = ns

local issecretvalue = issecretvalue
function ns.IsSecret(v)
	if issecretvalue then return issecretvalue(v) == true end
	return false
end

-- call fn(...) and return its first value, or nil if it errors or is secret
function ns.Bool(fn, ...)
	local ok, v = pcall(fn, ...)
	if not ok or ns.IsSecret(v) then return nil end
	return v
end

function ns.Print(...) print("|cff5cabffAngler|r:", ...) end

function ns.SafeUpdate(label, fn)
	local dead = false
	return function(...)
		if dead then return end
		local ok, err = pcall(fn, ...)
		if not ok then
			dead = true
			ns.Print("|cffff6060" .. label .. " stopped after an error|r (please report): " .. tostring(err))
		end
	end
end

function ns.SpellName(id)
	if not id or ns.IsSecret(id) then return nil end
	local ok, name
	if C_Spell and C_Spell.GetSpellName then
		ok, name = pcall(C_Spell.GetSpellName, id)
	elseif GetSpellInfo then
		ok, name = pcall(GetSpellInfo, id)
	end
	if ok and name and not ns.IsSecret(name) then return name end
end

ns.queue = {}
function ns:RunOOC(fn)
	if InCombatLockdown() then
		self.queue[#self.queue + 1] = fn
	else
		fn()
	end
end

---------------------------------------------------------------------------
-- Look and feel (Optix's when available)
---------------------------------------------------------------------------
local DEFAULT_FONT = "Fonts\\ARIALN.TTF"
local DEFAULT_TEX = "Interface\\AddOns\\OptixAngler\\Media\\Smooth"

local function OptixBars()
	local o = rawget(_G, "Optix")
	return o and o.Bars and o.Bars.db and o.Bars or nil
end

function ns:FontPath()
	local ob = OptixBars()
	if ob and ob.FontPath then
		local ok, p = pcall(ob.FontPath, ob, ob.db.global.font)
		if ok and p then return p end
	end
	return DEFAULT_FONT
end

function ns:TexturePath()
	local ob = OptixBars()
	if ob and ob.TexturePath then
		local ok, p = pcall(ob.TexturePath, ob, ob.db.global.texture)
		if ok and p then return p end
	end
	return DEFAULT_TEX
end

function ns:BorderColor()
	local ob = OptixBars()
	local c = ob and ob.db.global.borderColor
	if c then return c.r, c.g, c.b, c.a end
	return 0, 0, 0, 1
end

function ns:NewText(parent, size, justify, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFont(self:FontPath(), size, "")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.9)
	fs:SetJustifyH(justify or "CENTER")
	fs:SetTextColor(0.9, 0.92, 0.96)
	fs:SetWordWrap(false)
	return fs
end

function ns:CreateBorder(parent, layer, sub)
	local b = {}
	for i = 1, 4 do b[i] = parent:CreateTexture(nil, layer or "BORDER", nil, sub or 7) end
	b[1]:SetPoint("TOPLEFT"); b[1]:SetPoint("TOPRIGHT"); b[1]:SetHeight(1)
	b[2]:SetPoint("BOTTOMLEFT"); b[2]:SetPoint("BOTTOMRIGHT"); b[2]:SetHeight(1)
	b[3]:SetPoint("TOPLEFT"); b[3]:SetPoint("BOTTOMLEFT"); b[3]:SetWidth(1)
	b[4]:SetPoint("TOPRIGHT"); b[4]:SetPoint("BOTTOMRIGHT"); b[4]:SetWidth(1)
	return b
end

function ns:ColorBorder(b, r, g, bb, a)
	for i = 1, 4 do b[i]:SetColorTexture(r, g, bb, a or 1) end
end

function ns:CreateShadow(f)
	local o = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	o:SetPoint("TOPLEFT", -4, 4); o:SetPoint("BOTTOMRIGHT", 4, -4)
	o:SetColorTexture(0, 0, 0, 0.16)
	local i = f:CreateTexture(nil, "BACKGROUND", nil, -7)
	i:SetPoint("TOPLEFT", -2, 2); i:SetPoint("BOTTOMRIGHT", 2, -2)
	i:SetColorTexture(0, 0, 0, 0.32)
end

function ns:PlaceBar(f)
	local p = f.pointTable()
	f:ClearAllPoints()
	f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

-- Lure glow on Optix's action bars (does nothing without Optix)
function ns:RefreshGlows()
	local ob = OptixBars()
	if ob and ob.ForEachAction and ob.UpdateGlow then
		pcall(ob.ForEachAction, ob, function(b) ob:UpdateGlow(b) end)
	end
end

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------
ns.defaults = {
	enabled = true, panel = "AUTO", point = { "CENTER", "CENTER", 0, -220 }, width = 270, scale = 1, locked = false,
	doubleClick = true, interactKey = true, louder = true, sfxVolume = 1, muteMusic = true,
	muteAmbience = true, autoLoot = true, lureReminder = true, alertSound = true, sessionTimeout = 45,
}

local function Copy(t)
	if type(t) ~= "table" then return t end
	local o = {}
	for k, v in pairs(t) do o[k] = Copy(v) end
	return o
end

local function Merge(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then dst[k] = Copy(v) end
	end
end

function ns:InitDB()
	local db = OptixAnglerDB
	if type(db) ~= "table" then
		db = { settings = {}, chars = {} }
		-- Angler used to live inside Optix: bring its settings and catch logs along
		local old = rawget(_G, "OptixBarsDB")
		local ob = OptixBars()
		if ob and type(ob.db.angler) == "table" then db.settings = Copy(ob.db.angler) end
		if type(old) == "table" then
			if type(old.angler) == "table" then db.chars = Copy(old.angler) end
			if type(old.anglerSaved) == "table" then db.saved = Copy(old.anglerSaved) end
			old.angler, old.anglerSaved = nil, nil
		end
		OptixAnglerDB = db
	end
	db.settings = db.settings or {}
	db.chars = db.chars or {}
	Merge(db.settings, ns.defaults)
	self.charKey = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
	-- the shape the rest of the code reads
	self.db = { angler = db.settings }
	self.store = db
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------
BINDING_HEADER_OPTIXANGLER = "Optix Angler"
_G["BINDING_NAME_CLICK OptixAnglerButton:LeftButton"] = "Cast / reel in"

local E = CreateFrame("Frame")
E:RegisterEvent("ADDON_LOADED")
E:RegisterEvent("PLAYER_LOGIN")
E:RegisterEvent("PLAYER_REGEN_ENABLED")
E:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		ns:InitDB()
	elseif event == "PLAYER_LOGIN" then
		ns.Angler:Init()
	elseif event == "PLAYER_REGEN_ENABLED" then
		local q = ns.queue
		ns.queue = {}
		for _, fn in ipairs(q) do pcall(fn) end
	end
end)

SLASH_OPTIXANGLER1 = "/angler"
SLASH_OPTIXANGLER2 = "/optixangler"
SlashCmdList.OPTIXANGLER = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "gear" then
		ns.Angler:SwapGear()
	elseif msg == "help" then
		ns.Print("/angler  settings  |  /angler gear  swap fishing gear")
	else
		ns.Options:Toggle()
	end
end

function OptixAngler_OnCompartmentClick() ns.Options:Toggle() end
