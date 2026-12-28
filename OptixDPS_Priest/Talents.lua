-- Optix DPS - Priest: talent builds (WoW Forever, patch 1.60.1)
local ADDON, ns = ...
local M = ns.M

M.builds.shadow = {
	{
		key = "leveling",
		title = "Shadow leveling",
		summary = "Spirit Tap, Improved Shadow Word: Pain, Wand Specialization, Shadow Reach, Shadow Focus, Mind Flay at 24, Improved Mind Flay, Vampiric Embrace, Shadow Weaving, Silence, Devouring Contagion, Early Demise, Darkness, Shadowform at 44, then Twilight Focus and Discipline (Twin Disciplines, Mental Strength, Meditation, Inner Focus).",
		source = "kami-labs.fr WoW Forever Shadow Priest leveling build (talents by level range)",
		order = {
			"Spirit Tap", 5, "Improved Shadow Word: Pain", 2, "Shadow Reach", 1, "Wand Specialization", 2,
			"Shadow Reach", 1, "Shadow Focus", 3, "Mind Flay", 1, "Improved Mind Flay", 2, "Vampiric Embrace", 1, "Shadow Weaving", 2,
			"Shadow Weaving", 1, "Shadow Focus", 2, "Silence", 1, "Devouring Contagion", 2, "Improved Mind Blast", 1, "Early Demise", 2, "Darkness", 1,
			"Darkness", 4, "Shadowform", 1, "Twilight Focus", 3, "Twin Disciplines", 2,
			"Twin Disciplines", 3, "Mental Strength", 4, "Meditation", 3, "Inner Focus", 1,
		},
	},
}

M.TALENT_TREE = {}
for tree, list in pairs({
	["Shadow Magic"] = { "Spirit Tap", "Improved Shadow Word: Pain", "Shadow Reach", "Shadow Focus", "Mind Flay", "Improved Mind Flay",
		"Vampiric Embrace", "Shadow Weaving", "Silence", "Devouring Contagion", "Improved Mind Blast", "Early Demise", "Darkness", "Shadowform" },
	Discipline = { "Wand Specialization", "Twin Disciplines", "Mental Strength", "Meditation", "Inner Focus" },
	Holy = { "Twilight Focus" },
}) do
	for _, name in ipairs(list) do M.TALENT_TREE[name] = tree end
end
