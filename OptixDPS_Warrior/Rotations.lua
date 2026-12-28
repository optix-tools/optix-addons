-- Optix DPS - Warrior: rotations (WoW Forever, patch 1.60.1)
-- Sources: Conquest Capped WoW Forever Arms Warrior rotation; Method.gg WoW
-- Forever Fury Warrior rotation.
local ADDON, ns = ...
local M = ns.M
local Opt, Usable, Lives = M.Opt, M.Usable, M.Lives

local function Add(list, ...)
	for i = 1, select("#", ...) do
		local r = select(i, ...)
		if r.spell then list[#list + 1] = r else for _, x in ipairs(r) do list[#list + 1] = x end end
	end
	return list
end

local function Spend(n) return function(S) S.rage = math.max(0, (S.rage or 0) - n) end end

local function Shared(p)
	return {
		{ id = p .. "charge", spell = "Charge",
			when = function(S) return not S.combat and S.t == 0 and not S.close end,
			apply = function(S) S.rage = (S.rage or 0) + 9; S.close = true end,
			why = "open with Charge: Rage and a short stun" },
		{ id = p .. "shout", spell = "Battle Shout",
			when = function(S) return not S.shout end,
			apply = function(S) S.shout = true end,
			why = "Battle Shout is missing" },
		{ id = p .. "bloodrage", spell = "Bloodrage", offGCD = true,
			when = function(S) return S.combat and (S.rage or 0) < 20 end,
			apply = function(S) S.rage = (S.rage or 0) + 10 end,
			why = "short on Rage: Bloodrage" },
		{ id = p .. "victory", spell = "Victory Rush",
			when = function(S) return Usable("Victory Rush") == true and S.myHpPct and S.myHpPct < 0.8 end,
			why = "you just got a kill: Victory Rush heals you" },
	}
end

local function HeroicOrCleave(p)
	return {
		{ id = p .. "cleave", spell = "Cleave", offGCD = true, label = "Cleave with spare Rage",
			when = function(S) return (S.enemies or 1) >= 2 and (S.rage or 0) >= (tonumber(Opt("heroic")) or 60) and not (S.hpPct and S.hpPct < 0.2) end,
			apply = Spend(20),
			why = "a second enemy and spare Rage: Cleave (it replaces your next swing)" },
		{ id = p .. "heroic", spell = "Heroic Strike", offGCD = true, label = "Heroic Strike with spare Rage",
			when = function(S) return (S.rage or 0) >= (tonumber(Opt("heroic")) or 60) and not (S.hpPct and S.hpPct < 0.2) end,
			apply = Spend(15),
			why = "spare Rage: Heroic Strike (it replaces your next swing, so only with Rage left over)" },
	}
end

---------------------------------------------------------------------------
-- Arms
---------------------------------------------------------------------------
local arms = {}
Add(arms,
	Shared("arms:"),
	{ id = "arms:sweeping", spell = "Sweeping Strikes", offGCD = true,
		when = function(S) return (S.enemies or 1) >= 2 and Lives(S, 6) end,
		why = "two or more enemies that will live long enough: Sweeping Strikes" },
	{ id = "arms:rend", spell = "Rend", dot = true,
		when = function(S) return S:Missing("Rend", 0) and Lives(S, 9) end,
		why = "Rend is missing (don't refresh it early): it keeps Bloodthrill enabling Overpower" },
	{ id = "arms:overpower", spell = "Overpower",
		when = function(S) return S.overpower end,
		apply = function(S) S.overpower = false end,
		why = "Overpower is available (Bloodthrill or a dodge)" },
	{ id = "arms:spearing1", spell = "Spearing Strike", label = "Spearing Strike first on Giants and Dragonkin",
		when = function(S) return S.giant end,
		why = "a Giant or Dragonkin: Spearing Strike does 75% more weapon damage" },
	{ id = "arms:mortal", spell = "Mortal Strike",
		apply = Spend(30),
		why = "Mortal Strike on cooldown" },
	{ id = "arms:execute", spell = "Execute",
		when = function(S) return S.hpPct and S.hpPct < 0.2 end,
		why = "the target is below 20% health: Execute" },
	{ id = "arms:whirlwind", spell = "Whirlwind", aoe = true,
		when = function(S) return S.stance == "berserker" end,
		why = "3 or more enemies in Berserker Stance: Whirlwind" },
	{ id = "arms:reckless", spell = "Reckless Swings", offGCD = true,
		when = function(S) return Opt("reckless") and S.myHpPct and S.myHpPct > 0.5 end,
		why = "Reckless Swings on cooldown while your health allows" },
	{ id = "arms:slam", spell = "Slam",
		why = "Slam (with Improved Slam it doesn't delay your swing)" },
	{ id = "arms:spearing", spell = "Spearing Strike",
		why = "Spearing Strike after Slam" },
	{ id = "arms:sunder", spell = "Sunder Armor", dot = true,
		when = function(S) return Opt("sunder") and Lives(S, 15) end,
		why = "keep Sunder Armor stacked" },
	{ id = "arms:thunder", spell = "Thunder Clap", aoe = true,
		when = function(S) return S.close and not S.grouped and S:Missing("Thunder Clap", 1) end,
		why = "a pack on you: Thunder Clap" },
	HeroicOrCleave("arms:")
)

M.specs.arms = {
	title = "Arms",
	summary = "Rend when missing, Overpower whenever it lights up, Mortal Strike on cooldown, Slam and Spearing Strike to fill, Execute below 20%, and Heroic Strike only with spare Rage; Sweeping Strikes and Whirlwind on packs.",
	source = "Conquest Capped WoW Forever Arms Warrior rotation (patch 1.60.1)",
	rules = arms,
	notes = {
		"Bloodthrill makes Rend enable Overpower, so keep Rend up but don't refresh it early.",
		"Hold about 30 Rage as Mortal Strike comes back.",
		"Heroic Strike and Cleave replace your next swing, so they spend Rage instead of earning it. Use them last.",
		"Stances: Battle Stance for Overpower, Rend, Sweeping Strikes, and Spearing Strike; Berserker Stance for Whirlwind. Tactical Mastery keeps 25 Rage when you switch.",
	},
}

---------------------------------------------------------------------------
-- Fury
---------------------------------------------------------------------------
local fury = {}
Add(fury,
	Shared("fury:"),
	{ id = "fury:execute", spell = "Execute",
		when = function(S) return S.hpPct and S.hpPct < 0.2 end,
		why = "the target is below 20% health: Execute" },
	{ id = "fury:bloodthirst", spell = "Bloodthirst",
		why = "Bloodthirst on cooldown" },
	{ id = "fury:whirlwind", spell = "Whirlwind",
		when = function(S) return S.close end,
		why = "Whirlwind on cooldown" },
	{ id = "fury:overpower", spell = "Overpower",
		when = function(S) return S.overpower end,
		apply = function(S) S.overpower = false end,
		why = "Overpower is available" },
	{ id = "fury:sunder", spell = "Sunder Armor", dot = true,
		when = function(S) return Opt("sunder") and Lives(S, 15) end,
		why = "keep Sunder Armor stacked" },
	HeroicOrCleave("fury:")
)

M.specs.fury = {
	title = "Fury",
	summary = "Battle Shout, Execute below 20%, Bloodthirst and Whirlwind on cooldown, Overpower when it's available, and Heroic Strike or Cleave above 60 Rage.",
	source = "Method.gg WoW Forever Fury Warrior rotation (patch 1.60.1)",
	rules = fury,
	notes = {
		"Fury in WoW Forever plays much as it did in Classic: Bloodthirst and Whirlwind on cooldown, spare Rage into Heroic Strike.",
		"Execute takes priority once the enemy drops below 20% health.",
	},
}
