-- Optix DPS - Warlock: talent builds (WoW Forever, patch 1.60.1)
-- Each build lists where every point goes from level 10 to 60, in order.
-- Names must match the in-game talent names; Optix DPS finds them in your
-- talent trees and flags any it can't find.
local ADDON, ns = ...
local M = ns.M

M.builds.affliction = {
	{
		key = "leveling",
		title = "Affliction leveling (Wrack)",
		summary = "Instant Corruption first, then drains and Soul Harvest for sustain, Nightfall, Siphon Life at 30, Soul Siphon, Shadow Mastery, and Wrack at 40. Ends 39/12/0 at 60.",
		source = "allthings.how Affliction talent order (after the November 10 Wrack hotfix)",
		order = {
			"Improved Corruption", 5, "Improved Drains", 3, "Soul Harvest", 2, "Amplify Curse", 1,
			"Fel Concentration", 3, "Improved Bane of Agony", 1, "Curse of Exhaustion", 1, "Nightfall", 2,
			"Malevolence", 2, "Siphon Life", 1, "Soul Siphon", 3, "Malevolence", 1, "Shadow Mastery", 5,
			"Wrack", 1, "Malevolence", 2, "Pandemic", 3, "Improved Bane of Agony", 1, "Suppression", 5,
			"Improved Life Tap", 2, "Grim Reach", 2, "Demonic Embrace", 5,
		},
	},
}

M.builds.demonology = {
	{
		key = "leveling",
		title = "Demonology leveling (Demonic Pact)",
		summary = "Pet damage and survival first, Soul Link at 30, Master Demonologist, and Demonic Pact at 40; then Improved Corruption, Suppression, and Demonic Embrace. Ends 15/36/0 at 60.",
		source = "foreverguide.onrender.com level-by-level Demonology order (based on Maxroll)",
		order = {
			"Unholy Power", 5, "Demonic Energies", 2, "Fel Vitality", 3, "Improved Sayaad", 3,
			"Master Summoner", 2, "Demonic Brand", 3, "Fel Domination", 1, "Demonic Sacrifice", 1,
			"Soul Link", 1, "Demonic Knowledge", 3, "Improved Health Funnel", 1, "Master Demonologist", 5,
			"Demonic Pact", 1, "Improved Corruption", 5, "Suppression", 4, "Demonic Embrace", 5,
			"Improved Life Tap", 2, "Pandemic", 3, "Suppression", 1,
		},
	},
}

M.builds.destruction = {
	{
		key = "leveling",
		title = "Destruction leveling (Incinerate)",
		summary = "Faster casts (Bane) and Aftermath first, Shadowburn at 20, Conflagrate at 25, a stop in Demonology for Unholy Power, then Bane of Havoc, Shadow and Flame, and Incinerate at 55. Ends 10/7/34 at 60.",
		source = "foreverguide.onrender.com level-by-level Destruction order (based on Maxroll)",
		order = {
			"Bane", 5, "Aftermath", 5, "Shadowburn", 1, "Cataclysm", 3, "Ruin", 1, "Conflagrate", 1,
			"Unholy Power", 5, "Demonic Energies", 2, "Suppression", 3, "Improved Life Tap", 2,
			"Improved Drains", 3, "Agonizing Flames", 3, "Ruin", 1, "Bane of Havoc", 1,
			"Fire and Brimstone", 3, "Ruin", 1, "Shadow and Flame", 5, "Incinerate", 1, "Ruin", 2,
			"Suppression", 2, "Molten Skin", 1,
		},
	},
}

-- which tree each talent is in (used when the game reports talents without trees)
M.TALENT_TREE = {}
for tree, list in pairs({
	Affliction = { "Improved Corruption", "Improved Drains", "Soul Harvest", "Amplify Curse", "Fel Concentration",
		"Improved Bane of Agony", "Curse of Exhaustion", "Nightfall", "Malevolence", "Siphon Life", "Soul Siphon",
		"Shadow Mastery", "Wrack", "Pandemic", "Suppression", "Improved Life Tap", "Grim Reach" },
	Demonology = { "Demonic Embrace", "Unholy Power", "Demonic Energies", "Fel Vitality", "Improved Sayaad",
		"Master Summoner", "Demonic Brand", "Fel Domination", "Demonic Sacrifice", "Soul Link", "Demonic Knowledge",
		"Improved Health Funnel", "Master Demonologist", "Demonic Pact", "Demonic Aegis", "Decimation", "Improved Felhunter" },
	Destruction = { "Bane", "Aftermath", "Shadowburn", "Cataclysm", "Ruin", "Conflagrate", "Agonizing Flames",
		"Bane of Havoc", "Fire and Brimstone", "Shadow and Flame", "Incinerate", "Molten Skin", "Destructive Reach",
		"Intensity", "Pyroclasm", "Improved Shadow Bolt" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
