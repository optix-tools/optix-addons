-- Optix DPS - Shaman: talent builds (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local M = ns.M

M.builds.enhancement = {
	{
		key = "leveling",
		title = "Enhancement leveling",
		summary = "Thundering Strikes, Mental Dexterity, Ancestral Knowledge, Shamanistic Focus, Elemental Weapons, Stormstrike, Improved Ghost Wolf, Flurry, Improved Stormstrike, Restoration for Tidal Focus and Mindfulness, then Mental Quickness, Maelstrom Weapon, Rage of the Farseer, Spirit Weapons, and Concussion.",
		source = "kami-labs.fr WoW Forever Enhancement Shaman leveling build (talents by level range)",
		order = {
			"Thundering Strikes", 5, "Mental Dexterity", 3, "Ancestral Knowledge", 2,
			"Shamanistic Focus", 1, "Elemental Weapons", 3, "Ancestral Knowledge", 1, "Stormstrike", 1, "Improved Ghost Wolf", 2, "Flurry", 2,
			"Improved Stormstrike", 2, "Tidal Focus", 5, "Mindfulness", 3,
			"Mental Quickness", 2, "Flurry", 1, "Maelstrom Weapon", 4, "Totemic Focus", 2, "Water Shield", 1,
			"Maelstrom Weapon", 1, "Rage of the Farseer", 1, "Spirit Weapons", 1, "Flurry", 2, "Ancestral Knowledge", 2, "Concussion", 4,
		},
	},
}

M.builds.elemental = {
	{
		key = "leveling",
		title = "Elemental leveling",
		summary = "Concussion, Elemental Alacrity, Call of Flame, Elemental Focus, Convection, Trial by Fire, Eye of the Storm, Lightning Overload, Elemental Fury, Lightning Mastery at 40, then Restoration (Tidal Focus, Mindfulness) and Enhancement (Thundering Strikes, Ancestral Knowledge). Ends 33/7/11.",
		source = "kami-labs.fr WoW Forever Elemental Shaman leveling build (talents by level range)",
		order = {
			"Concussion", 5, "Elemental Alacrity", 3, "Call of Flame", 2,
			"Elemental Focus", 1, "Call of Flame", 1, "Convection", 3, "Earthbound", 1, "Trial by Fire", 2, "Eye of the Storm", 2,
			"Call of Thunder", 1, "Lightning Overload", 3, "Eye of the Storm", 1, "Elemental Fury", 5,
			"Lightning Mastery", 1, "Tidal Focus", 5, "Mindfulness", 3, "Improved Reincarnation", 1,
			"Convection", 2, "Improved Reincarnation", 1, "Water Shield", 1, "Thundering Strikes", 5, "Ancestral Knowledge", 2,
		},
	},
}

M.TALENT_TREE = {}
for tree, list in pairs({
	Enhancement = { "Thundering Strikes", "Mental Dexterity", "Ancestral Knowledge", "Shamanistic Focus", "Elemental Weapons", "Stormstrike",
		"Improved Ghost Wolf", "Flurry", "Improved Stormstrike", "Mental Quickness", "Maelstrom Weapon", "Rage of the Farseer", "Spirit Weapons" },
	Restoration = { "Tidal Focus", "Mindfulness", "Totemic Focus", "Water Shield", "Improved Reincarnation" },
	["Elemental Combat"] = { "Concussion", "Elemental Alacrity", "Call of Flame", "Elemental Focus", "Convection", "Earthbound", "Trial by Fire",
		"Eye of the Storm", "Call of Thunder", "Lightning Overload", "Elemental Fury", "Lightning Mastery" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
