-- Optix Bars: core (database, profiles, media, shared visuals, slash commands)
local ADDON, root = ...
root.Bars = root.Bars or {}
local ns = root.Bars
_G.OptixBars = ns

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.version = (GetMeta and GetMeta(ADDON, "Version")) or "1.0.0"

function ns.Print(...)
	print("|cff5cabffOptix Bars|r:", ...)
end

---------------------------------------------------------------------------
-- Secret-value helpers (see Optix Unit Frames for the full story)
---------------------------------------------------------------------------
-- Wraps a repeating handler (OnUpdate). If it ever errors, report once and
-- switch it off instead of flooding the error counter many times a second.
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

local issecretvalue = issecretvalue
function ns.IsSecret(v)
	if issecretvalue then return issecretvalue(v) == true end
	return false
end
local IsSecret = ns.IsSecret

-- First return of fn(...) only when it is readable; nil otherwise.
function ns.Bool(fn, ...)
	if not fn then return nil end
	local ok, v = pcall(fn, ...)
	if not ok or IsSecret(v) then return nil end
	return v
end

---------------------------------------------------------------------------
-- Media
---------------------------------------------------------------------------
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local TEXTURES = {
	{ "Optix Smooth", ns.MEDIA .. "Smooth" },
	{ "Optix Glass", ns.MEDIA .. "Glass" },
	{ "Optix Flat", "Interface\\Buttons\\WHITE8x8" },
	{ "Blizzard", "Interface\\TargetingFrame\\UI-StatusBar" },
}
local FONTS = {
	{ "Arial Narrow", "Fonts\\ARIALN.TTF" },
	{ "Friz Quadrata TT", "Fonts\\FRIZQT__.TTF" },
	{ "Morpheus", "Fonts\\MORPHEUS.TTF" },
	{ "Skurri", "Fonts\\SKURRI.TTF" },
}
if LSM then
	for _, f in ipairs(FONTS) do LSM:Register("font", f[1], f[2]) end
	for _, t in ipairs(TEXTURES) do LSM:Register("statusbar", t[1], t[2]) end
end

function ns:TexturePath(name)
	if LSM then
		local p = LSM:Fetch("statusbar", name, true)
		if p then return p end
	end
	for _, t in ipairs(TEXTURES) do
		if t[1] == name then return t[2] end
	end
	return TEXTURES[1][2]
end

function ns:FontPath(name)
	if LSM then
		local p = LSM:Fetch("font", name, true)
		if p then return p end
	end
	for _, f in ipairs(FONTS) do
		if f[1] == name then return f[2] end
	end
	return FONTS[1][2]
end

