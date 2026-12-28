-- Optix DPS - Warlock: rotations (WoW Forever, patch 1.60.1)
-- Priority lists, top first. Sources: Icy Veins WoW Forever rotation pages
-- for Affliction, Demonology, and Destruction (Nov 2026), plus leveling
-- habits (wand and Drain Life to save mana and health, Drain Soul for shards).
local ADDON, ns = ...
local M = ns.M
local Opt = M.Opt

---------------------------------------------------------------------------
-- Shared rules
---------------------------------------------------------------------------
local function CurseRules(prefix)
	local out = {}
	for _, c in ipairs({ "Curse of the Elements", "Curse of Recklessness", "Curse of Weakness", "Curse of Tongues" }) do
		out[#out + 1] = {
			id = prefix .. "curse:" .. c, spell = c, label = "Your curse: " .. c, dot = true,
			when = function(S) return S.curse == c and S:Missing(c, 2) and S:WorthDoT(30) end,
			why = "your curse is missing (set which curse is yours in Settings)",
		}
	end
	return out
end

local function DeathCoil(prefix)
	return { id = prefix .. "deathcoil", spell = "Death Coil", label = "Death Coil when you're in trouble",
		when = function(S) return S.myHpPct and S.myHpPct < 0.35 end,
		why = "you're low on health: Death Coil heals you for its damage and sends the mob running" }
end

local function BaneOfDoom(prefix)
	return { id = prefix .. "doom", spell = "Bane of Doom", label = "Bane of Doom (bosses)", dot = true,
		when = function(S) return Opt("doom") and S.boss and S:Missing("Bane of Doom", 0) and not S:Has("Bane of Agony") end,
		why = "a boss fight lasts long enough for Bane of Doom's big hit after 60 seconds" }
end

local function BaneOfAgony(prefix, why)
	return { id = prefix .. "agony", spell = "Bane of Agony", dot = true,
		when = function(S)
			if S:Has("Bane of Doom") then return false end   -- one Bane per Warlock
			return S:Missing("Bane of Agony", 0) and S:WorthDoT(24)
		end,
		why = why or "Bane of Agony is missing (let it run out before reapplying: its last ticks hit hardest)" }
end

local function AmplifyCurse(prefix)
	return { id = prefix .. "amplify", spell = "Amplify Curse", label = "Amplify Curse, then Bane of Agony", offGCD = true,
		when = function(S)
			if not S:Missing("Bane of Agony", 0) or S:Has("Bane of Doom") or not S:WorthDoT(24) then return false end
			-- a 3-minute cooldown: only spend it when the amplified Bane will
			-- run its full 24 seconds (its last ticks hit hardest)
			local left = S.ttk and (S.ttk - (S.t or 0))
			if left then return left >= 24 or (S.boss and left >= 15) end
			-- until Optix knows how fast you kill: bosses, elites, and group fights only
			return S.boss or S.elite or S.grouped or false
		end,
		why = "this mob lives long enough for a full Bane of Agony, and the next one does 50% more" }
end

local function Corruption(prefix, why)
	return { id = prefix .. "corruption", spell = "Corruption", dot = true,
		when = function(S) return S:Missing("Corruption", 0.5) and S:WorthDoT(18) end,
		why = why or "Corruption is missing or about to fall off" }
end

local function Immolate(prefix, why)
	return { id = prefix .. "immolate", spell = "Immolate", dot = true,
		when = function(S) return S:Missing("Immolate", 0.3) and S:WorthDoT(15) end,
		why = why or "Immolate is missing, or this cast lands just as it runs out" }
end

local function SiphonLife(prefix)
	return { id = prefix .. "siphon", spell = "Siphon Life", dot = true,
		when = function(S) return S:Missing("Siphon Life", 0.5) and S:WorthDoT(30) end,
		why = "Siphon Life is missing: damage plus healing that pays back your Life Taps" }
end

local function DrainSoul(prefix)
	return { id = prefix .. "drainsoul", spell = "Drain Soul", label = "Drain Soul to finish (low on shards)", channel = 15,
		when = function(S) return Opt("drainSoul") and (S.shards or 0) < Opt("shardGoal") and S.hpPct and S.hpPct < 0.25 and not S.boss end,
		why = function(S) return string.format("the mob is almost dead and you have %d Soul Shard%s: a kill with Drain Soul gives one", S.shards or 0, (S.shards or 0) == 1 and "" or "s") end }
end

local function WandFinish(prefix)
	return { id = prefix .. "wandfinish", spell = "Shoot", label = "Wand to finish", channel = 1.5,
		when = function(S) return Opt("wand") and S.wand and S.hpPct and S.hpPct < 0.08 and not S.boss end,
		why = "the mob is almost dead: finish it with your wand and save mana" }
end

