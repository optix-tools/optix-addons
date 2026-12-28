-- Optix Unit Frames: core (database, profiles, media, secret-value helpers, slash commands)
local ADDON, root = ...
root.UF = root.UF or {}
local ns = root.UF
ns.root = root
_G.OptixUF = ns

ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.version = (GetMeta and GetMeta(ADDON, "Version")) or "1.0.0"

function ns.Print(...)
	print("|cff5cabffOptix|r:", ...)
end

---------------------------------------------------------------------------
-- Midnight (12.0+) secret values
-- In restricted content (raids, M+, rated PvP) many unit APIs return "secret"
-- values. We may hand them to widgets (StatusBar:SetValue, FontString:SetText,
-- SetFormattedText, Texture:SetTexture, ...) but must never compare, do math
-- on, index tables with, or test them for truthiness. Every branch in this
-- addon goes through these helpers first.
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
	if issecretvalue then
		return issecretvalue(v) == true
	end
	return false
end
local IsSecret = ns.IsSecret

-- Calls fn(...) and returns its first result only if it is readable.
function ns.Bool(fn, ...)
	if not fn then return nil end
	local ok, v = pcall(fn, ...)
	if not ok or IsSecret(v) then return nil end
	return v
end

-- True if v is a secret, or a non-nil plain value.
function ns.Has(v)
	return IsSecret(v) or v ~= nil
end

function ns.Exists(unit)
	local ok, v = pcall(UnitExists, unit)
	if not ok then return false end
	if IsSecret(v) then return true end
	return v and true or false
end

function ns.Abbr(v)
	if AbbreviateNumbers then
		return AbbreviateNumbers(v)
	end
	if IsSecret(v) or type(v) ~= "number" then return v end
	if v >= 1e9 then return string.format("%.2fB", v / 1e9)
	elseif v >= 1e6 then return string.format("%.1fM", v / 1e6)
	elseif v >= 1e4 then return string.format("%.0fK", v / 1e3)
	elseif v >= 1e3 then return string.format("%.1fK", v / 1e3) end
	return tostring(math.floor(v + 0.5))
end

function ns.ClassToken(unit)
	local ok, _, class = pcall(UnitClass, unit)
	if ok and not IsSecret(class) and class then return class end
end

function ns.ClassColor(unit, token)
	local class = token or ns.ClassToken(unit)
	if class then
		local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
		if c then return c.r, c.g, c.b end
	end
end

-- Health/percent curves (12.0 API). Created once; nil on clients without them.
function ns:InitCurves()
	if CurveConstants and CurveConstants.ScaleTo100 then
		self.Curve100 = CurveConstants.ScaleTo100
	elseif C_CurveUtil and C_CurveUtil.CreateCurve then
		pcall(function()
			local c = C_CurveUtil.CreateCurve()
			if Enum.LuaCurveType and c.SetType then c:SetType(Enum.LuaCurveType.Linear) end
			c:AddPoint(0, 0)
			c:AddPoint(1, 100)
			self.Curve100 = c
		end)
	end
	if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor then
		pcall(function()
			local c = C_CurveUtil.CreateColorCurve()
			if Enum.LuaCurveType and c.SetType then c:SetType(Enum.LuaCurveType.Linear) end
			c:AddPoint(0.0, CreateColor(0.85, 0.16, 0.16))
			c:AddPoint(0.5, CreateColor(0.95, 0.80, 0.18))
			c:AddPoint(1.0, CreateColor(0.22, 0.80, 0.32))
			self.ColorCurve = c
		end)
	end
end

function ns.Gradient(p)
	if p < 0 then p = 0 elseif p > 1 then p = 1 end
	if p < 0.5 then
		local t = p * 2
		return 0.85 + 0.10 * t, 0.16 + 0.64 * t, 0.16 + 0.02 * t
	end
	local t = (p - 0.5) * 2
	return 0.95 - 0.73 * t, 0.80, 0.18 + 0.14 * t
end

