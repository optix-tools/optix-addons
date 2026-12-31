-- Optix DPS: core
-- A suggestion engine, not a bot: it shows the spell that does the most
-- damage next (on your Optix bars and in a small movable box), explains why,
-- keeps your talent build on track, and checks your buffs and pet before a
-- fight. Every cast is still your own key press.
--
-- Each class lives in its own module addon (OptixDPS_<Class>), loaded only
-- on that class. A module registers itself with:
--   OptixDPS:RegisterClass("WARLOCK", module)
-- and provides specs (rotations as priority lists), talent builds, and checks.
local ADDON, ns = ...
local DPS = {}
_G.OptixDPS = DPS
ns.DPS = DPS
DPS.ns = ns
DPS.version = "0.2.5"

local function IsSecret(v)
	return issecretvalue and issecretvalue(v) or false
end
DPS.IsSecret = IsSecret

-- read a value through pcall; secret or failing values come back as nil
function DPS.Read(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if not r[1] then return nil end
	for i = 2, #r do if IsSecret(r[i]) then r[i] = nil end end
	return unpack(r, 2, table.maxn(r))
end

function DPS.Optix() return rawget(_G, "Optix") end

-- your own health or mana as 0..1, trying every way WoW Forever might allow
-- in combat; returns the fraction and which function answered (nil, "hidden")
local function Frac(cur, mx) if cur and mx and mx > 0 then return cur / mx end end
local function Pct(v) if type(v) == "number" then return v > 1.0001 and v / 100 or v end end
function DPS.PlayerHealth()
	local f = Frac(DPS.Read(UnitHealth, "player"), DPS.Read(UnitHealthMax, "player"))
	if f then return f, "UnitHealth" end
	if UnitHealthPercent then
		f = Pct(DPS.Read(UnitHealthPercent, "player", false))
		if f then return f, "UnitHealthPercent" end
	end
	if UnitHealthMissing then
		local miss, mx = DPS.Read(UnitHealthMissing, "player", false), DPS.Read(UnitHealthMax, "player")
		if miss and mx and mx > 0 then return 1 - miss / mx, "UnitHealthMissing" end
	end
	return nil, "hidden"
end
function DPS.PlayerMana()
	local f = Frac(DPS.Read(UnitPower, "player", 0), DPS.Read(UnitPowerMax, "player", 0))
	if f then return f, "UnitPower" end
	if UnitPowerPercent then
		f = Pct(DPS.Read(UnitPowerPercent, "player", 0, false))
		if f then return f, "UnitPowerPercent" end
	end
	return nil, "hidden"
end

function DPS.Bars()
	local O = rawget(_G, "Optix")
	return O and O.Bars
end

function DPS:Print(fmt, ...)
	print("|cff5cabffOptix DPS|r: " .. (select("#", ...) > 0 and string.format(fmt, ...) or fmt))
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
DPS.defaults = {
	enabled = true,
	showBox = true,         -- the next-spell box
	boxQueue = 3,           -- spells shown (1 to 3)
	boxScale = 1,
	boxLocked = false,
	boxPoint = nil,
	showReason = false,     -- why this spell, under the box (the tooltip always says)
	boxFrame = true,        -- a dark frame around the box
	showKeys = true,        -- keybind on the icons
	barGlow = true,         -- highlight the next spell on Optix bars
	onlyInCombat = false,   -- hide the box out of combat (still shows with a hostile target)
	checklist = true,       -- pre-fight checks (buffs, pet, stones)
	talentReminder = true,  -- chat reminder when you have a talent point
	aoe = "auto",           -- auto | off: area spells when 3+ enemies are in the fight
	skipDying = true,       -- don't suggest new DoTs on a mob your DoTs will kill
	beat = false,           -- the rhythm lane under the box (off until you turn it on)
	beatSound = false,      -- a soft click on each beat, in combat
	raidCheck = "raid",     -- raid buff check: "raid", "group" (raids and dungeons), or "off"
	raidRole = "auto",      -- auto | caster | healer | melee | ranged | tank
	raidFood = true,        -- count a food buff
	raidWeapon = true,      -- count a weapon oil or stone
	raidLocked = false,
}

DPS.charDefaults = {
	spec = "auto",          -- or a spec key from the class module
	build = {},             -- [spec] = build key
	disabled = {},          -- [spec] = { [rule id] = true } rules you turned off
	options = {},           -- class-module choices, such as which curse is yours
}

local function Merge(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			dst[k] = type(v) == "table" and Merge({}, v) or v
		elseif type(v) == "table" and type(dst[k]) == "table" then
			Merge(dst[k], v)
		end
	end
	return dst
end

function DPS:InitDB()
	OptixDPSDB = Merge(OptixDPSDB or {}, self.defaults)
	OptixDPSCharDB = Merge(OptixDPSCharDB or {}, self.charDefaults)
	-- 0.2.8: the explanation under the box is off now (it's in the box's tooltip)
	if not OptixDPSDB.migratedReason then
		OptixDPSDB.showReason = false
		OptixDPSDB.migratedReason = true
	end
	self.db, self.char = OptixDPSDB, OptixDPSCharDB
end

---------------------------------------------------------------------------
-- Class modules
---------------------------------------------------------------------------
DPS.modules = {}

function DPS:RegisterClass(class, module)
	self.modules[class] = module
	module.class = class
	if self.ready and class == self.class then self:Activate() end
end

local MODULE_ADDON = {
	WARLOCK = "OptixDPS_Warlock",
	MAGE = "OptixDPS_Mage",
	DRUID = "OptixDPS_Druid",
	HUNTER = "OptixDPS_Hunter",
	PALADIN = "OptixDPS_Paladin",
	PRIEST = "OptixDPS_Priest",
	ROGUE = "OptixDPS_Rogue",
	SHAMAN = "OptixDPS_Shaman",
	WARRIOR = "OptixDPS_Warrior",
}
DPS.MODULE_ADDON = MODULE_ADDON

function DPS:LoadModule()
	local name = MODULE_ADDON[self.class]
	if not name then return false end
	local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
	local ok, loaded, reason = pcall(load, name)
	if not ok or not loaded then
		self.moduleMissing = reason or "not installed"
		return false
	end
	return true
end

-- the active class module, spec, and build
function DPS:Module() return self.modules[self.class] end

function DPS:SpecKey()
	local m = self:Module()
	if not m then return nil end
	local chosen = self.char.spec
	if chosen and chosen ~= "auto" and m.specs[chosen] then return chosen end
	return (m.DetectSpec and m:DetectSpec()) or m.specOrder[1]
end

function DPS:Spec()
	local m = self:Module()
	local key = self:SpecKey()
	return key and m and m.specs[key], key
end

function DPS:Activate()
	local m = self:Module()
	if not m or self.active then return end
	self.active = true
	if self.State and self.State.HookOptix then self.State.HookOptix() end
	if m.OnActivate then pcall(m.OnActivate, m, self) end
	if self.Talents then self.Talents:Refresh() end
	if self.Display then self.Display:Create() end
	self:Print("%s module loaded. /optixdps for settings, rotations, and talents.", m.title or self.class)
end

---------------------------------------------------------------------------
-- Startup and commands
---------------------------------------------------------------------------
local E = CreateFrame("Frame")
E:RegisterEvent("ADDON_LOADED")
E:RegisterEvent("PLAYER_LOGIN")
E:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" and arg == ADDON then
		DPS:InitDB()
	elseif event == "PLAYER_LOGIN" then
		local _, class = UnitClass("player")
		DPS.class = class
		DPS.ready = true
		if not DPS.modules[class] then DPS:LoadModule() end
		if DPS.modules[class] then
			DPS:Activate()
		elseif MODULE_ADDON[class] then
			DPS:Print("install %s to get suggestions for your class.", MODULE_ADDON[class]:gsub("_", " - "))
		end
	end
end)

function OptixDPS_OnCompartmentClick()
	if DPS.Options then DPS.Options:Toggle() end
end

SLASH_OPTIXDPS1 = "/optixdps"
SLASH_OPTIXDPS2 = "/odps"
SlashCmdList.OPTIXDPS = function(msg)
	msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
	if msg == "" then
		if DPS.Options then DPS.Options:Toggle() end
	elseif msg == "lock" or msg == "unlock" then
		DPS.db.boxLocked = msg == "lock"
		if DPS.Display then DPS.Display:ApplySettings() end
		DPS:Print(msg == "lock" and "next-spell box locked." or "next-spell box unlocked: drag it where you want it.")
	elseif msg == "reset" then
		DPS.db.boxPoint = nil
		if DPS.Display then DPS.Display:ApplySettings() end
	elseif msg == "toggle" or msg == "on" or msg == "off" then
		if msg == "toggle" then DPS.db.enabled = not DPS.db.enabled else DPS.db.enabled = msg == "on" end
		DPS:Print("suggestions %s.", DPS.db.enabled and "on" or "off")
		if DPS.Engine then DPS.Engine:Tick() end
	elseif msg == "rhythm" then
		DPS.db.beat = not DPS.db.beat
		DPS:Print("rhythm lane %s.", DPS.db.beat and "on" or "off")
		if DPS.Engine then DPS.Engine:Tick() end
	elseif msg == "buffs" or msg == "raid" then
		if DPS.RaidBuffs then DPS.RaidBuffs:Toggle() end
	elseif msg == "talents" then
		if DPS.Options then DPS.Options:Show("talents") end
	elseif msg == "debug talents" then
		if DPS.Talents then DPS.Talents:Debug() end
	elseif msg:match("^report") or msg:match("^meter") then
		-- (the meter and its reports are in Optix itself)
		local MT = _G.Optix and _G.Optix.Meter
		if MT and MT.ReportSlash then MT.ReportSlash((msg:gsub("^%a+%s*", ""))) else DPS:Print("the meter report is part of Optix: install Optix to use it.") end
	elseif msg == "why" or msg == "debug" then
		if DPS.Engine then DPS.Engine:Explain() end
	else
		DPS:Print("/optixdps  settings  |  lock, unlock, reset  the next-spell box  |  toggle  suggestions on/off  |  rhythm  the rhythm lane on/off  |  buffs  the raid buff check  |  talents  your build  |  why  explain the current suggestion")
	end
end
