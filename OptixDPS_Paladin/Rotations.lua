-- Optix DPS - Paladin: rotations (WoW Forever, patch 1.60.1)
-- Source: Conquest Capped WoW Forever Retribution Paladin rotation.
local ADDON, ns = ...
local M = ns.M
local Opt, Usable, Lives = M.Opt, M.Usable, M.Lives

local ret = {
	{ id = "ret:seal", spell = "Seal of Command", label = "Your Seal",
		when = function(S) return not S.seal and M:SealName() == "Seal of Command" end,
		apply = function(S) S.seal = true end,
		why = "no Seal up: put up Seal of Command (Judgement no longer removes it)" },
	{ id = "ret:sealr", spell = "Seal of Righteousness", label = "Seal of Righteousness",
		when = function(S) return not S.seal end,
		apply = function(S) S.seal = true end,
		why = "no Seal up: put up Seal of Righteousness" },
	{ id = "ret:consaoe", spell = "Consecration", aoe = true, label = "Consecration first on packs",
		when = function(S) return S.close end,
		why = "3 or more enemies: Consecration right after Judgement" },
	{ id = "ret:judgement", spell = "Judgement",
		when = function(S) return S.seal end,
		why = "Judgement on cooldown (it keeps your Seal up)" },
	{ id = "ret:hammer", spell = "Hammer of Wrath",
		when = function(S) return S.hpPct and S.hpPct <= 0.2 and Usable("Hammer of Wrath") ~= false end,
		why = "the target is at 20% health or less: Hammer of Wrath" },
	{ id = "ret:holystrike", spell = "Holy Strike",
		why = "Holy Strike on cooldown" },
	{ id = "ret:exorcism", spell = "Exorcism",
		when = function(S) return S.undeadOrDemon end,
		why = "an Undead or Demon target: Exorcism on cooldown" },
	{ id = "ret:holywrath", spell = "Holy Wrath", aoe = true,
		when = function(S) return S.undeadOrDemon and S.close end,
		why = "an Undead or Demon pack: Holy Wrath (damage and a 2-second stun)" },
	{ id = "ret:consecration", spell = "Consecration", label = "Consecration (single target, if mana allows)",
		when = function(S) return Opt("consecration") and S.close and (S.manaPct == nil or S.manaPct > 0.4) and Lives(S, 6) end,
		why = "mana to spare: Consecration (the first thing to drop when mana runs low)" },
}

M.specs.retribution = {
	title = "Retribution",
	summary = "Keep your Seal up, Judgement on cooldown, Hammer of Wrath at 20% health, Holy Strike on cooldown, Exorcism on Undead and Demons, and Consecration when mana allows (first on packs).",
	source = "Conquest Capped WoW Forever Retribution Paladin rotation (patch 1.60.1)",
	rules = ret,
	notes = {
		"Judgement no longer removes your Seal in WoW Forever, so don't recast the Seal after it.",
		"Main Seal: Seal of Command. Pre-pull on a boss: Seal of the Crusader, judged, and Holy Strike keeps its debuff up.",
		"Seal twisting with Unsealed Wrath depends on your weapon speed; Optix DPS doesn't time those swaps.",
		"Mana: judge on cooldown (Sanctified Judgement refunds part of the Seal's cost) and drop Consecration first.",
	},
}
