-- Optix DPS - Mage: the module
-- Spec detection, your choices, what the rotations need to know beyond the
-- basics (frozen targets, procs, range, moving), and pre-fight checks.
local ADDON, ns = ...
local DPS = _G.OptixDPS
local Read, IsSecret = DPS.Read, DPS.IsSecret
local State = DPS.State

local M = {
	title = "Mage",
	specs = {},          -- filled in by Rotations.lua
	specOrder = { "frost", "fire", "arcane" },
	treeNames = { "Arcane", "Fire", "Frost" },
	builds = {},         -- filled in by Talents.lua
}
ns.M = M

local TREE_TO_SPEC = { Arcane = "arcane", Fire = "fire", Frost = "frost" }

function M:DetectSpec()
	local T = DPS.Talents
	if T then
		if not T.stamp then T:Refresh() end
		local tree = T:MainTree()
		if tree and TREE_TO_SPEC[tree] then return TREE_TO_SPEC[tree] end
	end
	return "frost"   -- before talents: Frost is the safest leveling spec
end

---------------------------------------------------------------------------
-- Your choices (Settings tab)
---------------------------------------------------------------------------
M.options = {
	{ key = "nova", label = "Frost Nova when a mob reaches you (solo)",
		tip = "Freezes it in place so you can step back and Ice Lance it. Turned off automatically in groups, where the tank holds mobs." },
	{ key = "wand", label = "Suggest your wand to finish mobs and when you're out of mana",
		tip = "Needs a wand equipped. Saves mana while leveling." },
	{ key = "evocation", label = "Evocation when you're low on mana" },
	{ key = "iceBlock", label = "Ice Block when you're about to die (solo)" },
}
M.optionDefaults = { nova = true, wand = true, evocation = true, iceBlock = true }

local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

---------------------------------------------------------------------------
-- Extra state for the rules
---------------------------------------------------------------------------
local function PlayerAura(name)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
	local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
	if not ok or IsSecret(a) then return nil end
	return a and true or false
end
M.PlayerAura = PlayerAura

local function Since(spell)
	local t = State.lastCast[spell]
	return t and (GetTime() - t) or math.huge
end
M.Since = Since

function M:Snapshot(S)
	local cls = Read(UnitClassification, "target")
	S.elite = cls == "elite" or cls == "rareelite" or cls == "worldboss"
	S.grouped = (IsInGroup and Read(IsInGroup)) or false
	if DPS.PlayerHealth then
		S.myHpPct, S.myHpSource = DPS.PlayerHealth()
		S.manaPct, S.manaSource = DPS.PlayerMana()
	end
	S.wand = (Read(HasWandEquipped) and true) or false
	local speed = Read(GetUnitSpeed, "player")
	S.moving = type(speed) == "number" and speed > 0
	-- the mob is in melee range (about 10 yards)
	S.close = S.target and Read(CheckInteractDistance, "target", 3) and true or false

	-- procs: Optix's proc detection, Blizzard's spell glows, or the buff itself
	local B = DPS.Bars()
	local procs = {}
	for k, v in pairs(S.procs or {}) do procs[k] = v end
	if B and B.glowNames then for k, v in pairs(B.glowNames) do procs[k] = v end end
	if PlayerAura("Fingers of Frost") then procs["Ice Lance"] = true end
	if PlayerAura("Missile Barrage") then procs["Arcane Missiles"] = true end
	S.procs = procs

	-- frozen: your Frost Nova in the last 7 seconds (it breaks on damage, so
	-- this is a best guess), or a Fingers of Frost proc
	S.frozen = (Since("Frost Nova") < 7 and S.close ~= nil) or false

	-- Heating Up: each stack cuts Pyroblast's cast time by 25% (up to 3).
	-- Read from the cast time itself, which stays visible in combat.
	local pyro = State.CastTime("Pyroblast")
	if pyro and pyro > 0 then
		if not M.pyroBase or pyro > M.pyroBase then M.pyroBase = pyro end
		local cut = 1 - pyro / M.pyroBase
		S.heating = math.floor(cut / 0.25 + 0.3)
	else
		S.heating = (pyro == 0 and M.pyroBase) and 3 or 0
	end

	-- Arcane Blast stacks: up to 4, lasting 18 seconds from the first cast
	local ab = M.abStack
	if ab and GetTime() - ab.first < 18 then S.abStacks = ab.n else S.abStacks = 0 end

	-- Ice Barrier: up for a minute, or until it breaks
	local ib = PlayerAura("Ice Barrier")
	if ib == nil then ib = Since("Ice Barrier") < 60 end
	S.iceBarrier = ib