---------------------------------------------------------------------------
-- Media
---------------------------------------------------------------------------
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
ns.LSM = LSM

local TEXTURES = {
	{ "Optix Smooth", ns.MEDIA .. "Smooth" },
	{ "Optix Glass", ns.MEDIA .. "Glass" },
	{ "Optix Flat", "Interface\\Buttons\\WHITE8x8" },
	{ "Blizzard", "Interface\\TargetingFrame\\UI-StatusBar" },
	{ "Blizzard Raid", "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
}
local FONTS = {
	{ "Arial Narrow", "Fonts\\ARIALN.TTF" },
	{ "Friz Quadrata TT", "Fonts\\FRIZQT__.TTF" },
	{ "Morpheus", "Fonts\\MORPHEUS.TTF" },
	{ "Skurri", "Fonts\\SKURRI.TTF" },
}

if LSM then
	for _, t in ipairs(TEXTURES) do LSM:Register("statusbar", t[1], t[2]) end
	for _, f in ipairs(FONTS) do LSM:Register("font", f[1], f[2]) end
end

local function Lookup(list, name)
	for _, t in ipairs(list) do
		if t[1] == name then return t[2] end
	end
	return list[1][2]
end

function ns:TexturePath(name)
	if LSM then
		local p = LSM:Fetch("statusbar", name, true)
		if p then return p end
	end
	return Lookup(TEXTURES, name)
end

function ns:FontPath(name)
	if LSM then
		local p = LSM:Fetch("font", name, true)
		if p then return p end
	end
	return Lookup(FONTS, name)
end

function ns:Texture() return self:TexturePath(self.db.global.texture) end
function ns:Font() return self:FontPath(self.db.global.font) end

-- Returns {value=, text=, path=} items for the options dropdowns.
function ns:MediaList(kind)
	local out = {}
	if LSM then
		local lsmKind = kind == "texture" and "statusbar" or "font"
		for _, name in ipairs(LSM:List(lsmKind)) do
			out[#out + 1] = { value = name, text = name, path = LSM:Fetch(lsmKind, name) }
		end
	else
		for _, t in ipairs(kind == "texture" and TEXTURES or FONTS) do
			out[#out + 1] = { value = t[1], text = t[1], path = t[2] }
		end
	end
	return out
end

function ns:SetFont(fs, size)
	local g = self.db.global
	local flags = g.fontOutline
	if flags == "NONE" then flags = "" end
	fs:SetFont(self:Font(), size or 12, flags)
	if g.fontShadow then
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 0.9)
	else
		fs:SetShadowOffset(0, 0)
	end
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
	width = 220, height = 44, scale = 1,
	point = { "CENTER", "CENTER", 0, 0 },
	tooltip = "ALWAYS",
	health = { text = "cur_pct", textSize = 12 },
	power = { enabled = true, height = 8, text = "none", textSize = 10 },
	name = { enabled = true, size = 13, classColor = false, level = true },
	portrait = { style = "3D", side = "LEFT" },
	castbar = {
		enabled = false, height = 18, icon = true, time = true, ticks = true,
		detached = false, width = 240, point = { "CENTER", "CENTER", 0, -200 }, textSize = 0,
	},
	buffs = { enabled = false, size = 22, max = 16, perRow = 8, spacing = 3, nudge = 0,
		position = "BOTTOM", growth = "RIGHT", onlyMine = false, dispellable = false, fit = true,
		showTimer = true, timerSize = 0, countSize = 0, timerPos = "CENTER", timerOutline = "OUTLINE" },
	debuffs = { enabled = false, size = 26, max = 8, perRow = 8, spacing = 3, nudge = 0,
		position = "TOP", growth = "RIGHT", onlyMine = false, dispellable = false, fit = true,
		showTimer = true, timerSize = 0, countSize = 0, timerPos = "CENTER", timerOutline = "OUTLINE" },
	indicators = { raidIcon = true, leader = true, combat = false, resting = false, role = false },
	spacing = 10, growth = "DOWN", showInRaid = false,
}

local function U(over)
	return Merge(ns.Copy(over), BASE)
end

ns.defaults = {
	global = {
		texture = "Optix Smooth",
		font = "Arial Narrow",
		fontOutline = "NONE",
		fontShadow = true,
		healthColor = "class",
		customColor = { r = 0.22, g = 0.78, b = 0.42 },
		bgDarkness = 0.22,
		bgAlpha = 0.9,
		borderColor = { r = 0, g = 0, b = 0, a = 1 },
		shadow = true,
		scale = 1,
		shiftFocus = true,
		rangeFade = true,
		oorAlpha = 0.45,
		auraTimers = true,
		dispelColors = false,
		classPower = { enabled = true, height = 7 },
		frameAbove = true,
		dotForecast = true,
		dotForecastSkull = true,
		dotForecastColor = { r = 0.80, g = 0.60, b = 1.00 },
		dotForecastKill = { r = 1.00, g = 0.82, b = 0.20 },
		lead = {
			enabled = true, inParty = true, collapsed = false, channel = "RAID_WARNING", pull = 10,
			point = { "TOPLEFT", "TOPLEFT", 770, -480 },
			messages = { "Pull in 10, get ready", "Stack on me", "Spread out", "Wait for mana", "Buff up please", "Loot after the fight" },
		},
		hideBlizzard = { player = true, target = true, focus = true, pet = true, party = true, raid = true, boss = true, castbar = true },
	},
	units = {
		player = U({
			width = 240, height = 48, point = { "CENTER", "CENTER", -300, -160 },
			power = { text = "cur" },
			buffs = { enabled = true, position = "TOP" },
			debuffs = { enabled = true, position = "BOTTOM" },
			castbar = { enabled = true, detached = true, width = 280, height = 22, point = { "CENTER", "CENTER", 0, -240 } },
			indicators = { combat = true, resting = true },
			combatBorder = { enabled = true, color = { r = 1, g = 0.13, b = 0.13 }, size = 2, glow = true, pulse = false },
		}),
		target = U({
			width = 240, height = 48, point = { "CENTER", "CENTER", 300, -160 },
			name = { classColor = true },
			castbar = { enabled = true, height = 18, point = { "CENTER", "CENTER", 300, -100 } },
			buffs = { enabled = true, position = "TOP" },
			debuffs = { enabled = true, position = "BOTTOM" },
		}),
		targettarget = U({
			width = 130, height = 26, point = { "CENTER", "CENTER", 505, -148 },
			health = { text = "pct", textSize = 11 },
			power = { enabled = false },
			name = { size = 11, level = false },
			portrait = { style = "NONE" },
			debuffs = { enabled = true, position = "BOTTOM", size = 20, max = 6, perRow = 6 },
		}),
		focus = U({
			width = 190, height = 38, point = { "CENTER", "CENTER", -480, 40 },
			name = { size = 12 },
			castbar = { enabled = true, height = 14, point = { "CENTER", "CENTER", -480, 0 } },
			debuffs = { enabled = true, onlyMine = true, size = 22, max = 6 },
		}),
		pet = U({
			width = 240, height = 48, point = { "CENTER", "CENTER", -300, -218 },
			power = { text = "cur" },
			buffs = { enabled = true, position = "BOTTOM", size = 20, max = 10, perRow = 10 },
			debuffs = { enabled = true, position = "RIGHT", size = 24, max = 6, perRow = 3 },
		}),
		party = U({
			width = 190, height = 40, point = { "TOPLEFT", "TOPLEFT", 30, -260 },
			spacing = 14,
			name = { size = 12, classColor = false },
			health = { text = "pct" },
			debuffs = { enabled = true, position = "RIGHT", size = 24, max = 4, perRow = 4 },
			indicators = { role = true },
		}),
		raid = U({
			width = 84, height = 36, point = { "TOPLEFT", "TOPLEFT", 30, -480 },
			tooltip = "OOC", spacing = 3, groupSpacing = 8, growth = "DOWN", groupLabels = true,
			health = { text = "none", textSize = 10 },
			power = { enabled = true, height = 3, text = "none" },
			name = { size = 10, classColor = false, level = false },
			portrait = { style = "NONE" },
			castbar = { enabled = false, height = 8 },
			debuffs = { enabled = true, dispellable = true, position = "INSIDE", size = 13, max = 2, perRow = 2,
				spacing = 1, fit = false, showTimer = false },
			indicators = { role = true },
			-- each raid group has its own mover; these are their starting spots, side by side
			groupPoints = {
				{ "TOPLEFT", "TOPLEFT", 30, -480 }, { "TOPLEFT", "TOPLEFT", 122, -480 },
				{ "TOPLEFT", "TOPLEFT", 214, -480 }, { "TOPLEFT", "TOPLEFT", 306, -480 },
				{ "TOPLEFT", "TOPLEFT", 398, -480 }, { "TOPLEFT", "TOPLEFT", 490, -480 },
				{ "TOPLEFT", "TOPLEFT", 582, -480 }, { "TOPLEFT", "TOPLEFT", 674, -480 },
			},
		}),
		enemies = U({
			width = 190, height = 24, point = { "CENTER", "CENTER", 560, 140 },
			tooltip = "OOC", spacing = 4, growth = "DOWN", maxShown = 8, highlightTarget = true,
			health = { text = "pct", textSize = 11 },
			power = { enabled = false },
			name = { size = 11 },
			portrait = { style = "NONE" },
			castbar = { enabled = false, height = 8 },
			indicators = { leader = false },
			debuffs = { enabled = true, onlyMine = true, position = "RIGHT", size = 24, max = 6, perRow = 6, fit = false, spacing = 2 },
		}),
		boss = U({
			width = 200, height = 38, point = { "RIGHT", "RIGHT", -140, 120 },
			spacing = 26,
			health = { text = "pct" },
			portrait = { style = "NONE" },
			castbar = { enabled = true, height = 12 },
			debuffs = { enabled = true, onlyMine = true, position = "LEFT", size = 26, max = 4, perRow = 4 },
		}),
	},
}

---------------------------------------------------------------------------
-- Database and profiles
---------------------------------------------------------------------------
function ns:InitDB()
	-- first run after the rename from Lumen: take over its saved settings
	if OptixUFDB == nil and type(_G.LumenUFDB) == "table" then OptixUFDB = _G.LumenUFDB end
	OptixUFDB = OptixUFDB or {}
	local db = OptixUFDB
	db.profiles = db.profiles or {}
	db.chars = db.chars or {}
	self.charKey = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
	self:SetProfile(db.chars[self.charKey] or "Default", true)
end

function ns:SetProfile(name, silent)
	local db = OptixUFDB
	db.profiles[name] = db.profiles[name] or {}
	Merge(db.profiles[name], self.defaults)
	db.chars[self.charKey] = name
	self.profileName = name
	self.db = db.profiles[name]
	self:Migrate(self.db)
	if not silent then
		self:Refresh()
		if self.Options then self.Options:RefreshAll() end
	end
end

-- One-time layout updates applied to existing profiles.
function ns:Migrate(p)
	p.migrations = p.migrations or {}
	if not p.migrations.raidIcons1 then
		-- raid debuffs: smaller and fewer, so the health bar stays readable
		local d = p.units.raid and p.units.raid.debuffs
		if d and d.size == 16 and d.max == 3 then d.size, d.max, d.perRow = 13, 2, 2 end
		p.migrations.raidIcons1 = true
	end
	if not p.migrations.auraSides1 then
		-- player and target: buffs above, debuffs below, identical spacing
		for _, key in ipairs({ "player", "target" }) do
			local u = p.units[key]
			u.buffs.enabled, u.buffs.position, u.buffs.nudge = true, "TOP", 0
			u.debuffs.enabled, u.debuffs.position, u.debuffs.nudge = true, "BOTTOM", 0
		end
		p.migrations.auraSides1 = true
	end
end

function ns:NewProfile(name)
	if not name or name == "" then return end
	if OptixUFDB.profiles[name] then
		self.Print("A profile named '" .. name .. "' already exists.")
		return
	end
	OptixUFDB.profiles[name] = ns.Copy(self.db)
	self:SetProfile(name)
end

function ns:ResetProfile()
	local t = OptixUFDB.profiles[self.profileName]
	wipe(t)
	self:SetProfile(self.profileName)
end

function ns:DeleteProfile(name)
	if name == "Default" then return end
	OptixUFDB.profiles[name] = nil
	for k, v in pairs(OptixUFDB.chars) do
		if v == name then OptixUFDB.chars[k] = "Default" end
	end
	if self.profileName == name then self:SetProfile("Default") end
end

function ns:MatchPlayer(key)
	local src, dst = self.db.units.player, self.db.units[key]
	dst.width, dst.height, dst.scale = src.width, src.height, src.scale
	dst.power.enabled, dst.power.height, dst.power.textSize = src.power.enabled, src.power.height, src.power.textSize
	dst.portrait.style, dst.portrait.side = src.portrait.style, src.portrait.side
	dst.health.textSize = src.health.textSize
	dst.name.size, dst.name.level = src.name.size, src.name.level
	local p = src.point
	dst.point = { p[1], p[2], p[3], p[4] - src.height - 10 }
	self:Refresh(key)
end

function ns:ResetPositions()
	for key, d in pairs(self.defaults.units) do
		local u = self.db.units[key]
		u.point = ns.Copy(d.point)
		u.castbar.point = ns.Copy(d.castbar.point)
		if d.groupPoints then u.groupPoints = ns.Copy(d.groupPoints) end
	end
	self.db.global.lead.point = ns.Copy(self.defaults.global.lead.point)
	if self.Lead then self.Lead.Refresh() end
	self:Refresh()
end

---------------------------------------------------------------------------
-- Combat-safe queue: secure frames can't be resized/moved/shown in combat.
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
-- Hide Blizzard frames (reparent + unregister; same approach oUF uses)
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
	if hb.player then Kill(PlayerFrame) end
	if hb.target then Kill(TargetFrame); Kill(ComboFrame) end
	if hb.focus then Kill(FocusFrame) end
	if hb.pet then Kill(PetFrame) end
	if hb.party then
		Kill(PartyFrame)
		for i = 1, 4 do Kill(_G["PartyMemberFrame" .. i]) end
	end
	if hb.raid then
		-- the raid frames themselves; the raid manager tab (markers, ready check) stays
		Kill(CompactRaidFrameContainer)
	end
	if hb.boss then
		Kill(BossTargetFrameContainer)
		for i = 1, 5 do Kill(_G["Boss" .. i .. "TargetFrame"]) end
	end
	if hb.castbar then
		Kill(PlayerCastingBarFrame); Kill(CastingBarFrame); Kill(PetCastingBarFrame)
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
		ns:InitCurves()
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
			ns.Print("Frames locked for combat.")
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		local q = ns.queue
		ns.queue = {}
		for _, fn in ipairs(q) do fn() end
		if ns.needsRefresh then
			ns.needsRefresh = nil
			ns:Refresh()
		elseif ns.needsRaidLayout then
			ns:LayoutRaid()
		end
	end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_OPTIXUF1 = "/optixuf"
SlashCmdList.OPTIXUF = function(msg)
	msg = strtrim((msg or ""):lower())
	if msg == "unlock" or msg == "move" then
		ns:Unlock()
	elseif msg == "lock" then
		ns:Lock()
	elseif msg == "test" then
		ns:ToggleTest()
	elseif msg == "reset" then
		ns:ResetPositions()
		ns.Print("Positions reset.")
	elseif msg == "debug" then
		ns:DebugAuras()
	elseif msg == "help" then
		ns.Print("/optix | /optix unlock | /optix lock | /optix test | /optix reset | /optix debug")
	else
		root:OpenModule("UF")
	end
end
