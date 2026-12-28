-- Optix DPS - Druid: rotations (WoW Forever, patch 1.60.1)
-- Sources: timesaver.gg WoW Forever Balance and Feral Druid guides (Dec 2026).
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

-- the mob will live at least this many more seconds (unknown counts as yes)
local function Lives(S, secs)
	if S.ttk then return S.ttk - (S.t or 0) >= secs end
	if S.hpPct and not S.boss and S.hpPct < 0.15 then return false end
	return true
end

---------------------------------------------------------------------------
-- Balance
---------------------------------------------------------------------------
local function LowMana(S) return Opt("lowMana") and S.manaPct and S.manaPct < 0.25 end

local balance = {}
Add(balance,
	{ id = "bal:moonkin", spell = "Moonkin Form", label = "Moonkin Form",
		when = function(S) return not S.moonkin end,
		apply = function(S) S.moonkin = true end,
		why = "you're not in Moonkin Form: 10% more Arcane and Nature damage" },
	{ id = "bal:pull", spell = "Wrath", label = "Wrath to pull",
		when = function(S) return not S.combat and S.t == 0 end,
		apply = function(S) S.eclipse = math.min(4, (S.eclipse or 0) + 2) end,
		why = "pull with Wrath" },
	{ id = "bal:hurricane", spell = "Hurricane", channel = 10, label = "Hurricane on 5+ enemies",
		when = function(S) return (S.enemies or 1) >= 5 end,
		why = "5 or more enemies: channel Hurricane" },
	{ id = "bal:swarm", spell = "Insect Swarm", dot = true,
		when = function(S) return S:Missing("Insect Swarm", 0.5) and S:WorthDoT(12) end,
		why = "Insect Swarm is missing or about to fall off" },
	{ id = "bal:moonfire", spell = "Moonfire", dot = true,
		when = function(S) return not LowMana(S) and S:Missing("Moonfire", 0.5) and S:WorthDoT(12) end,
		why = "Moonfire is missing or about to fall off" },
	{ id = "bal:starfire", spell = "Starfire", label = "Starfire with Eclipse",
		when = function(S) return not LowMana(S) and (S.eclipse or 0) > 0 end,
		apply = function(S) S.eclipse = math.max(0, (S.eclipse or 0) - 1) end,
		why = function(S) return string.format("Eclipse is up (%d charge%s): Starfire casts 0.5 seconds faster", S.eclipse or 0, (S.eclipse or 0) == 1 and "" or "s") end },
	{ id = "bal:wrath", spell = "Wrath",
		apply = function(S) S.eclipse = math.min(4, (S.eclipse or 0) + 2) end,
		why = function(S)
			if LowMana(S) then return "you're low on mana: chain Wrath (Starlight Wrath makes it cheap)" end
			return "Wrath builds Eclipse for your next two Starfires"
		end }
)

M.specs.balance = {
	title = "Balance",
	summary = "Moonkin Form, pull with Wrath, keep Insect Swarm and Moonfire up, then one Wrath and two Starfires (Eclipse). Chain Wrath when mana is low; Hurricane on 5+ enemies.",
	source = "timesaver.gg WoW Forever Balance Druid guide (patch 1.60.1, Dec 2026)",
	rules = balance,
	notes = {
		"Eclipse: each Wrath makes your next two Starfires 0.5 seconds faster and gives Wrath 20% more crit. It stores up to 4 charges for 15 seconds. Optix DPS counts your Wraths and Starfires to follow it.",
		"Up to four enemies: Insect Swarm and Moonfire on each, then the single-target cycle on your main target. Five or more: Hurricane.",
		"Pull one mob at a time, root anything that reaches you, and drink between fights. While leveling, finish low mobs with melee and Thorns.",
	},
}