end

---------------------------------------------------------------------------
-- Pre-fight checks (shown above the box out of combat)
---------------------------------------------------------------------------
local MANA_GEMS = { 5514, 5513, 8007, 8008 }   -- Agate, Jade, Citrine, Ruby

local function HasManaGem()
	for _, id in ipairs(MANA_GEMS) do
		if (Read(GetItemCount, id) or 0) > 0 then return true end
	end
	return false
end

function M:Checks(S)
	local out = {}
	local K = State.Known
	if K("Arcane Intellect") and PlayerAura("Arcane Intellect") == false and PlayerAura("Arcane Brilliance") == false then
		out[#out + 1] = { spell = "Arcane Intellect", title = "Arcane Intellect is missing", text = "Cast Arcane Intellect: more mana and spell crit for 30 minutes." }
	end
	local armor = (K("Mage Armor") and "Mage Armor") or (K("Ice Armor") and "Ice Armor") or (K("Frost Armor") and "Frost Armor")
	if armor then
		local any = PlayerAura("Mage Armor") or PlayerAura("Ice Armor") or PlayerAura("Frost Armor") or PlayerAura("Molten Armor")
		if any == false then
			out[#out + 1] = { spell = armor, title = "No armor spell", text = "Cast " .. armor .. (armor == "Mage Armor" and ": mana regeneration while casting." or ": armor, and it slows melee attackers.") }
		end
	end
	if K("Ice Barrier") and PlayerAura("Ice Barrier") == false and State.Cooldown("Ice Barrier", GetTime()) <= 0 then
		out[#out + 1] = { spell = "Ice Barrier", title = "Ice Barrier is down", text = "Cast Ice Barrier before the pull: a shield, more Frost damage, and no pushback while it holds." }
	end
	local gem
	for _, g in ipairs({ "Conjure Mana Ruby", "Conjure Mana Citrine", "Conjure Mana Jade", "Conjure Mana Agate" }) do
		if K(g) then gem = g; break end
	end
	if gem and not HasManaGem() then
		out[#out + 1] = { spell = gem, title = "No mana gem", text = gem .. ": a free burst of mana in a long fight." }
	end
	return out
end

---------------------------------------------------------------------------
-- Activation
---------------------------------------------------------------------------
function M:OnActivate()
	-- cooldowns the game may hide in combat
	local cd = State.cdLength
	cd["Frost Nova"] = 25
	cd["Cone of Cold"] = 10
	cd["Fire Blast"] = 8
	cd["Ice Barrier"] = 30
	cd["Ice Block"] = 300
	cd["Cold Snap"] = 600
	cd["Evocation"] = 480
	cd["Blast Wave"] = 45
	cd["Combustion"] = 180
	cd["Arcane Power"] = 180
	cd["Presence of Mind"] = 180
	cd["Counterspell"] = 30
	cd["Arcane Wrath"] = 6
	cd["Blink"] = 15
	-- Cold Snap finishes your Frost cooldowns
	local B = DPS.Bars()
	if B and B.OnCast and not self.hooked then
		self.hooked = true
		B:OnCast(function(name)
			if name == "Arcane Blast" then
				local ab = M.abStack
				if not ab or GetTime() - ab.first >= 18 then M.abStack = { first = GetTime(), n = 1 }
				else ab.n = math.min(4, ab.n + 1) end
			end
			if name == "Cold Snap" then
				for _, s in ipairs({ "Frost Nova", "Cone of Cold", "Ice Barrier", "Ice Block" }) do State.lastCast[s] = nil end
			end
		end)
	end
end

DPS:RegisterClass("MAGE", M)
