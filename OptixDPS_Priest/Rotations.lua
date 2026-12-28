-- Optix DPS - Priest: rotations (WoW Forever, patch 1.60.1)
-- Sources: Conquest Capped WoW Forever Shadow Priest rotation; Method.gg
-- WoW Forever Shadow Priest rotation.
local ADDON, ns = ...
local M = ns.M
local Opt, Lives = M.Opt, M.Lives

local shadow = {
	{ id = "sh:form", spell = "Shadowform",
		when = function(S) return not S.shadowform and not S.combat end,
		apply = function(S) S.shadowform = true end,
		why = "enter Shadowform (it halves your Shadow spell costs)" },
	{ id = "sh:swdmove", spell = "Shadow Word: Death", label = "Shadow Word: Death while moving",
		when = function(S) return Opt("swd") and S.moving and S.hpPct and S.hpPct < 0.5 end,
		why = "you're moving: an instant Shadow Word: Death on a mob that's likely to die from it" },
	{ id = "sh:embrace", spell = "Vampiric Embrace",
		when = function(S) return not S.embrace and S:Missing("Vampiric Embrace", 1) and Lives(S, 10) end,
		apply = function(S) S.embrace = true end,
		why = "keep Vampiric Embrace up: it heals your party for 20% of your damage" },
	{ id = "sh:swp", spell = "Shadow Word: Pain", dot = true,
		when = function(S) return S:Missing("Shadow Word: Pain", 0) and Lives(S, 10) end,
		why = "Shadow Word: Pain is missing on a mob that will live 10+ seconds (recast it when it falls off, not early)" },
	{ id = "sh:plague", spell = "Devouring Plague", dot = true,
		when = function(S) return S:Missing("Devouring Plague", 0) and Lives(S, 8) end,
		why = "Devouring Plague is ready (its cooldown matches its duration)" },
	{ id = "sh:swd", spell = "Shadow Word: Death", label = "Shadow Word: Death to finish",
		when = function(S)
			if not Opt("swd") or not S.hpPct then return false end
			if S.boss then return S.hpPct <= 0.2 end
			return S.hpPct <= 0.15
		end,
		why = "the mob should die from it, so there's no backlash" },
	{ id = "sh:blast", spell = "Mind Blast",
		why = "Mind Blast on cooldown" },
	{ id = "sh:wandfinish", spell = "Shoot", label = "Wand to finish", channel = 1.5,
		when = function(S) return Opt("wand") and S.wand and S.hpPct and S.hpPct < 0.1 and not S.boss end,
		why = "the mob is almost dead: finish it with your wand and save mana" },
	{ id = "sh:flay", spell = "Mind Flay", channel = 3,
		why = "Mind Flay as your filler: let it finish, since each tick hits harder than the last" },
	{ id = "sh:smite", spell = "Smite",
		why = "Smite until you learn Mind Flay" },
	{ id = "sh:wandmana", spell = "Shoot", label = "Wand when low on mana", resource = true, channel = 1.5,
		when = function(S) return Opt("wand") and S.wand end,
		why = "nothing else is affordable: wand while your mana comes back" },
}

M.specs.shadow = {
	title = "Shadow",
	summary = "Shadowform, Vampiric Embrace up, Shadow Word: Pain and Devouring Plague on the target, Mind Blast and Shadow Word: Death on cooldown, and Mind Flay as the filler (let it finish).",
	source = "Conquest Capped and Method.gg WoW Forever Shadow Priest rotations (patch 1.60.1)",
	rules = shadow,
	notes = {
		"Improved Mind Flay: each tick deals 25% more than the last, so clipping Mind Flay loses the strongest tick.",
		"Shadow Word: Death costs you 30% of your maximum health if the target survives. Optix DPS saves it for mobs at low health and for when you're moving.",
		"Packs: Shadow Word: Pain on mobs that will live 10+ seconds, Devouring Plague on the one that will die first (Devouring Contagion spreads it), and the rest on your main target.",
		"Shadowform costs 40% of your base mana: enter it before drinking to full. Before Shadowform, lean on your wand.",
	},
}
