-- Optix DPS - Rogue: the module (WoW Forever, patch 1.60.1)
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
	title = "Rogue",
	specs = {},
	specOrder = { "combat" },
	treeNames = { "Assassination", "Combat", "Subtlety" },
	builds = {},
}
ns.M = M
M.PlayerAura, M.Usable, M.Since, M.Lives = PlayerAura, Usable, Since, Lives

function M:DetectSpec() return "combat" end

M.options = {
	{ key = "opener", label = "Opener from Stealth", choices = {
		{ "Cheap Shot", "Cheap Shot (a stun, safest while leveling)" },
		{ "Garrote", "Garrote (on mobs that live long enough)" },
		{ "Ambush", "Ambush (with a dagger, from behind)" },
	} },
	{ key = "flurry", label = "Blade Flurry on single targets too (for the attack speed)" },
}
M.optionDefaults = { opener = "Cheap Shot", flurry = false }
local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

-- Slice and Dice: the buff when the game shows it, otherwise your last cast
-- (6 seconds plus 3 per combo point, before talents)
M.snd = { t = 0, len = 0 }
M.lastCombo = 0

function M:Snapshot(S)
	BaseSnapshot(S)
	S.energy = Read(UnitPower, "player", 3)
	S.energyMax = Read(UnitPowerMax, "player", 3) or 100
	S.combo = Read(UnitPower, "player", 4)
	if S.combo == nil and GetComboPoints then S.combo = Read(GetComboPoints, "player", "target") end
	if S.combo then M.lastCombo = S.combo end
	S.stealthed = (Read(IsStealthed) and true) or false
	local left = M.snd.t + M.snd.len - GetTime()
	local a = PlayerAura("Slice and Dice")
	if a == false then left = 0 end
	S.sndLeft = math.max(0, left)
end


function M:Checks(S)
	local out = {}
	if GetWeaponEnchantInfo then
		local ok, mh, _, _, _, oh = pcall(GetWeaponEnchantInfo)
		if ok and not IsSecret(mh) then
			if not mh then out[#out + 1] = { spell = "Instant Poison", title = "No poison on your main hand", text = "Apply Instant Poison to your main hand." } end
			local off = GetInventoryItemID and Read(GetInventoryItemID, "player", 17)
			if off and not oh then out[#out + 1] = { spell = "Instant Poison", title = "No poison on your off-hand", text = "Apply a poison to your off-hand (Instant while leveling, Deadly at 60)." } end
		end
	end
	return out
end

function M:OnActivate()
	local cd = State.cdLength
	cd["Shank"] = 8
	cd["Blade Flurry"] = 120
	cd["Adrenaline Rush"] = 300
	cd["Riposte"] = 6
	cd["Kick"] = 10
	cd["Gouge"] = 10
	cd["Kidney Shot"] = 20
	cd["Evasion"] = 300
	cd["Sprint"] = 300
	cd["Vanish"] = 300
	cd["Cold Blood"] = 180
	local B = DPS.Bars()
	if B and B.OnCast and not self.hooked then
		self.hooked = true
		B:OnCast(function(name)
			if name == "Slice and Dice" then
				M.snd.t, M.snd.len = GetTime(), 6 + 3 * math.max(1, M.lastCombo or 1)
			end
		end)
	end
end

DPS:RegisterClass("ROGUE", M)
