-- Optix DPS - Shaman: rotations (WoW Forever, patch 1.60.1)
-- Sources: Conquest Capped WoW Forever Enhancement Shaman rotation; Method.gg
-- WoW Forever Elemental Shaman rotation.
local ADDON, ns = ...
local M = ns.M
local Opt, Lives = M.Opt, M.Lives

local function FireTotem(p, aoeOnly)
	return {
		{ id = p .. "magma", spell = "Magma Totem", label = "Magma Totem",
			when = function(S)
				if not Opt("totems") or S.fireTotem then return false end
				if aoeOnly then return S:AoE() end
				if not S.close then return false end
				return S:AoE() or ((S.manaPct == nil or S.manaPct > 0.4) and (S.boss or S.elite or Lives(S, 15)))
			end,
			apply = function(S) S.fireTotem = "Magma Totem" end,
			why = "no Fire totem down: Magma Totem (Fire Nova needs a Fire totem too)" },
		{ id = p .. "searing", spell = "Searing Totem", label = "Searing Totem (cheaper)",
			when = function(S) return Opt("totems") and not S.fireTotem and not S:AoE() and Lives(S, 10) end,
			apply = function(S) S.fireTotem = "Searing Totem" end,
			why = "no Fire totem down: Searing Totem (cheaper on mana)" },
	}
end

local function Add(list, ...)
	for i = 1, select("#", ...) do
		local r = select(i, ...)
		if r.spell then list[#list + 1] = r else for _, x in ipairs(r) do list[#list + 1] = x end end
	end
	return list
end

---------------------------------------------------------------------------
-- Enhancement
---------------------------------------------------------------------------
local enh = {}
Add(enh,
	{ id = "enh:farseer", spell = "Rage of the Farseer", offGCD = true,
		when = function(S) return M:BigCooldowns(S) end,
		why = "a tough fight or a pack: Rage of the Farseer at the start" },
	{ id = "enh:flameshock", spell = "Flame Shock", dot = true,
		when = function(S) return S:Missing("Flame Shock", 0) and Lives(S, 15) end,
		why = "Flame Shock is missing on a mob that will live long enough for it" },
	FireTotem("enh:"),
	{ id = "enh:firenova", spell = "Fire Nova", aoe = true,
		when = function(S) return S.fireTotem and (S.manaPct == nil or S.manaPct > 0.2) end,
		why = "3 or more enemies near your Fire totem: Fire Nova" },
	{ id = "enh:stormstrike", spell = "Stormstrike",
		why = "Stormstrike whenever it's ready" },
	{ id = "enh:bolt", spell = "Lightning Bolt", label = "Lightning Bolt at 5 Maelstrom Weapon stacks",
		when = function(S) return S.maelstrom end,
		apply = function(S) S.maelstrom = false end,
		why = "5 Maelstrom Weapon stacks: Lightning Bolt is instant (never hard-cast in melee)" },
	{ id = "enh:earthshock", spell = "Earth Shock",
		why = "Earth Shock on the other shock cooldowns (best right after Stormstrike)" },
	{ id = "enh:firenovacc", spell = "Fire Nova", label = "Fire Nova with Clearcasting",
		when = function(S) return S.fireTotem and S.clearcasting end,
		why = "Clearcasting: a free Fire Nova" },
	{ id = "enh:firenova1", spell = "Fire Nova", label = "Fire Nova as the filler (mana allowing)",
		when = function(S) return S.fireTotem and S.manaPct and S.manaPct > 0.6 end,
		why = "mana to spare: Fire Nova as your filler" }
)

M.specs.enhancement = {
	title = "Enhancement",
	summary = "Flame Shock and a Fire totem up, Stormstrike whenever it's ready, Lightning Bolt only at 5 Maelstrom Weapon stacks (instant), Earth Shock on the other shock cooldowns, and Fire Nova on packs.",
	source = "Conquest Capped WoW Forever Enhancement Shaman rotation (patch 1.60.1)",
	rules = enh,
	notes = {
		"Never hard-cast a spell while you stand in melee: Lightning Bolt only at 5 Maelstrom Weapon stacks, when it's instant.",
		"If a fight is too short for Flame Shock, use Earth Shock only. Optix DPS skips Flame Shock on mobs about to die.",
		"Packs: Flame Shock on the way in, Magma Totem in the middle, Fire Nova whenever it's ready while mana allows.",
		"Weapon imbue: Windfury Weapon in groups, Rockbiter Weapon for solo play.",
	},
}

---------------------------------------------------------------------------
-- Elemental
---------------------------------------------------------------------------
local ele = {}
Add(ele,
	FireTotem("ele:", true),
	{ id = "ele:firenova", spell = "Fire Nova", aoe = true,
		when = function(S) return S.fireTotem end,
		why = "3 or more enemies near your Fire totem: Fire Nova on cooldown" },
	{ id = "ele:flameshock", spell = "Flame Shock", dot = true,
		when = function(S) return S:Missing("Flame Shock", 1) and Lives(S, 10) end,
		why = "Flame Shock is missing or about to fall off" },
	{ id = "ele:mastery", spell = "Lightning Mastery", offGCD = true,
		when = function(S) return M:BigCooldowns(S) end,
		apply = function(S) S.lightningMastery = true end,
		why = "Lightning Mastery (with your racial)" },
	{ id = "ele:chainspam", spell = "Chain Lightning", aoe = true, label = "Chain Lightning during Lightning Mastery",
		when = function(S) return S.lightningMastery end,
		why = "Lightning Mastery is up: spam Chain Lightning" },
	{ id = "ele:chain", spell = "Chain Lightning", aoe = true,
		why = "3 or more enemies: Chain Lightning on cooldown" },
	{ id = "ele:bolt", spell = "Lightning Bolt",
		why = "Lightning Bolt as your filler" }
)

M.specs.elemental = {
	title = "Elemental",
	summary = "Searing Totem in advance, Flame Shock refreshed, Lightning Mastery, and Lightning Bolt as the filler; on packs, Magma Totem, Fire Nova on cooldown, and Chain Lightning (spammed during Lightning Mastery).",
	source = "Method.gg WoW Forever Elemental Shaman rotation (patch 1.60.1)",
	rules = ele,
	notes = {
		"Lightning Bolt is most of your damage, with brief breaks to reapply Flame Shock.",
		"Chain Lightning on cooldown outside Lightning Mastery would do more damage, but its mana cost makes that impractical.",
		"Elemental leans on mana: drink between pulls while leveling.",
	},
}