local function LifeTap(prefix)
	return { id = prefix .. "lifetap", spell = "Life Tap", resource = true, noTarget = true,
		when = function(S)
			local safe = (S.myHpPct == nil) or S.myHpPct > (S.survival and 0.6 or 0.45)
			if not safe then return false end
			if S.needMana then return true end
			if S.manaPct and S.manaPct < 0.2 then return true end
			return S.moving and S.manaPct and S.manaPct < 0.7 and S.myHpPct and S.myHpPct > 0.65
		end,
		why = function(S)
			if S.needMana or (S.manaPct and S.manaPct < 0.2) then return "you're low on mana and have health to spare" end
			return "you're moving: a good moment to turn health into mana"
		end }
end

local function DrainLife(prefix)
	return { id = prefix .. "drainlife", spell = "Drain Life", label = "Drain Life when you're hurt (no healer)", channel = 5,
		when = function(S) return S.survival and S.myHpPct and S.myHpPct < 0.55 end,
		why = "you're below half health with no healer: Drain Life heals while it hurts" }
end

-- emergency: high in the list, right after Death Coil
local function DrainLifeEmergency(prefix)
	return { id = prefix .. "drainlife:low", spell = "Drain Life", label = "Drain Life first when you're in danger (no healer)", channel = 5,
		when = function(S) return S.survival and S.myHpPct and S.myHpPct < 0.35 end,
		why = "you're in danger and nobody is healing you: heal up with Drain Life before anything else" }
end

-- mana without spending health: better than Life Tap when you're hurt
local function DrainMana(prefix)
	return { id = prefix .. "drainmana", spell = "Drain Mana", label = "Drain Mana instead of Life Tap when you're hurt", channel = 5, resource = true,
		when = function(S)
			if not S.targetMana then return false end
			local low = S.needMana or (S.manaPct and S.manaPct < 0.3)
			if not low then return false end
			local hp = S.myHpPct
			return hp == nil or hp < (S.survival and 0.75 or 0.5)
		end,
		why = "you need mana but can't spare the health for Life Tap, and this mob has mana to steal" }
end

local function NightfallBolt(prefix)
	return { id = prefix .. "nightfall", spell = "Shadow Bolt", label = "Shadow Bolt with Nightfall (instant)",
		when = function(S) return S:Proc("Shadow Bolt") end,
		instantWhen = function(S) return true end,
		apply = function(S) S.flags["used:Shadow Bolt"] = true end,
		why = "Nightfall made your next Shadow Bolt instant: use it before it fades" }
end

local function RainOfFire(prefix)
	return { id = prefix .. "rain", spell = "Rain of Fire", aoe = true, channel = 8,
		when = function(S) return true end,
		why = "3 or more enemies are fighting you: Rain of Fire hits them all (stand back and place it on the pack)" }
end

local function WandMana(prefix)
	return { id = prefix .. "wandmana", spell = "Shoot", label = "Wand when out of mana", resource = true, channel = 1.5,
		when = function(S) return Opt("wand") and S.wand end,
		why = "nothing else is affordable: wand while your mana comes back" }
end

