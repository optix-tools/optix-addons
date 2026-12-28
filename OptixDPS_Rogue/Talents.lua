-- Optix DPS - Rogue: talent builds (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local M = ns.M

M.builds.combat = {
	{
		key = "leveling",
		title = "Combat leveling",
		summary = "Efficient Strikes, Coup de Grace, Deflection, Remorseless Attacks, Precision, Riposte, Endurance, Weapon Expertise, Aggression, Blade Flurry at 32, Hack and Slash, Flash of Steel, Adrenaline Rush at 42, then Assassination (Malice, Improved Slice and Dice, Vigor, Lethality, Cold Blood).",
		source = "kami-labs.fr WoW Forever Combat Rogue leveling build (talents by level range)",
		order = {
			"Efficient Strikes", 2, "Coup de Grace", 3, "Deflection", 3, "Remorseless Attacks", 2,
			"Precision", 3, "Riposte", 1, "Endurance", 2, "Lightning Reflexes", 1, "Weapon Expertise", 2, "Aggression", 1,
			"Aggression", 2, "Blade Flurry", 1, "Dual Wield Specialization", 2, "Hack and Slash", 2, "Flash of Steel", 3,
			"Flash of Steel", 2, "Adrenaline Rush", 1, "Hack and Slash", 3, "Malice", 3, "Improved Slice and Dice", 1,
			"Flawless Execution", 1, "Improved Slice and Dice", 2, "Malice", 2, "Vigor", 2, "Blood Splatter", 1, "Lethality", 2, "Cold Blood", 1,
		},
	},
}

M.TALENT_TREE = {}
for tree, list in pairs({
	Combat = { "Efficient Strikes", "Coup de Grace", "Deflection", "Precision", "Riposte", "Endurance", "Lightning Reflexes",
		"Weapon Expertise", "Aggression", "Blade Flurry", "Dual Wield Specialization", "Hack and Slash", "Flash of Steel",
		"Adrenaline Rush", "Flawless Execution" },
	Assassination = { "Remorseless Attacks", "Malice", "Improved Slice and Dice", "Vigor", "Blood Splatter", "Lethality", "Cold Blood" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
