-- Optix DPS - Warrior: talent builds (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local M = ns.M

M.builds.arms = {
	{
		key = "leveling",
		title = "Arms leveling",
		summary = "Improved Rend, Deflection, Improved Overpower, Improved Charge, Deep Wounds, Spearing Strike, Two-Handed Weapon Specialization, Impale, Sweeping Strikes, Bloodthrill, Weaponmaster, Improved Slam, Mortal Strike at 40, then Fury (Cruelty, Unbridled Wrath, Enrage, Piercing Howl, Reckless Swings, Lingering Rage). Ends 32/19/0.",
		source = "kami-labs.fr WoW Forever Arms Warrior leveling build (talents by level range)",
		order = {
			"Improved Rend", 3, "Deflection", 3, "Improved Overpower", 2, "Improved Charge", 2,
			"Deep Wounds", 3, "Deflection", 2, "Spearing Strike", 1, "Two-Handed Weapon Specialization", 3, "Impale", 1,
			"Sweeping Strikes", 1, "Bloodthrill", 2, "Impale", 1, "Weaponmaster", 5, "Improved Slam", 1,
			"Mortal Strike", 1, "Improved Slam", 1, "Cruelty", 5, "Unbridled Wrath", 3,
			"Unbridled Wrath", 2, "Enrage", 5, "Piercing Howl", 1, "Reckless Swings", 1, "Lingering Rage", 2,
		},
	},
}

M.builds.fury = {
	{
		key = "leveling",
		title = "Fury leveling",
		summary = "Cruelty, Unbridled Wrath, Enrage, Blood Craze, Reckless Swings, Dual Wield Specialization, Death Wish, Gore Drinker, Flurry, Improved Whirlwind, Bloodthirst at 40, Furious Precision, Improved Execute, Improved Berserker Rage, then Arms (Deflection, Improved Overpower, Improved Tactical Mastery, Anger Management). Ends 11/40/0.",
		source = "kami-labs.fr WoW Forever Fury Warrior leveling build (talents by level range)",
		order = {
			"Cruelty", 5, "Unbridled Wrath", 5,
			"Enrage", 2, "Blood Craze", 3, "Reckless Swings", 1, "Dual Wield Specialization", 4,
			"Death Wish", 1, "Gore Drinker", 2, "Dual Wield Specialization", 1, "Enrage", 1, "Flurry", 3, "Improved Whirlwind", 2,
			"Bloodthirst", 1, "Enrage", 2, "Furious Precision", 3, "Deflection", 4,
			"Improved Execute", 2, "Improved Berserker Rage", 2, "Deflection", 1, "Improved Overpower", 2, "Improved Tactical Mastery", 3, "Anger Management", 1,
		},
	},
}

M.TALENT_TREE = {}
for tree, list in pairs({
	Arms = { "Improved Rend", "Deflection", "Improved Overpower", "Improved Charge", "Deep Wounds", "Spearing Strike",
		"Two-Handed Weapon Specialization", "Impale", "Sweeping Strikes", "Bloodthrill", "Weaponmaster", "Improved Slam",
		"Mortal Strike", "Improved Tactical Mastery", "Anger Management" },
	Fury = { "Cruelty", "Unbridled Wrath", "Enrage", "Piercing Howl", "Reckless Swings", "Lingering Rage", "Blood Craze",
		"Dual Wield Specialization", "Death Wish", "Gore Drinker", "Flurry", "Improved Whirlwind", "Bloodthirst",
		"Furious Precision", "Improved Execute", "Improved Berserker Rage" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