---------------------------------------------------------------------------
-- Feral (Cat Form)
---------------------------------------------------------------------------
local feral = {}
Add(feral,
	{ id = "feral:cat", spell = "Cat Form", label = "Cat Form",
		when = function(S) return not S.cat and not (S.bear and S:AoE()) end,
		apply = function(S) S.cat = true; S.bear = false end,
		why = "shift into Cat Form" },
	{ id = "feral:ravage", spell = "Ravage", label = "Ravage from Prowl",
		when = function(S) return S.stealthed and S.cat end,
		apply = function(S) S.stealthed = false end,
		why = "you're in Prowl: open with Ravage (from behind)" },
	{ id = "feral:pounce", spell = "Pounce", label = "Pounce from Prowl",
		when = function(S) return S.stealthed and S.cat end,
		apply = function(S) S.stealthed = false end,
		why = "you're in Prowl: open with Pounce (a stun)" },
	{ id = "feral:bear", spell = "Bear Form", aoe = true, label = "Bear Form on big pulls",
		when = function(S) return Opt("bearAoE") and not S.bear and (S.enemies or 1) >= 4 end,
		apply = function(S) S.bear = true; S.cat = false end,
		why = "a big pull: Bear Form and Swipe" },
	{ id = "feral:swipe", spell = "Swipe", aoe = true,
		when = function(S) return S.bear end,
		why = "a big pull: Swipe hits everything in front of you" },
	{ id = "feral:shiftingpower", spell = "Shifting Power", label = "Shifting Power when it won't waste Energy",
		when = function(S) return S.cat and S.energy and S.energy <= 60 end,
		why = "Shifting Power gives 40 Energy, and you have room for it" },
	{ id = "feral:bite", spell = "Ferocious Bite", label = "Ferocious Bite to finish",
		when = function(S) return S.cat and (S.combo or 0) >= 3 and not Lives(S, 6) end,
		apply = function(S) S.combo = 0 end,
		why = "3+ combo points and the mob is about to die: Ferocious Bite" },
	{ id = "feral:rip", spell = "Rip", dot = true, label = "Rip at 5 combo points",
		when = function(S) return S.cat and (S.combo or 0) >= 5 and S:Missing("Rip", 0) and Lives(S, 6) end,
		apply = function(S) S.combo = 0 end,
		why = "5 combo points on a mob that will live 6+ seconds: Rip" },
	{ id = "feral:bite5", spell = "Ferocious Bite", label = "Ferocious Bite at 5 (Rip is up)",
		when = function(S) return S.cat and (S.combo or 0) >= 5 and S:Has("Rip") end,
		apply = function(S) S.combo = 0 end,
		why = "5 combo points and Rip is already on: spend them on Ferocious Bite" },
	{ id = "feral:rake", spell = "Rake", dot = true,
		when = function(S) return S.cat and S:Missing("Rake", 0) and Lives(S, 6) end,
		apply = function(S) S.combo = math.min(5, (S.combo or 0) + 1) end,
		why = "Rake is missing on a mob that will live 6+ seconds" },
	{ id = "feral:shredcc", spell = "Shred", label = "Shred with Clearcasting",
		when = function(S) return S.cat and S.clearcasting and Opt("behind") end,
		apply = function(S) S.clearcasting = false; S.combo = math.min(5, (S.combo or 0) + 1) end,
		why = "Clearcasting: a free Shred (from behind)" },
	{ id = "feral:shred", spell = "Shred",
		when = function(S) return S.cat and Opt("behind") end,
		apply = function(S) S.combo = math.min(5, (S.combo or 0) + 1) end,
		why = "build combo points with Shred (you're behind the mob)" },
	{ id = "feral:claw", spell = "Claw",
		when = function(S) return S.cat end,
		apply = function(S) S.combo = math.min(5, (S.combo or 0) + 1) end,
		why = "build combo points with Claw (from the front, most of the time while leveling)" },
	-- (before Cat Form, at level 4 on: a caster's leveling rotation, Moonfire then Wrath)
	{ id = "feral:moonfire", spell = "Moonfire", dot = true, label = "Moonfire before Cat Form",
		when = function(S) return not S.cat and not S.bear and S:Missing("Moonfire", 0.5) and S:WorthDoT(12) end,
		why = "Moonfire is missing: put it up, then Wrath, until you learn Cat Form" },
	{ id = "feral:wrath", spell = "Wrath", label = "Wrath before Cat Form",
		why = "Wrath until you learn Cat Form" }
)

M.specs.feral = {
	title = "Feral",
	summary = "Ravage or Pounce from Prowl, Rake and Rip on mobs that will live 6+ seconds, Claw (or Shred from behind) to build combo points, Ferocious Bite to finish, Shifting Power for Energy, and Bear Form with Swipe on big pulls.",
	source = "timesaver.gg WoW Forever Feral Druid guide (patch 1.60.1, Dec 2026)",
	rules = feral,
	notes = {
		"Ravage opens from Prowl from level 32 (from behind); Pounce when you need the stun.",
		"Furor: shifting back into Cat Form restores your Energy plus 10 for each second you spent outside Bear Form.",
		"Multiple mobs: Rake as many as you can, Rip the one that will live longest, then Claw or Shred. Big pulls: Bear Form and Swipe.",
		"Turn on 'I usually attack from behind' in Settings if you play behind the mob (groups and bosses) to get Shred instead of Claw.",
	},
}

---------------------------------------------------------------------------
-- Bear (tanking, or leveling as a bear)
-- Source: Icy Veins WoW Forever Feral Druid rotation, Bear Form priority.
---------------------------------------------------------------------------
local bear = {}
Add(bear,
	{ id = "bear:form", spell = "Bear Form", label = "Bear Form",
		when = function(S) return not S.bear and not (State.Known("Dire Bear Form")) end,
		apply = function(S) S.bear = true; S.cat = false end,
		why = "shift into Bear Form" },
	{ id = "bear:direform", spell = "Dire Bear Form", label = "Dire Bear Form",
		when = function(S) return not S.bear end,
		apply = function(S) S.bear = true; S.cat = false end,
		why = "shift into Dire Bear Form" },
	{ id = "bear:maul", spell = "Maul", offGCD = true, label = "Maul at 35+ Rage",
		when = function(S) return S.bear and (S.rage or 0) >= 35 end,
		apply = function(S) S.rage = (S.rage or 0) - 15 end,
		why = "you have 35+ Rage: Maul (it replaces your next auto-attack, so it costs more than it says)" },
	{ id = "bear:ff", spell = "Faerie Fire", dot = true,
		when = function(S) return S:Missing("Faerie Fire", 1) and Lives(S, 8) end,
		why = "keep Faerie Fire on the target: less armor, more Physical damage taken (pull with it)" },
	{ id = "bear:roar", spell = "Demoralizing Roar", dot = true,
		when = function(S) return S.bear and S:Missing("Demoralizing Roar", 1) and Lives(S, 8) end,
		why = "keep Demoralizing Roar up: the mobs around you deal less Physical damage" },
	{ id = "bear:lacrefresh", spell = "Lacerate", dot = true, single = true, label = "Lacerate before its stacks fall off",
		when = function(S) return S.bear and S:Has("Lacerate") and S:Left("Lacerate") <= 3 end,
		why = "Lacerate's stacks are about to expire: refresh them" },
	{ id = "bear:primal", spell = "Primal Bite",
		when = function(S) return S.bear end,
		why = "Primal Bite on cooldown" },
	{ id = "bear:swipe", spell = "Swipe", aoe = true,
		when = function(S) return S.bear end,
		why = "3 or more enemies: Swipe instead of Lacerate" },
	{ id = "bear:lacerate", spell = "Lacerate", dot = true, single = true,
		when = function(S) return S.bear end,
		why = "Lacerate is your filler: it stacks to 5 and holds threat" },
	{ id = "bear:maulonly", spell = "Maul", offGCD = true, label = "Maul (before Lacerate)",
		when = function(S) return S.bear and (S.rage or 0) >= 15 and not State.Known("Lacerate") end,
		why = "Maul is your main attack until you learn Lacerate" }
)

M.specs.bear = {
	title = "Bear",
	summary = "Bear Form, Faerie Fire and Demoralizing Roar kept up, Lacerate refreshed before its stacks fall off, Primal Bite on cooldown, Lacerate as the filler (Swipe on packs), and Maul at 35+ Rage.",
	source = "Icy Veins WoW Forever Feral Druid rotation, Bear Form priority",
	rules = bear,
	notes = {
		"Pull with Faerie Fire.",
		"Maul replaces your next auto-attack, so it costs more Rage than its base cost. Optix DPS waits for 35 Rage.",
		"Packs: Faerie Fire on as many enemies as you can, Demoralizing Roar, Primal Bite, then Swipe instead of Lacerate.",
		"Furor gives 10 Rage when you shift into Bear Form, and Blood Frenzy gives Rage on crits.",
	},
}
