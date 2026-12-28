-- Optix DPS - Warrior: the module (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local DPS = _G.OptixDPS
local Read, IsSecret = DPS.Read, DPS.IsSecret
local State = DPS.State

local function PlayerAura(name)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
	local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
	if not ok or IsSecret(a) then return nil end
	return a and true or false
end

-- the game says this spell can be used right now (reactive abilities such as
-- Overpower, Execute, and Riposte); nil when the game won't say
local function Usable(name)
	local fn = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
	if not fn then return nil end
	local ok, usable = pcall(fn, name)
	if not ok or IsSecret(usable) then return nil end
	return usable and true or false
end

local function Since(spell)
	local t = State.lastCast[spell]
	return t and (GetTime() - t) or math.huge
end

-- the mob will live at least this many more seconds (unknown counts as yes)
local function Lives(S, secs)
	if S.ttk then return S.ttk - (S.t or 0) >= secs end
	if S.hpPct and not S.boss and S.hpPct < 0.2 then return false end
	return true
end

local function BaseSnapshot(S)
	local cls = Read(UnitClassification, "target")
	S.elite = cls == "elite" or cls == "rareelite" or cls == "worldboss"
	S.grouped = (IsInGroup and Read(IsInGroup)) or false
	if DPS.PlayerHealth then
		S.myHpPct = DPS.PlayerHealth()
		S.manaPct = DPS.PlayerMana()
	end
	S.close = S.target and Read(CheckInteractDistance, "target", 3) and true or false
	S.creature = S.target and Read(UnitCreatureType, "target") or nil
	local B = DPS.Bars()
	local procs = {}
	for k, v in pairs(S.procs or {}) do procs[k] = v end
	if B and B.glowNames then for k, v in pairs(B.glowNames) do procs[k] = v end end
	S.procs = procs
end

local M = {
	title = "Warrior",
	specs = {},
	specOrder = { "arms", "fury" },
	treeNames = { "Arms", "Fury", "Protection" },
	builds = {},
}
ns.M = M
M.PlayerAura, M.Usable, M.Since, M.Lives = PlayerAura, Usable, Since, Lives

function M:DetectSpec()
	local T = DPS.Talents
	if T then
		if not T.stamp then T:Refresh() end
		if T:MainTree() == "Fury" then return "fury" end
	end
	return "arms"
end

M.options = {
	{ key = "heroic", label = "Heroic Strike threshold (Rage)", choices = {
		{ "60", "60 Rage (the guides' default)" },
		{ "40", "40 Rage (more aggressive)" },
		{ "80", "80 Rage (save Rage for big hits)" },
	} },
	{ key = "sunder", label = "Keep Sunder Armor stacked (when no other Warrior does)" },
	{ key = "reckless", label = "Reckless Swings while your health allows (Arms)" },
}
M.optionDefaults = { heroic = "60", sunder = false, reckless = true }
local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

local STANCE = { [1] = "battle", [2] = "defensive", [3] = "berserker" }

function M:Snapshot(S)
	BaseSnapshot(S)
	S.rage = Read(UnitPower, "player", 1) or 0
	S.stance = STANCE[Read(GetShapeshiftForm) or 0]
	local bs = PlayerAura("Battle Shout")
	if bs == nil then bs = Since("Battle Shout") < 170 end
	S.shout = bs
	S.overpower = S.procs["Overpower"] or Usable("Overpower") == true
	S.giant = S.creature == "Giant" or S.creature == "Dragonkin"
end

function M:Checks(S)
	local out = {}
	if State.Known("Battle Shout") and PlayerAura("Battle Shout") == false then
		out[#out + 1] = { spell = "Battle Shout", title = "Battle Shout is missing", text = "Battle Shout: more attack power for 3 minutes." }
	end
	return out
end

function M:OnActivate()
	local cd = State.cdLength
	cd["Mortal Strike"] = 6
	cd["Bloodthirst"] = 6
	cd["Whirlwind"] = 10
	cd["Overpower"] = 5
	cd["Slam"] = 10
	cd["Spearing Strike"] = 6
	cd["Reckless Swings"] = 10
	cd["Sweeping Strikes"] = 30
	cd["Thunder Clap"] = 4
	cd["Bloodrage"] = 60
	cd["Charge"] = 15
	cd["Recklessness"] = 1800
	cd["Death Wish"] = 180
	cd["Berserker Rage"] = 30
	cd["Pummel"] = 10
	local B = DPS.Bars()
	if B and B.TrackExtra then
		B:TrackExtra("Rend", 21)
		B:TrackExtra("Sunder Armor", 30)
		B:TrackExtra("Thunder Clap", 30)
		B:TrackExtra("Demoralizing Shout", 30)
	end
end

DPS:RegisterClass("WARRIOR", M)
