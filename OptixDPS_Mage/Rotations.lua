-- Optix DPS - Mage: rotations (WoW Forever, patch 1.60.1)
-- Priority lists, top first. Frost follows the timesaver.gg WoW Forever Frost
-- Mage guide (Dec 2026): Frostbolt, Ice Lance on frozen targets and Fingers
-- of Frost, Frost Nova when a mob reaches you, Ice Barrier, Missile Barrage,
-- Fire Blast and the wand to finish, Flamestrike, Blizzard, Arcane Explosion,
-- and Cone of Cold on packs, Cold Snap for a second round.
local ADDON, ns = ...
local M = ns.M
local Opt = M.Opt
local State = OptixDPS.State

local function Add(list, ...)
	for i = 1, select("#", ...) do
		local r = select(i, ...)
		if r.spell then list[#list + 1] = r else for _, x in ipairs(r) do list[#list + 1] = x end end
	end
	return list
end

local function OnCD(spell, S) return State.Cooldown(spell, S.now + S.t) > 1.5 end

---------------------------------------------------------------------------
-- Shared rules
---------------------------------------------------------------------------
local function IceBlock(p)
	return { id = p .. "iceblock", spell = "Ice Block", label = "Ice Block when you're about to die (solo)",
		when = function(S) return Opt("iceBlock") and not S.grouped and S.combat and S.myHpPct and S.myHpPct < 0.15 end,
		why = "you're about to die: Ice Block makes you immune for 10 seconds (Cold Snap resets it)" }
end

local function FrostNova(p)
	return { id = p .. "nova", spell = "Frost Nova", label = "Frost Nova when a mob reaches you (solo)",
		when = function(S) return Opt("nova") and not S.grouped and S.close and not S.frozen end,
		apply = function(S) S.frozen = true end,
		why = "the mob reached you: freeze it, step back during the global cooldown, then hit it while it's frozen" }
end

local function Barrage(p)
	return { id = p .. "barrage", spell = "Arcane Missiles", label = "Arcane Missiles with Missile Barrage", channel = 2.5,
		when = function(S) return S:Proc("Arcane Missiles") end,
		apply = function(S) S.flags["used:Arcane Missiles"] = true end,
		why = "Missile Barrage procced: a faster, cheaper Arcane Missiles" }
end

local function FireBlast(p)
	return { id = p .. "fireblast", spell = "Fire Blast", label = "Fire Blast to finish, or while moving",
		when = function(S)
			if S.moving then return true end
			return S.hpPct and S.hpPct < 0.12 and not S.boss
		end,
		why = function(S)
			if S.moving then return "you're moving: Fire Blast is instant" end
			return "the mob is almost dead: Fire Blast finishes it before it reaches you"
		end }
end

local function AoESet(p)
	return {
		{ id = p .. "flamestrike", spell = "Flamestrike", aoe = true, label = "Flamestrike to open on a pack",
			when = function(S) return not S.close and not S:Has("Flamestrike") end,
			apply = function(S) S.dots["Flamestrike"] = 8 end,
			why = "3 or more enemies: Flamestrike hits the whole pack and burns them for 8 seconds" },
		{ id = p .. "cone", spell = "Cone of Cold", aoe = true,
			when = function(S) return S.close end,
			why = "the pack is on you: Cone of Cold hits them all and slows them" },
		{ id = p .. "explosion", spell = "Arcane Explosion", aoe = true,
			when = function(S) return S.close end,
			why = "the pack is on you: Arcane Explosion hits everything around you" },
		{ id = p .. "blizzard", spell = "Blizzard", aoe = true, channel = 8,
			when = function(S) return not S.close end,
			why = "3 or more enemies: channel Blizzard on the pack (only if you can finish the channel before they reach you)" },
	}
end

local function ColdSnap(p)
	return { id = p .. "coldsnap", spell = "Cold Snap", label = "Cold Snap for a second Frost Nova and Cone of Cold", offGCD = true,
		when = function(S)
			if not (OnCD("Frost Nova", S) and OnCD("Cone of Cold", S)) then return false end
			return S:AoE() or (not S.grouped and S.myHpPct and S.myHpPct < 0.4)
		end,
		apply = function(S)
			for _, s in ipairs({ "Frost Nova", "Cone of Cold", "Ice Barrier", "Ice Block" }) do
				if S.simCD then S.simCD[s] = nil end
			end
		end,
		why = "Frost Nova and Cone of Cold are both on cooldown: Cold Snap resets them for another round" }
end

local function Evocation(p)
	return { id = p .. "evocation", spell = "Evocation", channel = 8, resource = true,
		when = function(S) return Opt("evocation") and S.manaPct and S.manaPct < 0.15 and not S.close end,
		why = "you're nearly out of mana: Evocation restores most of it over 8 seconds" }
end

local function WandFinish(p)
	return { id = p .. "wandfinish", spell = "Shoot", label = "Wand to finish", channel = 1.5,
		when = function(S) return Opt("wand") and S.wand and S.hpPct and S.hpPct < 0.08 and not S.boss end,
		why = "the mob is almost dead: finish it with your wand and save mana" }
end

local function WandMana(p)
	return { id = p .. "wandmana", spell = "Shoot", label = "Wand when out of mana", resource = true, channel = 1.5,
		when = function(S) return Opt("wand") and S.wand end,
		why = "nothing else is affordable: wand while your mana comes back" }
end

---------------------------------------------------------------------------
-- Frost
---------------------------------------------------------------------------
local frost = {}
Add(frost,
	IceBlock("frost:"),
	{ id = "frost:fireballopen", spell = "Fireball", label = "Fireball to open (below level 20)",
		when = function(S) return S.level < 20 and not S.combat and S.t == 0 end,
		why = "below level 20, open with Fireball, then Frostbolt" },
	{ id = "frost:barrier", spell = "Ice Barrier",
		when = function(S) return not S.iceBarrier end,
		apply = function(S) S.iceBarrier = true end,
		why = "Ice Barrier is down: a shield, 15% more Frost damage, and no pushback while it holds" },
	FrostNova("frost:"),
	{ id = "frost:lance", spell = "Ice Lance", label = "Ice Lance on a frozen target or with Fingers of Frost",
		when = function(S) return S.frozen or S:Proc("Ice Lance") end,
		apply = function(S) if not S.frozen then S.flags["used:Ice Lance"] = true end end,
		why = function(S)
			if S.frozen then return "the mob is frozen: Ice Lance does triple damage, and Shatter adds crit" end
			return "Fingers of Frost: your next spells treat the mob as frozen, so Ice Lance hits for triple damage"
		end },
	Barrage("frost:"),
	ColdSnap("frost:"),
	AoESet("frost:"),
	{ id = "frost:cone1", spell = "Cone of Cold", label = "Cone of Cold when a mob is on you (solo)", single = true,
		when = function(S) return not S.grouped and S.close and not S.frozen end,
		why = "the mob is on you and not frozen: Cone of Cold hits and slows it while you step away" },
	FireBlast("frost:"),
	Evocation("frost:"),
	WandFinish("frost:"),
	{ id = "frost:frostbolt", spell = "Frostbolt",
		why = "your filler: Frostbolt slows the mob, and its chill can proc Frostbite and Fingers of Frost" },
	{ id = "frost:fireball", spell = "Fireball", why = "Fireball until you learn Frostbolt" },
	WandMana("frost:")
)

M.specs.frost = {
	title = "Frost",
	summary = "Frostbolt as your filler, Ice Lance on frozen targets and Fingers of Frost procs, Frost Nova when a mob reaches you, Ice Barrier up, and Flamestrike, Blizzard, Cone of Cold, and Arcane Explosion on packs.",
	source = "timesaver.gg WoW Forever Frost Mage guide (patch 1.60.1, Dec 2026)",
	rules = frost,
	notes = {
		"Precast Frostbolt, and cast another while the mob runs to you. When it arrives: Frost Nova, step back, Ice Lance.",
		"Ice Lance does triple damage to frozen targets. Frost Nova and Frostbite freeze them; Fingers of Frost makes your next two spells treat the target as frozen.",
		"Optix DPS can't see whether Frost Nova is still holding (damage breaks it), so it assumes 7 seconds. If the mob breaks free sooner, go back to Frostbolt.",
		"Packs: Flamestrike to open, Blizzard if you can finish it, Cone of Cold and Arcane Explosion once they're on you, Frost Nova and Ice Lance them one at a time. Cold Snap gives you a second round.",
		"Save mana by finishing mobs with Fire Blast or your wand.",
	},
}

---------------------------------------------------------------------------
-- Fire (timesaver.gg WoW Forever Fire Mage guide, patch 1.60.1)
---------------------------------------------------------------------------
local fire = {}
Add(fire,
	IceBlock("fire:"),
	{ id = "fire:pyroopen", spell = "Pyroblast", label = "Pyroblast to open",
		when = function(S) return not S.combat and S.t == 0 and S.target end,
		why = "you haven't pulled yet: precast Pyroblast" },
	{ id = "fire:pyro", spell = "Pyroblast", label = "Pyroblast at 3 Heating Up stacks",
		when = function(S) return (S.heating or 0) >= 3 end,
		apply = function(S) S.heating = 0 end,
		why = "Heating Up is at 3 stacks: Pyroblast casts 75% faster" },
	{ id = "fire:fireblast", spell = "Fire Blast", label = "Fire Blast on cooldown",
		apply = function(S) S.heating = math.min(3, (S.heating or 0) + 1) end,
		why = "Fire Blast is ready: instant damage that adds a Heating Up stack" },
	FrostNova("fire:"),
	Barrage("fire:"),
	{ id = "fire:combustion", spell = "Combustion", offGCD = true,
		when = function(S) return (S.heating or 0) >= 3 and (S.boss or S.elite or S:AoE()) end,
		why = "3 Heating Up stacks on an elite or a pack: Combustion" },
	AoESet("fire:"),
	{ id = "fire:scorch", spell = "Scorch", label = "Scorch when Fire Blast is almost back",
		when = function(S)
			local cd = State.Cooldown("Fire Blast", S.now + S.t)
			return cd > 0 and cd <= 3
		end,
		why = "Fire Blast is back within 3 seconds: a quick Scorch instead of a full Fireball" },
	Evocation("fire:"),
	WandFinish("fire:"),
	{ id = "fire:fireball", spell = "Fireball", why = "your filler: Fireball (its crits build Heating Up)" },
	WandMana("fire:")
)

M.specs.fire = {
	title = "Fire",
	summary = "Precast Pyroblast, Pyroblast again at 3 Heating Up stacks, Fire Blast on cooldown, Missile Barrage procs, Fireball as your filler (Scorch when Fire Blast is almost back), Combustion on elites and packs.",
	source = "timesaver.gg WoW Forever Fire Mage guide (patch 1.60.1, Dec 2026)",
	rules = fire,
	notes = {
		"Heating Up: crits from Fireball, Fire Blast, and Scorch each cut your next Pyroblast's cast time by 25%, up to 3 stacks. Optix DPS reads the stacks from Pyroblast's cast time.",
		"Packs: Flamestrike if threat allows, Cone of Cold to slow them, then Arcane Explosion until they die. Frost Nova when they reach you.",
		"Save mana by finishing mobs with your wand; Evocation when you run low.",
	},
}

---------------------------------------------------------------------------
-- Arcane (timesaver.gg WoW Forever Arcane Mage guide, patch 1.60.1)
---------------------------------------------------------------------------
local function StackCap(S) return (S.boss or S.elite) and 4 or 2 end

local arcane = {}
Add(arcane,
	IceBlock("arcane:"),
	{ id = "arcane:wrath", spell = "Arcane Wrath", label = "Arcane Wrath (precast, then on cooldown)",
		why = "Arcane Wrath is ready: precast it, then use it whenever it's off cooldown" },
	{ id = "arcane:frostpull", spell = "Frostbolt", label = "Frostbolt to pull (before Arcane Blast)",
		when = function(S) return not S.combat and S.t == 0 and not State.Known("Arcane Blast") end,
		why = "pull with Frostbolt, then Arcane Missiles and your wand" },
	FrostNova("arcane:"),
	Barrage("arcane:"),
	{ id = "arcane:power", spell = "Arcane Power", offGCD = true,
		when = function(S) return (S.abStacks or 0) >= 4 end,
		why = "4 Arcane Blast stacks: Arcane Power (30% more damage, 30% more mana for 15 seconds)" },
	{ id = "arcane:pom", spell = "Presence of Mind", offGCD = true,
		when = function(S) return S.boss or S.elite end,
		why = "an elite: Presence of Mind makes your next spell instant" },
	AoESet("arcane:"),
	FireBlast("arcane:"),
	{ id = "arcane:blast", spell = "Arcane Blast",
		when = function(S)
			if (S.abStacks or 0) >= StackCap(S) then return false end
			return S.manaPct == nil or S.manaPct > 0.25
		end,
		apply = function(S) S.abStacks = math.min(4, (S.abStacks or 0) + 1) end,
		why = function(S)
			return string.format("build Arcane Blast stacks (%d of %d on this mob) and fish for Missile Barrage", S.abStacks or 0, StackCap(S))
		end },
	Evocation("arcane:"),
	WandFinish("arcane:"),
	{ id = "arcane:missiles", spell = "Arcane Missiles", channel = 5,
		why = "your stacks are up (or mana is low for another Arcane Blast): Arcane Missiles" },
	{ id = "arcane:frostbolt", spell = "Frostbolt", why = "Frostbolt until you learn Arcane Missiles" },
	WandMana("arcane:")
)

M.specs.arcane = {
	title = "Arcane",
	summary = "Arcane Wrath on cooldown, Missile Barrage procs, Arcane Blast to 2 stacks (4 on elites), Arcane Power at 4 stacks, then Arcane Missiles.",
	source = "timesaver.gg WoW Forever Arcane Mage guide (patch 1.60.1, Dec 2026)",
	rules = arcane,
	notes = {
		"Arcane Blast: each cast adds spell damage and doubles its own mana cost, up to 4 stacks for 18 seconds. Stay at 1 or 2 stacks on normal mobs.",
		"Before Arcane Blast (level 20 at the earliest): pull with Frostbolt, then Arcane Missiles and your wand.",
		"Save Arcane Power and Presence of Mind for elites.",
		"Packs: Flamestrike if threat allows, Cone of Cold to slow them, then Arcane Explosion until they die. Frost Nova when they reach you.",
	},
}
