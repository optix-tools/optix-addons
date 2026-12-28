-- Optix DPS - Hunter: talent builds (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local M = ns.M

M.builds.beastmastery = {
	{
		key = "leveling",
		title = "Beast Mastery leveling (Summon Hawk, Bestial Wrath)",
		summary = "Deadly Aspects, Focused Fire, Pathfinding, Bestial Swiftness, Unleashed Fury, Summon Hawk at 25, Ferocity, Intimidation at 30, Bestial Discipline, Frenzy, and Bestial Wrath at 40; then Marksmanship for Lethal Attacks, Hawk Eye, Careful Aim, Rapid Killing, and Mortal Shots. Ends 31/20/0 at 60.",
		source = "Kargoz's 1-60 Beast Mastery leveling guide (Mobalytics, WoW Forever)",
		order = {
			"Deadly Aspects", 5, "Focused Fire", 2, "Pathfinding", 2, "Improved Revive Pet", 1, "Bestial Swiftness", 1,
			"Unleashed Fury", 4, "Summon Hawk", 1, "Unleashed Fury", 1, "Ferocity", 3, "Intimidation", 1, "Ferocity", 2,
			"Bestial Discipline", 2, "Frenzy", 4, "Spirit Bond", 1, "Bestial Wrath", 1,
			"Lethal Attacks", 5, "Hawk Eye", 3, "Careful Aim", 5, "Rapid Killing", 2, "Mortal Shots", 5,
		},
	},
}

M.builds.marksmanship = {
	{
		key = "leveling",
		title = "Marksmanship leveling",
		summary = "Lethal Attacks, Careful Aim, Rapid Killing, Efficiency, Trueshot Aura at 25, Mortal Shots, Rapid Recuperation, Ranged Weapon Specialization; then Beast Mastery for your pet (Deadly Aspects, Focused Fire, Endurance Training, Bestial Swiftness, Unleashed Fury), Scatter Shot, and Improved Arcane Shot. Ends 15/36/0 at 60.",
		source = "timesaver.gg WoW Forever Marksmanship Hunter talents (Wowhead leveling build, patch 1.60.1)",
		order = {
			"Lethal Attacks", 5, "Careful Aim", 5, "Rapid Killing", 2, "Efficiency", 3, "Trueshot Aura", 1,
			"Mortal Shots", 4, "Rapid Recuperation", 2, "Mortal Shots", 1, "Efficiency", 2,
			"Ranged Weapon Specialization", 5, "Deadly Aspects", 5, "Focused Fire", 2, "Endurance Training", 3,
			"Bestial Swiftness", 1, "Scatter Shot", 1, "Unleashed Fury", 4, "Improved Arcane Shot", 5,
		},
	},
}

-- No published Survival level order yet; the rotation works without one.
M.builds.survival = {}

M.TALENT_TREE = {}
for tree, list in pairs({
	["Beast Mastery"] = { "Deadly Aspects", "Focused Fire", "Pathfinding", "Improved Revive Pet", "Bestial Swiftness",
		"Unleashed Fury", "Summon Hawk", "Ferocity", "Intimidation", "Bestial Discipline", "Frenzy", "Spirit Bond",
		"Bestial Wrath", "Endurance Training", "Improved Aspect of the Monkey" },
	Marksmanship = { "Lethal Attacks", "Hawk Eye", "Careful Aim", "Lone Wolf", "Rapid Killing", "Mortal Shots",
		"Efficiency", "Improved Arcane Shot", "Trueshot Aura", "Rapid Recuperation", "Scatter Shot",
		"Ranged Weapon Specialization" },
	Survival = { "Survivalist", "Entrapment" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
