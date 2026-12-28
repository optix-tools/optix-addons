-- Optix DPS - Shaman: the module (WoW Forever, patch 1.60.1)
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
	title = "Shaman",
	specs = {},
	specOrder = { "enhancement", "elemental" },
	treeNames = { "Elemental Combat", "Enhancement", "Restoration" },
	builds = {},
}
ns.M = M
M.PlayerAura, M.Usable, M.Since, M.Lives = PlayerAura, Usable, Since, Lives

function M:DetectSpec()
	local T = DPS.Talents
	if T then
		if not T.stamp then T:Refresh() end
		local tree = T:MainTree()
		if tree == "Elemental Combat" or tree == "Elemental" then return "elemental" end
	end
	return "enhancement"
end

M.options = {
	{ key = "totems", label = "Suggest fire totems (Magma, Searing)",
		tip = "Turn off if you'd rather place totems yourself." },
	{ key = "cooldowns", label = "Rage of the Farseer and Lightning Mastery", choices = {
		{ "elite", "Elites, bosses, and packs" },
		{ "always", "Always, when ready" },
		{ "off", "Never (I'll use them myself)" },
	} },
}
M.optionDefaults = { totems = true, cooldowns = "elite" }
local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

function M:BigCooldowns(S)
	local c = Opt("cooldowns")
	if c == "off" then return false end
	if c == "always" then return true end
	return S.boss or S.elite or S.grouped or (S.enemies or 1) >= 3
end

-- your Fire totem (slot 1): out and its name, when the game says
local function FireTotem()
	if not GetTotemInfo then return nil end
	local ok, have, name = pcall(GetTotemInfo, 1)
	if not ok or IsSecret(have) then return nil end
	if not have or IsSecret(name) or name == "" then return false end
	return name
end

function M:Snapshot(S)
	BaseSnapshot(S)
	local t = FireTotem()
	if t == nil then
		-- the game won't say: trust your last Fire totem cast
		if Since("Magma Totem") < 20 then t = "Magma Totem" elseif Since("Searing Totem") < 30 then t = "Searing Totem" else t = false end
	end
	S.fireTotem = t
	-- Maelstrom Weapon at 5 stacks makes Lightning Bolt instant
	local lb = State.CastTime("Lightning Bolt")
	S.maelstrom = (lb == 0) or S.procs["Lightning Bolt"] or false
	S.clearcasting = PlayerAura("Clearcasting")
	local lm = PlayerAura("Lightning Mastery")
	if lm == nil then lm = Since("Lightning Mastery") < 15 end
	S.lightningMastery = lm
end

function M:Checks(S)
	local out = {}
	local K = State.Known
	if K("Lightning Shield") and PlayerAura("Lightning Shield") == false and PlayerAura("Water Shield") == false then
		out[#out + 1] = { spell = "Lightning Shield", title = "Lightning Shield is missing", text = "Cast Lightning Shield before the pull." }
	end
	if DPS:SpecKey() == "enhancement" and GetWeaponEnchantInfo then
		local ok, mh = pcall(GetWeaponEnchantInfo)
		if ok and not IsSecret(mh) and not mh then
			local imbue = (K("Windfury Weapon") and "Windfury Weapon") or (K("Rockbiter Weapon") and "Rockbiter Weapon")
			if imbue then out[#out + 1] = { spell = imbue, title = "No weapon imbue", text = imbue .. (imbue == "Windfury Weapon" and ": the default in every group (Rockbiter Weapon for solo play)." or ".") } end
		end
	end
	return out
end

function M:OnActivate()
	local cd = State.cdLength
	cd["Stormstrike"] = 8
	cd["Earth Shock"] = 6
	cd["Flame Shock"] = 6
	cd["Frost Shock"] = 6
	cd["Fire Nova"] = 6
	cd["Chain Lightning"] = 6
	cd["Rage of the Farseer"] = 180
	cd["Lightning Mastery"] = 120
	local B = DPS.Bars()
	if B and B.OnCast and not self.hooked then
		self.hooked = true
		-- shocks share one cooldown
		B:OnCast(function(name)
			if name == "Earth Shock" or name == "Flame Shock" or name == "Frost Shock" then
				local now = GetTime()
				for _, s in ipairs({ "Earth Shock", "Flame Shock", "Frost Shock" }) do State.lastCast[s] = now end
			end
		end)
	end
end

DPS:RegisterClass("SHAMAN", M)