local function Add(list, ...)
	for i = 1, select("#", ...) do
		local r = select(i, ...)
		if r.spell then list[#list + 1] = r else for _, x in ipairs(r) do list[#list + 1] = x end end
	end
	return list
end

---------------------------------------------------------------------------
-- Affliction
---------------------------------------------------------------------------
local aff = {}
Add(aff,
	DeathCoil("aff:"),
	DrainLifeEmergency("aff:"),
	CurseRules("aff:"),
	BaneOfDoom("aff:"),
	Corruption("aff:"),
	SiphonLife("aff:"),
	AmplifyCurse("aff:"),
	BaneOfAgony("aff:"),
	Immolate("aff:", "Immolate is missing: Affliction keeps it up too, timed to land as the last one ends"),
	NightfallBolt("aff:"),
	RainOfFire("aff:"),
	DrainSoul("aff:"),
	WandFinish("aff:"),
	DrainMana("aff:"),
	LifeTap("aff:"),
	DrainLife("aff:"),
	{ id = "aff:wrack", spell = "Wrack", channel = 6,
		when = function(S) return Opt("wrack") end,
		why = "your DoTs are up: channel Wrack, which makes them tick twice as fast while you channel (stop it to refresh a DoT or use Nightfall)" },
	{ id = "aff:wand", spell = "Shoot", label = "Wand while your DoTs tick (leveling)", channel = 1.5,
		when = function(S) return Opt("wand") and S.wand and S.level < 60 and S.manaPct and S.manaPct < 0.5 and not S.grouped end,
		why = "your DoTs are doing the work: wand instead of spending mana" },
	{ id = "aff:shadowbolt", spell = "Shadow Bolt",
		why = "everything is up: Shadow Bolt is your filler (crits feed Improved Shadow Bolt)" },
	WandMana("aff:")
)

M.specs.affliction = {
	title = "Affliction",
	summary = "Keep Corruption, Siphon Life, Bane of Agony, Immolate, and your curse running, spend Nightfall procs, and channel Wrack in between.",
	source = "Icy Veins WoW Forever Affliction rotation (Nov 2026); allthings.how on Wrack after the Nov 10 hotfix",
	rules = aff,
	notes = {
		"Wrack can be stopped early to refresh a DoT, spend Nightfall, or Life Tap. Stop it right after a tick; you lose the remaining ticks.",
		"Soul Siphon makes Wrack and your drains stronger for each of Corruption, Siphon Life, and Bane of Agony on the target, so put all three up first.",
		"Two enemies: follow this list on your target and keep DoTs on the second (the nameplate marks show which DoTs it needs). Three or more: spread Corruption and Bane of Agony, then Rain of Fire or Hellfire.",
		"Bane of Agony's last ticks hit hardest: let it finish before reapplying.",
	},
}

---------------------------------------------------------------------------
-- Demonology
---------------------------------------------------------------------------
local demo = {}
Add(demo,
	DeathCoil("demo:"),
	DrainLifeEmergency("demo:"),
	CurseRules("demo:"),
	BaneOfDoom("demo:"),
	{ id = "demo:brand", spell = "Searing Pain", label = "Searing Pain for Demonic Brand",
		when = function(S) return S:Talent("Demonic Brand") > 0 and S.pet and S:Missing("Demonic Brand", 1) end,
		apply = function(S) S.dots["Demonic Brand"] = 30 end,
		why = "Demonic Brand is missing from the mob your demon is fighting" },
	Immolate("demo:"),
	Corruption("demo:"),
	BaneOfAgony("demo:", "Bane of Agony is missing (worth it on anything that lives 20+ seconds)"),
	RainOfFire("demo:"),
	DrainSoul("demo:"),
	WandFinish("demo:"),
	DrainMana("demo:"),
	LifeTap("demo:"),
	DrainLife("demo:"),
	{ id = "demo:shadowbolt", spell = "Shadow Bolt", why = "everything is up: Shadow Bolt is your filler" },
	WandMana("demo:")
)

M.specs.demonology = {
	title = "Demonology",
	summary = "Your demon does much of the damage: keep Demonic Brand on its target with Searing Pain, keep Immolate and Corruption up, and fill with Shadow Bolt.",
	source = "Icy Veins WoW Forever Demonology rotation (Nov 2026)",
	rules = demo,
	notes = {
		"Before a fight: summon an Imp and use Demonic Sacrifice (15% Shadow damage for 2 hours). With Demonic Pact, summon your Succubus afterwards and keep the bonus. Summoning another Imp removes it.",
		"Keep Soul Link active whenever a demon is out: 30% of your damage taken goes to the demon, and you both deal 3% more.",
		"Life Tap also restores your demon's mana (Demonic Energies).",
		"Succubus for damage; Felhunter when you need an interrupt or a dispel.",
	},
}

---------------------------------------------------------------------------
-- Destruction
---------------------------------------------------------------------------
local destro = {}
Add(destro,
	DeathCoil("destro:"),
	DrainLifeEmergency("destro:"),
	CurseRules("destro:"),
	BaneOfDoom("destro:"),
	Immolate("destro:"),
	Corruption("destro:"),
	{ id = "destro:conflag", spell = "Conflagrate",
		when = function(S) return S:Has("Immolate") end,
		apply = function(S) if S:Talent("Shadow and Flame") == 0 then S.dots["Immolate"] = nil end end,
		why = "Immolate is on the target: Conflagrate on cooldown" },
	{ id = "destro:shadowburn", spell = "Shadowburn",
		when = function(S)
			if (S.shards or 0) < 1 then return false end
			if S:Talent("Shadow and Flame") > 0 then
				local left = S.buffs["Shadow and Flame"] or 0
				return left <= 3
			end
			return S.hpPct and S.hpPct < 0.2
		end,
		apply = function(S) S.buffs["Shadow and Flame"] = 20 end,
		why = function(S)
			if S:Talent("Shadow and Flame") > 0 then return "Shadow and Flame's Fire bonus is missing or about to end: Shadowburn renews it" end
			return "the mob is almost dead: Shadowburn finishes it and refunds its shard"
		end },
	RainOfFire("destro:"),
	DrainSoul("destro:"),
	WandFinish("destro:"),
	DrainMana("destro:"),
	LifeTap("destro:"),
	DrainLife("destro:"),
	{ id = "destro:incinerate", spell = "Incinerate",
		why = "everything is up: Incinerate is your filler (25% more against Immolated targets)" },
	{ id = "destro:shadowbolt", spell = "Shadow Bolt", why = "everything is up: Shadow Bolt is your filler until you learn Incinerate" },
	WandMana("destro:")
)

M.specs.destruction = {
	title = "Destruction",
	summary = "Keep Immolate and Corruption up, Conflagrate on cooldown, Shadowburn to keep Shadow and Flame running, and fill with Incinerate (Shadow Bolt before 55).",
	source = "Icy Veins WoW Forever Destruction rotation (Nov 2026)",
	rules = destro,
	notes = {
		"Shadowburn needs a Soul Shard; don't cast it every time it's ready, only to keep Shadow and Flame's Fire bonus going (or to finish a mob).",
		"Bane of Havoc: on a mob that will live a while, it takes 15% of the damage you deal to other enemies. One target at a time.",
		"Three or more enemies: curse and banes while they gather, then Hellfire in the pack or Rain of Fire from range.",
	},
}
