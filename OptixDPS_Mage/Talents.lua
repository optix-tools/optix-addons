-- Optix DPS - Mage: talent builds (WoW Forever, patch 1.60.1)
-- Each build lists where every point goes from level 10 to 60, in order.
-- Names must match the in-game talent names; Optix DPS finds them in your
-- talent trees and flags any it can't find.
local ADDON, ns = ...
local M = ns.M

M.builds.frost = {
	{
		key = "leveling",
		title = "Frost leveling (Ice Lance and Shatter)",
		summary = "Improved Frostbolt and Frostbite first, Ice Lance at 20, Ice Shards, Ice Block, and Shatter, then Fingers of Frost, Cold Snap, and Winter's Chill, Ice Barrier at 40, and Arcane for Improved Channeling, Missile Barrage, and Arcane Concentration. Ends 12/0/39 at 60.",
		source = "kami-labs.fr Frost Mage leveling build (level 10 to 60), WoW Forever",
		order = {
			"Improved Frostbolt", 5, "Precision", 3, "Frostbite", 2,
			"Ice Lance", 1, "Ice Shards", 5, "Ice Block", 1, "Shatter", 3,
			"Fingers of Frost", 2, "Cold Snap", 1, "Improved Cone of Cold", 2, "Winter's Chill", 5,
			"Ice Barrier", 1, "Improved Cone of Cold", 1, "Frostbite", 1, "Frost Channeling", 3, "Improved Blizzard", 3,
			"Improved Channeling", 5, "Missile Barrage", 1, "Arcane Subtlety", 2, "Arcane Concentration", 4,
		},
	},
}

M.builds.fire = {
	{
		key = "leveling",
		title = "Fire leveling (Heating Up)",
		summary = "Accelerant and Incineration first, Pyroblast at 21, Improved Fire Blast, Ignite, and Heating Up, Arcane for Improved Channeling and Missile Barrage in the 30s, then Critical Mass, Burning Soul, Fire Power, Combustion at 50, and Arcane Concentration, Arcane Blast, and Arcane Meditation. Ends 18/31/2 at 60.",
		source = "timesaver.gg WoW Forever Fire Mage guide, level-by-level order (patch 1.60.1)",
		order = {
			"Accelerant", 5, "Precision", 1, "Incineration", 5, "Pyroblast", 1, "Improved Fire Blast", 2,
			"Ignite", 2, "Heating Up", 1, "Ignite", 3, "Improved Channeling", 5, "Missile Barrage", 2,
			"Arcane Subtlety", 2, "Flame Throwing", 2, "Critical Mass", 3, "Burning Soul", 1, "Fire Power", 3,
			"Burning Soul", 2, "Combustion", 1, "Precision", 1, "Arcane Concentration", 5, "Arcane Blast", 1,
			"Arcane Meditation", 3,
		},
	},
}

M.builds.arcane = {
	{
		key = "leveling",
		title = "Arcane leveling (Arcane Blast)",
		summary = "Arcane first, with Arcane Blast at 20, then Missile Barrage, Arcane Wrath, Presence of Mind, Arcane Mind, Arcane Instability, and Arcane Power, then Frost (Improved Frostbolt, Precision, Frostbite) and Incineration. Ends 35/5/11 at 60. The guide gives the talents but no level order, so this order is Optix DPS's.",
		source = "timesaver.gg WoW Forever Arcane Mage guide (patch 1.60.1); order arranged by Optix DPS",
		order = {
			"Improved Channeling", 5, "Arcane Subtlety", 2, "Arcane Concentration", 3, "Arcane Blast", 1,
			"Arcane Concentration", 2, "Missile Barrage", 2, "Magic Absorption", 1, "Arcane Geometry", 2,
			"Arcane Impact", 3, "Arcane Meditation", 3, "Arcane Wrath", 1, "Presence of Mind", 1, "Arcane Mind", 5,
			"Arcane Instability", 3, "Arcane Power", 1, "Improved Frostbolt", 5, "Precision", 3, "Frostbite", 3,
			"Incineration", 5,
		},
	},
}

-- which tree each talent is in (used when the game reports talents without trees)
M.TALENT_TREE = {}
for tree, list in pairs({
	Arcane = { "Improved Channeling", "Arcane Subtlety", "Arcane Concentration", "Missile Barrage", "Arcane Blast",
		"Arcane Meditation", "Wand Specialization", "Arcane Resilience", "Magic Absorption", "Arcane Geometry",
		"Arcane Impact", "Arcane Shielding", "Improved Counterspell", "Arcane Wrath", "Presence of Mind",
		"Arcane Mind", "Arcane Instability", "Arcane Power" },
	Fire = { "Incineration", "Accelerant", "Ignite", "Flame Throwing", "Impact", "Burning Soul",
		"Improved Flamestrike", "Pyroblast", "Improved Fire Blast", "Improved Scorch", "Improved Fire Ward",
		"Heating Up", "Master of Elements", "Critical Mass", "Blast Wave", "Fire Power", "Combustion" },
	Frost = { "Improved Frostbolt", "Precision", "Ice Shards", "Frostbite", "Permafrost", "Frost Channeling",
		"Ice Lance", "Arctic Reach", "Ice Block", "Shatter", "Cold Snap", "Fingers of Frost", "Ice Barrier",
		"Frost Warding", "Improved Frost Nova", "Improved Blizzard", "Improved Cone of Cold", "Winter's Chill" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
