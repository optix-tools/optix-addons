-- Optix DPS - Hunter: rotations (WoW Forever, patch 1.60.1)
-- Sources: Method.gg Beast Mastery rotation and Kargoz's BM leveling guide;
-- timesaver.gg Marksmanship guide; Icy Veins Survival (melee) rotation.
local ADDON, ns = ...
local M = ns.M
local Opt = M.Opt

local function Add(list, ...)
	for i = 1, select("#", ...) do
		local r = select(i, ...)
		if r.spell then list[#list + 1] = r else for _, x in ipairs(r) do list[#list + 1] = x end end
	end
	return list
end

local function Lives(S, secs)
	if S.ttk then return S.ttk - (S.t or 0) >= secs end
	if S.hpPct and not S.boss and S.hpPct < 0.2 then return false end
	return true
end

---------------------------------------------------------------------------
-- Shared rules
---------------------------------------------------------------------------
local function Mark(p)
	return { id = p .. "mark", spell = "Hunter's Mark", dot = true,
		when = function(S) return S:Missing("Hunter's Mark", 0) and (S.boss or S.elite or S.grouped or Lives(S, 10)) end,
		why = "mark the target before the pull" }
end

local function Sting(p)
	return { id = p .. "sting", spell = "Serpent Sting", dot = true,
		when = function(S)
			if not S:Missing("Serpent Sting", 0.5) then return false end
			if Opt("sting") and not (S.boss or S.elite) then return Lives(S, 12) and S:WorthDoT(15) end
			return true
		end,
		why = "Serpent Sting is missing on a mob that will live long enough to make it worth the mana" }
end

local function RapidFire(p)
	return { id = p .. "rapidfire", spell = "Rapid Fire", offGCD = true,
		when = function(S) return M:BigCooldowns(S) end,
		why = "a tough fight: Rapid Fire" }
end

local function Melee(p)
	return {
		{ id = p .. "immolation", spell = "Immolation Trap", label = "Immolation Trap when a mob reaches you",
			when = function(S) return Opt("melee") and S.close and Lives(S, 8) end,
			why = "the mob is on you: Immolation Trap at your feet (great damage per mana)" },
		{ id = p .. "raptor", spell = "Raptor Strike", label = "Raptor Strike when a mob reaches you",
			when = function(S) return Opt("melee") and S.close end,
			why = "the mob is in melee range: Raptor Strike" },
	}
end

local function MultiShot(p)
	return { id = p .. "multi", spell = "Multi-Shot", aoe = true,
		when = function(S) return not S.close end,
		why = "3 or more enemies: Multi-Shot (it shares a cooldown with Aimed Shot)" }
end

local function Volley(p)
	return { id = p .. "volley", spell = "Volley", aoe = true, channel = 6, label = "Volley on large groups",
		when = function(S) return (S.enemies or 1) >= 5 and not S.close end,
		why = "a large group: channel Volley for its full duration" }
end

local function AutoShot(p)
	return { id = p .. "auto", spell = "Auto Shot", label = "Start Auto Shot",
		when = function(S) return not S.autoShot and not S.close end,
		why = "Auto Shot isn't running: start it" }
end

---------------------------------------------------------------------------
-- Beast Mastery
---------------------------------------------------------------------------
local bm = {}
Add(bm,
	Mark("bm:"),
	{ id = "bm:wrath", spell = "Bestial Wrath", offGCD = true,
		when = function(S) return S.pet and not S.petDead and M:BigCooldowns(S) end,
		why = "a tough fight: Bestial Wrath (your pet does 50% more damage)" },
	RapidFire("bm:"),
	Melee("bm:"),
	Volley("bm:"),
	MultiShot("bm:"),
	{ id = "bm:hawk", spell = "Summon Hawk",
		why = "Summon Hawk on cooldown: steady damage for little mana (it shares a cooldown with Arcane Shot)" },
	{ id = "bm:aimed", spell = "Aimed Shot", single = true,
		when = function(S) return not S.close and not S.moving end,
		why = "you're standing still: Aimed Shot (it shares a cooldown with Multi-Shot)" },
	Sting("bm:"),
	{ id = "bm:arcane", spell = "Arcane Shot",
		why = "Arcane Shot: your main mana spender" },
	AutoShot("bm:")
)

M.specs.beastmastery = {
	title = "Beast Mastery",
	summary = "Hunter's Mark, send your pet, Bestial Wrath and Rapid Fire on tough fights, Summon Hawk on cooldown, Aimed Shot (or Multi-Shot on packs), Serpent Sting when it's worth the mana, Arcane Shot, and melee with Immolation Trap and Raptor Strike when a mob reaches you.",
	source = "Method.gg WoW Forever Beast Mastery rotation; Kargoz's 1-60 Beast Mastery leveling guide (Mobalytics)",
	rules = bm,
	notes = {
		"Send your pet in first and let it build threat. Optix DPS can't press Pet Attack for you.",
		"Summon Hawk shares a cooldown with Arcane Shot, and Multi-Shot shares one with Aimed Shot.",
		"Damage per mana, best first: Immolation Trap, Summon Hawk, Serpent Sting. Skip Serpent Sting on mobs that die fast.",
		"All traps share a cooldown. Save one for Freezing Trap or Frost Trap if a pull goes wrong.",
	},
}

---------------------------------------------------------------------------
-- Marksmanship
---------------------------------------------------------------------------
local mm = {}
Add(mm,
	Mark("mm:"),
	RapidFire("mm:"),
	Melee("mm:"),
	Volley("mm:"),
	MultiShot("mm:"),
	{ id = "mm:explosive", spell = "Explosive Trap", aoe = true,
		when = function(S) return S.manaPct == nil or S.manaPct > 0.4 end,
		why = "3 or more enemies and mana to spare: Explosive Trap" },
	Sting("mm:"),
	{ id = "mm:arcane", spell = "Arcane Shot",
		why = "Arcane Shot whenever it's ready" },
	{ id = "mm:aimed", spell = "Aimed Shot",
		when = function(S) return not S.close and not S.moving end,
		why = "Aimed Shot on cooldown (best right after a kill, while Rapid Killing is up)" },
	{ id = "mm:sniper", spell = "Sniper Shot",
		when = function(S) return not S.close end,
		why = "Sniper Shot after Aimed Shot" },
	AutoShot("mm:")
)

M.specs.marksmanship = {
	title = "Marksmanship",
	summary = "Hunter's Mark, Serpent Sting kept up, Arcane Shot whenever it's ready, Aimed Shot on cooldown, Sniper Shot after it, Rapid Fire on elites; Multi-Shot, Explosive Trap, and Volley on packs.",
	source = "timesaver.gg WoW Forever Marksmanship Hunter guide (patch 1.60.1, Dec 2026)",
	rules = mm,
	notes = {
		"Rapid Killing: after a kill (or when a mob dies with your Serpent Sting on it), your next Shot within 20 seconds does 20% more damage.",
		"Rapid Recuperation: Serpent Sting keeps half your mana regeneration going while you cast, for 15 seconds.",
		"While leveling, your pet still tanks: let it hit first, and Disengage when a mob turns on you.",
	},
}

---------------------------------------------------------------------------
-- Survival (melee)
---------------------------------------------------------------------------
local sv = {}
Add(sv,
	Mark("sv:"),
	{ id = "sv:aimedpre", spell = "Aimed Shot", label = "Aimed Shot before running in",
		when = function(S) return not S.combat and S.t == 0 and not S.close end,
		why = "precast Aimed Shot before running into melee" },
	{ id = "sv:stingrun", spell = "Serpent Sting", dot = true, label = "Serpent Sting while running in",
		when = function(S) return not S.close and S:Missing("Serpent Sting", 0.5) and Lives(S, 10) end,
		why = "cast Serpent Sting while you run to the mob" },
	RapidFire("sv:"),
	{ id = "sv:immolation", spell = "Immolation Trap",
		when = function(S) return S.close and S:WorthDoT(15) end,
		why = "you're in melee: Immolation Trap, kept up on cooldown" },
	{ id = "sv:hawk", spell = "Summon Hawk",
		why = "Summon Hawk on cooldown" },
	{ id = "sv:mongoose", spell = "Mongoose Bite",
		when = function(S) return S.close end,
		why = "Mongoose Bite on cooldown" },
	{ id = "sv:strider", spell = "Strider Kick",
		when = function(S) return S.close end,
		why = "Strider Kick on cooldown" },
	{ id = "sv:raptor", spell = "Raptor Strike",
		when = function(S) return S.close end,
		why = "Raptor Strike on cooldown" },
	{ id = "sv:explosive", spell = "Explosive Trap", aoe = true,
		why = "3 or more enemies: Explosive Trap" },
	Volley("sv:"),
	{ id = "sv:multi", spell = "Multi-Shot",
		when = function(S) return not S.close or S:AoE() end,
		why = "your melee abilities are on cooldown: step back and Multi-Shot (then one Auto Shot)" },
	{ id = "sv:arcane", spell = "Arcane Shot",
		when = function(S) return not S.close end,
		why = "out of melee: Arcane Shot" },
	AutoShot("sv:")
)

M.specs.survival = {
	title = "Survival",
	summary = "Melee: Hunter's Mark, Aimed Shot and Serpent Sting on the way in, then Immolation Trap, Summon Hawk, Mongoose Bite, Strider Kick, and Raptor Strike on cooldown, with Multi-Shot weaved between. Rapid Fire on tough fights.",
	source = "Icy Veins WoW Forever Survival Hunter melee rotation",
	rules = sv,
	notes = {
		"Keep Aspect of the Beast on: 30% faster melee attacks.",
		"Weaving: when every melee ability is on cooldown, step back to 3 yards for one Multi-Shot and one Auto Shot, then step back in. Don't stay out longer than one global cooldown.",
		"Rapid Fire also speeds up your melee attacks by 40%.",
		"A Survival talent order isn't published yet; the Talents tab will show one when it is.",
	},
}
