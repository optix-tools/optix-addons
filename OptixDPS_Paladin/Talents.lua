-- Optix DPS - Paladin: talent builds (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local M = ns.M

M.builds.retribution = {
	{
		key = "leveling",
		title = "Retribution leveling",
		summary = "Deflection, Conviction, Improved Judgement, Seal of Command at 22, Sanctified Judgement, Two-Handed Weapon Specialization, Vengeance, Repentance, Champion of the Light, Unsealed Wrath at 40, then Holy (Divine Strength, Reverence, Improved Seals) and Protection (Divine Intellect, Precision).",
		source = "kami-labs.fr WoW Forever Retribution Paladin leveling build (talents by level range)",
		order = {
			"Deflection", 5, "Conviction", 3, "Improved Judgement", 2,
			"Pursuit of Justice", 2, "Seal of Command", 1, "Sanctified Judgement", 3, "Two-Handed Weapon Specialization", 3, "Sacred Arbiter", 1,
			"Vengeance", 3, "Repentance", 1, "Benediction", 1, "Champion of the Light", 5,
			"Unsealed Wrath", 1, "Divine Strength", 5, "Reverence", 2, "Improved Seals", 2,
			"Improved Seals", 3, "Divine Intellect", 5, "Precision", 3,
		},
	},
}

M.TALENT_TREE = {}
for tree, list in pairs({
	Retribution = { "Deflection", "Conviction", "Improved Judgement", "Pursuit of Justice", "Seal of Command", "Sanctified Judgement",
		"Two-Handed Weapon Specialization", "Sacred Arbiter", "Vengeance", "Repentance", "Benediction", "Champion of the Light", "Unsealed Wrath" },
	Holy = { "Divine Strength", "Reverence", "Improved Seals" },
	Protection = { "Divine Intellect", "Precision" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
