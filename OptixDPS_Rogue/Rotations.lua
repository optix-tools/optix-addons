-- Optix DPS - Rogue: rotations (WoW Forever, patch 1.60.1)
-- Source: Conquest Capped WoW Forever Combat Rogue rotation.
local ADDON, ns = ...
local M = ns.M
local Opt, Usable, Lives = M.Opt, M.Usable, M.Lives

local function Builder(S) S.combo = math.min(5, (S.combo or 0) + 1) end

local combat = {
	{ id = "cb:opener", spell = "Cheap Shot", label = "Opener from Stealth",
		when = function(S) return S.stealthed and Opt("opener") == "Cheap Shot" end,
		apply = function(S) S.stealthed = false; S.combo = math.min(5, (S.combo or 0) + 2) end,
		why = "you're in Stealth: open with Cheap Shot" },
	{ id = "cb:garrote", spell = "Garrote", label = "Garrote from Stealth",
		when = function(S) return S.stealthed and (Opt("opener") == "Garrote" or Opt("opener") == "Cheap Shot") end,
		apply = function(S) S.stealthed = false; Builder(S) end,
		why = "you're in Stealth: open with Garrote" },
	{ id = "cb:ambush", spell = "Ambush", label = "Ambush from Stealth",
		when = function(S) return S.stealthed end,
		apply = function(S) S.stealthed = false; S.combo = math.min(5, (S.combo or 0) + 2) end,
		why = "you're in Stealth: open with Ambush (dagger, from behind)" },
	{ id = "cb:snd", spell = "Slice and Dice",
		when = function(S) return (S.combo or 0) >= 1 and (S.sndLeft or 0) - (S.t or 0) <= 2 and Lives(S, 8) end,
		apply = function(S) S.sndLeft = (S.t or 0) + 6 + 3 * (S.combo or 1); S.combo = 0 end,
		why = "keep Slice and Dice up: it's about to run out (or isn't up)" },
	{ id = "cb:flurry", spell = "Blade Flurry", offGCD = true,
		when = function(S) return (S.enemies or 1) >= 2 or Opt("flurry") end,
		why = "a second target is in reach: Blade Flurry (every hit strikes one more enemy)" },
	{ id = "cb:rush", spell = "Adrenaline Rush", offGCD = true,
		when = function(S) return (S.boss or S.elite or (S.enemies or 1) >= 2) and S.energy and S.energy < 40 end,
		why = "Energy is low on a tough fight: Adrenaline Rush doubles your Energy regeneration" },
	{ id = "cb:shank", spell = "Shank",
		when = function(S) return S.energy and S.energyMax and S.energy <= S.energyMax - 40 end,
		apply = function(S) S.energy = (S.energy or 0) + 35 end,
		why = "you're at least 40 Energy below the cap: Shank gives 40 Energy" },
	{ id = "cb:riposte", spell = "Riposte",
		when = function(S) return S:Proc("Riposte") or Usable("Riposte") == true end,
		why = "you parried: Riposte" },
	{ id = "cb:eviscerate", spell = "Eviscerate",
		when = function(S) return (S.combo or 0) >= 5 and ((S.sndLeft or 0) - (S.t or 0) > 2 or not Lives(S, 8)) end,
		apply = function(S) S.combo = 0 end,
		why = "5 combo points and Slice and Dice has time left: Eviscerate" },
	{ id = "cb:finish", spell = "Eviscerate", label = "Eviscerate to finish",
		when = function(S) return (S.combo or 0) >= 2 and not Lives(S, 4) end,
		apply = function(S) S.combo = 0 end,
		why = "the mob is about to die: spend your combo points on Eviscerate" },
	{ id = "cb:ss", spell = "Sinister Strike",
		apply = Builder,
		why = "build combo points with Sinister Strike" },
}

M.specs.combat = {
	title = "Combat",
	summary = "Keep Slice and Dice up, Shank when you're 40+ Energy below the cap, Riposte after a parry, Eviscerate at 5 combo points, and Sinister Strike to build; Blade Flurry when a second target is in reach and Adrenaline Rush when Energy is low.",
	source = "Conquest Capped WoW Forever Combat Rogue rotation (patch 1.60.1)",
	rules = combat,
	notes = {
		"Don't use Rupture as Combat: Eviscerate deals more damage.",
		"Don't sit at the Energy cap: Energy past the cap is wasted. Pool a little shortly before Slice and Dice ends.",
		"Poised: waiting out of combat at full Energy makes your first ability cheaper.",
		"Combat has no true AoE. Blade Flurry makes every hit strike one more nearby enemy.",
		"Assassination and Subtlety rotations are on the way.",
	},
}