function ns:MediaList(kind)
	local out = {}
	local lsmKind = kind == "texture" and "statusbar" or "font"
	if LSM then
		for _, name in ipairs(LSM:List(lsmKind)) do
			out[#out + 1] = { value = name, text = name, path = LSM:Fetch(lsmKind, name) }
		end
	else
		for _, f in ipairs(kind == "texture" and TEXTURES or FONTS) do
			out[#out + 1] = { value = f[1], text = f[1], path = f[2] }
		end
	end
	return out
end

-- Sets a font immediately; every FontString gets one at creation.
function ns:SetFontEx(fs, size, outline)
	local flags = outline or self.db.global.fontOutline
	if flags == "NONE" then flags = "" end
	fs:SetFont(self:FontPath(self.db.global.font), size or 11, flags)
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.9)
end

function ns:NewText(parent, size, justify, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	self:SetFontEx(fs, size)
	fs:SetJustifyH(justify or "CENTER")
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

function ns:ShowBorder(b, shown)
	for i = 1, 4 do b[i]:SetShown(shown) end
end

function ns:CreateShadow(f)
	local o = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	o:SetPoint("TOPLEFT", -4, 4); o:SetPoint("BOTTOMRIGHT", 4, -4)
	o:SetColorTexture(0, 0, 0, 0.16)
	local i = f:CreateTexture(nil, "BACKGROUND", nil, -7)
	i:SetPoint("TOPLEFT", -2, 2); i:SetPoint("BOTTOMRIGHT", 2, -2)
	i:SetColorTexture(0, 0, 0, 0.32)
	f.ShadowOuter, f.ShadowInner = o, i
end

---------------------------------------------------------------------------
-- Defaults
---------------------------------------------------------------------------
local function Merge(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			Merge(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end
ns.Merge = Merge

function ns.Copy(t)
	if type(t) ~= "table" then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = ns.Copy(v) end
	return c
end

local BASE = {
	enabled = true,
	buttons = 12, perRow = 12, size = 38, spacing = 4, scale = 1,
	alpha = 1, fade = false, fadeAlpha = 0,
	visibility = "ALWAYS",
	showEmpty = false,
	hotkeys = true, hotkeySize = 0,
	macroNames = false, macroSize = 0,
	countSize = 0,
	cooldownText = true, cooldownSize = 0,
	point = { "BOTTOM", "BOTTOM", 0, 20 },
}
local function B(over) return Merge(ns.Copy(over), BASE) end

ns.defaults = {
	global = {
		font = "Arial Narrow",
		fontOutline = "OUTLINE",
		borderColor = { r = 0, g = 0, b = 0, a = 1 },
		shadow = true,
		scale = 1,
		lockButtons = true,
		dialogs = true,              -- quest and gossip windows in Optix style
		characterSkin = true,        -- the character window (C) in Optix style
		windowSkin = true,           -- the game's other windows (spellbook, professions, talents...) in Optix style
		mountGear = true,            -- swap gear sets when you mount and get off
		mountSet = "Riding",
		groundSet = "Default",
		moveKey = "CTRL",            -- hold it and drag to move a spell; clicks do nothing while it is held
		stancePaging = true,
		rangeIndicator = "BOTH",
		rangeColor = { r = 0.85, g = 0.22, b = 0.22 },
		rangeHotkeyColor = { r = 1.00, g = 0.25, b = 0.25 },
		hotkeyColor = { r = 0.90, g = 0.90, b = 0.92 },
		manaColor = { r = 0.35, g = 0.50, b = 1.00 },
		unusableColor = { r = 0.40, g = 0.40, b = 0.42 },
		procGlow = true,
		procColor = { r = 1.00, g = 0.82, b = 0.25 },
		procSound = true,
		-- DoT tracking on action buttons
		dotTrack = true, plateMarks = true, dotGlow = true, dotTimer = true, dotWarn = 3,
		dotColor = { r = 0.72, g = 0.42, b = 1.00 }, dotExtra = "", dotLearned = {}, dotTick = {},
		texture = "Optix Smooth",
		minimap = { enabled = true, scale = 1, coords = true, clock = true, buttons = "ALWAYS" },
		hideBlizzard = { actionbars = true, stance = true, pet = true, tracking = true, micro = true, bags = true },
	},
	bars = {
		bar1 = B({ point = { "BOTTOM", "BOTTOM", 0, 24 } }),
		bar2 = B({ point = { "BOTTOM", "BOTTOM", 0, 68 } }),
		bar3 = B({ point = { "BOTTOM", "BOTTOM", 0, 112 } }),
		bar4 = B({ perRow = 1, point = { "RIGHT", "RIGHT", -12, 0 } }),
		bar5 = B({ perRow = 1, point = { "RIGHT", "RIGHT", -58, 0 } }),
		bar6 = B({ enabled = false, point = { "BOTTOM", "BOTTOM", 0, 156 } }),
		pet = B({ buttons = 10, perRow = 10, size = 30, spacing = 3, point = { "BOTTOM", "BOTTOM", 0, 160 } }),
		stance = B({ buttons = 10, perRow = 10, size = 30, spacing = 3, point = { "BOTTOM", "BOTTOM", -240, 160 } }),
		micro = B({ size = 26, spacing = 2, perRow = 14, hotkeys = false, cooldownText = false, iconStyle = "OPTIX",
			point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -222, 4 } }),
		bags = B({ size = 30, spacing = 3, perRow = 7, hotkeys = false, cooldownText = false,
			bagSlots = true, keyring = true, freeSlots = true, point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -8, 4 } }),
	},
	tracking = {
		xp = { enabled = true, width = 500, height = 9, scale = 1, alpha = 1, fade = false, fadeAlpha = 0.25,
			text = "MOUSEOVER", format = "cur_max_pct", rested = true, textSize = 10, ticks = true,
			visibility = "ALWAYS", point = { "BOTTOM", "BOTTOM", 0, 12 } },
		rep = { enabled = true, width = 500, height = 9, scale = 1, alpha = 1, fade = false, fadeAlpha = 0.25,
			text = "MOUSEOVER", format = "full", textSize = 10, ticks = false,
			visibility = "ALWAYS", point = { "BOTTOM", "BOTTOM", 0, 1 } },
		petxp = { enabled = true, width = 336, height = 6, scale = 1, alpha = 1, fade = false, fadeAlpha = 0.25,
			text = "MOUSEOVER", format = "cur_max_pct", textSize = 9, ticks = false,
			visibility = "ALWAYS", point = { "BOTTOM", "BOTTOM", 0, 196 } },
	},
}

---------------------------------------------------------------------------
-- Database and profiles
---------------------------------------------------------------------------
function ns:InitDB()
	-- first run after the rename from Lumen: take over its saved settings
	if OptixBarsDB == nil and type(_G.LumenBarsDB) == "table" then OptixBarsDB = _G.LumenBarsDB end
	OptixBarsDB = OptixBarsDB or {}
	local db = OptixBarsDB
	db.profiles = db.profiles or {}
	db.chars = db.chars or {}
	self.charKey = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
	self:SetProfile(db.chars[self.charKey] or "Default", true)
end

function ns:SetProfile(name, silent)
	local db = OptixBarsDB
	db.profiles[name] = db.profiles[name] or {}
	Merge(db.profiles[name], self.defaults)
	db.chars[self.charKey] = name
	self.profileName = name
	self.db = db.profiles[name]
	if not silent then
		self:Refresh()
		if self.Options then self.Options:RefreshAll() end
	end
end

function ns:NewProfile(name)
	if not name or name == "" then return end
	if OptixBarsDB.profiles[name] then
		self.Print("A profile named '" .. name .. "' already exists.")
		return
	end
	OptixBarsDB.profiles[name] = ns.Copy(self.db)
	self:SetProfile(name)
end

function ns:ResetProfile()
	wipe(OptixBarsDB.profiles[self.profileName])
	self:SetProfile(self.profileName)
end

function ns:DeleteProfile(name)
	if name == "Default" then return end
	OptixBarsDB.profiles[name] = nil
	for k, v in pairs(OptixBarsDB.chars) do
		if v == name then OptixBarsDB.chars[k] = "Default" end
	end
	if self.profileName == name then self:SetProfile("Default") end
end

function ns:ResetPositions()
	for key, d in pairs(self.defaults.bars) do
		self.db.bars[key].point = ns.Copy(d.point)
	end
	for key, d in pairs(self.defaults.tracking) do
		self.db.tracking[key].point = ns.Copy(d.point)
	end
	if self.Minimap then self.Minimap.ResetPosition() end
	self:Refresh()
end

---------------------------------------------------------------------------
-- Combat queue
---------------------------------------------------------------------------
ns.queue = {}
function ns:RunOOC(fn)
	if InCombatLockdown() then
		self.queue[#self.queue + 1] = fn
	else
		fn()
	end
end

---------------------------------------------------------------------------
-- Hide Blizzard bars (reparent + unregister). The vehicle/override bar,
-- leave-vehicle button, extra action button, micro menu, and bags stay.
---------------------------------------------------------------------------
local concealed = {}
local guard = {}

-- Makes a Blizzard frame invisible and inert WITHOUT running any of its Lua
-- handlers. Hide()/SetParent() would fire OnHide scripts from addon code,
-- marking Blizzard's bookkeeping as addon-touched ("tainted"); Edit Mode later
-- reads that and the game blocks it, blaming this addon. Alpha, mouse, and
-- event changes run no Blizzard code, so nothing gets tainted.
local function DisableMouse(f, depth)
	if depth > 8 or not f then return end
	if f.IsMouseEnabled and f.EnableMouse then
		local ok, on = pcall(f.IsMouseEnabled, f)
		if ok and on then pcall(f.EnableMouse, f, false) end
	end
	if f.EnableMouseWheel and f.IsMouseWheelEnabled then
		local ok, on = pcall(f.IsMouseWheelEnabled, f)
		if ok and on then pcall(f.EnableMouseWheel, f, false) end
	end
	if f.GetChildren then
		for _, child in ipairs({ f:GetChildren() }) do DisableMouse(child, depth + 1) end
	end
end

-- Keeps a frame fully transparent even if Blizzard changes its alpha later.
function ns.KeepTransparent(frame)
	if not frame then return end
	pcall(frame.SetAlpha, frame, 0)
	if not concealed[frame] and hooksecurefunc then
		concealed[frame] = true
		hooksecurefunc(frame, "SetAlpha", function(self, a)
			if guard[self] or a == 0 then return end
			guard[self] = true
			self:SetAlpha(0)
			guard[self] = nil
		end)
	end
end

local function Kill(frame)
	if not frame then return end
	pcall(frame.UnregisterAllEvents, frame)
	pcall(frame.SetAlpha, frame, 0)
	DisableMouse(frame, 0)
	if not concealed[frame] and hooksecurefunc then
		concealed[frame] = true
		hooksecurefunc(frame, "SetAlpha", function(self, a)
			if guard[self] or a == 0 then return end
			guard[self] = true
			self:SetAlpha(0)
			guard[self] = nil
		end)
	end
end

function ns:HideBlizzard()
	local hb = self.db.global.hideBlizzard
	if hb.actionbars then
		for _, n in ipairs({ "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
			"MultiBarLeft", "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7", "PossessActionBar" }) do
			Kill(_G[n])
		end
		for i = 1, 12 do
			local b = _G["ActionButton" .. i]
			if b then DisableMouse(b, 0) end
		end
	end
	if hb.stance then Kill(StanceBar) end
	if hb.pet then Kill(PetActionBar) end
	if hb.micro then
		Kill(MicroMenuContainer)
		Kill(MicroMenu)
	end
	if hb.bags then
		Kill(BagsBar)
		Kill(BagBarExpandToggle)
		-- the keyring may live outside BagsBar; hide it unless Optix has adopted it
		local p = KeyRingButton and KeyRingButton:GetParent()
		if KeyRingButton and not (p and p.optixBar) then Kill(KeyRingButton) end
	end
	if hb.tracking then
		Kill(StatusTrackingBarManager)
		Kill(MainStatusTrackingBarContainer)
		Kill(SecondaryStatusTrackingBarContainer)
	end
end

---------------------------------------------------------------------------
-- Lifecycle
---------------------------------------------------------------------------
local core = CreateFrame("Frame")
core:RegisterEvent("ADDON_LOADED")
core:RegisterEvent("PLAYER_LOGIN")
core:RegisterEvent("PLAYER_REGEN_ENABLED")
core:RegisterEvent("PLAYER_REGEN_DISABLED")
core:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		ns:InitDB()
	elseif event == "PLAYER_LOGIN" then
		if root:Conflict() then return end
		ns:RunOOC(function()
			ns:HideBlizzard()
			ns:SpawnAll()
			ns:Refresh()
		end)
	elseif event == "PLAYER_REGEN_DISABLED" then
		if ns.unlocked then
			ns:Lock()
			ns.Print("Bars locked for combat.")
		end
		if ns.bindMode then ns:SetBindMode(false) end
	elseif event == "PLAYER_REGEN_ENABLED" then
		local q = ns.queue
		ns.queue = {}
		for _, fn in ipairs(q) do fn() end
		if ns.needsRefresh then
			ns.needsRefresh = nil
			ns:Refresh()
		end
	end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_OPTIXBARS1 = "/optixbars"
SlashCmdList.OPTIXBARS = function(msg)
	msg = strtrim((msg or ""):lower())
	if msg == "unlock" or msg == "move" then
		ns:Unlock()
	elseif msg == "lock" then
		ns:Lock()
	elseif msg == "kb" or msg == "bind" or msg == "keybind" then
		ns:SetBindMode(not ns.bindMode)
	elseif msg == "reset" then
		ns:ResetPositions()
		ns.Print("Positions reset.")
	elseif msg == "help" then
		ns.Print("/optix bars | /optix unlock | /optix lock | /optix kb | /optix reset")
	else
		root:OpenModule("Bars")
	end
end
