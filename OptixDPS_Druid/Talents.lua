-- Optix DPS - Druid: talent builds (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local M = ns.M

M.builds.balance = {
	{
		key = "leveling",
		title = "Balance (core build)",
		summary = "Starlight Wrath, Moonglow, Moon and Stars, Nature's Majesty, Insect Swarm at 25, Vengeance, Eclipse, Nature's Grace, Genesis, Moonkin Form at 40, then Restoration for Nature's Focus, Reflection, and Naturalist. 31/0/13 at 53; the last 7 points are free (the guide suggests Improved Entangling Roots, Overgrowth, and Improved Starfire).",
		source = "timesaver.gg WoW Forever Balance Druid talents (patch 1.60.1)",
		order = {
			"Starlight Wrath", 5, "Moonglow", 3, "Moon and Stars", 2, "Nature's Majesty", 2, "Nature's Splendor", 1,
			"Nature's Reach", 2, "Insect Swarm", 1, "Vengeance", 5, "Eclipse", 3, "Nature's Grace", 1, "Genesis", 5,
			"Moonkin Form", 1, "Nature's Focus", 5, "Reflection", 3, "Naturalist", 5,
			"Improved Starfire", 2, "Improved Entangling Roots", 3, "Overgrowth", 2,
		},
	},
}

M.builds.feral = {
	{
		key = "leveling",
		title = "Feral leveling (cat and bear)",
		summary = "Furor, Feral Swiftness, Feral Instinct, Feral Charge at 20, Sharpened Claws, Shredding Attacks, Predatory Strikes, Blood Frenzy, Leader of the Pack at 30, Natural Instinct, Rend and Tear, Shifting Power at 40, then Heart of the Wild, Naturalist, Genesis, Nature's Majesty, Savage Fury, and Ferocity. Ends 7/34/10 at 60.",
		source = "timesaver.gg WoW Forever Feral Druid guide, order by level (Maxroll build, patch 1.60.1)",
		order = {
			"Furor", 5, "Feral Swiftness", 2, "Feral Instinct", 3, "Feral Charge", 1, "Sharpened Claws", 2,
			"Shredding Attacks", 2, "Predatory Discipline", 1, "Predatory Strikes", 3, "Blood Frenzy", 1,
			"Leader of the Pack", 1, "Natural Instinct", 2, "Blood Frenzy", 1, "Shredding Attacks", 1,
			"Rend and Tear", 5, "Shifting Power", 1, "Heart of the Wild", 5, "Naturalist", 5, "Genesis", 5,
			"Nature's Majesty", 2, "Savage Fury", 2, "Ferocity", 1,
		},
	},
}

-- one talent build does both Cat and Bear while leveling
M.builds.bear = M.builds.feral

M.TALENT_TREE = {}
for tree, list in pairs({
	Balance = { "Starlight Wrath", "Improved Wrath", "Moonglow", "Moon and Stars", "Nature's Majesty", "Nature's Splendor",
		"Nature's Reach", "Insect Swarm", "Vengeance", "Eclipse", "Nature's Grace", "Genesis", "Moonkin Form",
		"Improved Starfire", "Improved Entangling Roots", "Overgrowth", "Improved Moonfire" },
	["Feral Combat"] = { "Ferocity", "Furor", "Feral Swiftness", "Feral Instinct", "Shredding Attacks", "Savage Fury",
		"Feral Charge", "Sharpened Claws", "Predatory Strikes", "Predatory Discipline", "Blood Frenzy",
		"Leader of the Pack", "Natural Instinct", "Rend and Tear", "Shifting Power", "Lacerate", "Primal Bite" },
	Restoration = { "Heart of the Wild", "Naturalist", "Nature's Focus", "Reflection" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
