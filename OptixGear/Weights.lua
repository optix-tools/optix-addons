-- Optix Gear Inspector: what each stat is worth to you
-- One set of weights per play style, not just per talent tree: how you
-- actually level matters (a warlock draining mobs solo needs stamina and
-- regen; a destruction warlock in dungeons wants crit). Weights are per point
-- of a stat (per 1% for crit, hit, dodge...), with the style's main stat at 1.
--
--   str agi sta int spi       primary stats
--   armor                     armor on the item (tanks value it highly)
--   ap rap feralap            attack power; ranged; attack power in cat/bear forms
--   sp                        "damage and healing done by magical spells"
--   heal                      healing only
--   shadow fire frost arcane nature holy   damage of one school only
--   crit hit scrit shit       melee crit/hit %, spell crit/hit %
--   mp5 hp5                   mana / health every 5 seconds
--   def dodge parry block blockv   defense skill, %, shield block value
--   dps rdps wdps             melee weapon, ranged weapon (bow, gun, thrown), wand damage per second
--   pen                       spell penetration
local ADDON, ns = ...
local G = ns.G
local W = {}
G.Weights = W

local function S(title, note, w) return { title = title, note = note, w = w } end

W.styles = {
	WARLOCK = {
		order = { "affliction", "demonology", "destruction" },
		affliction = S("Affliction (drain and DoT)", "Solo leveling on DoTs and drains: shadow damage first, with stamina and regen to keep going between pulls.",
			{ sp = 1, shadow = 1, int = 0.35, sta = 0.45, spi = 0.25, scrit = 5, shit = 8, mp5 = 1.2, hp5 = 0.8, wdps = 0.3, pen = 0.2, armor = 0.004 }),
		demonology = S("Demonology (pet tank)", "Your demon tanks while you DoT and heal it: stamina and intellect carry more, raw damage a little less.",
			{ sp = 0.9, shadow = 0.9, fire = 0.3, sta = 0.6, int = 0.45, spi = 0.3, scrit = 4, shit = 6, mp5 = 1.2, hp5 = 0.6, wdps = 0.3, armor = 0.004 }),
		destruction = S("Destruction (nuker)", "Shadow Bolt and fire spells: spell damage and crit first, regen less.",
			{ sp = 1, shadow = 1, fire = 0.7, int = 0.4, sta = 0.25, spi = 0.1, scrit = 10, shit = 8, mp5 = 0.8, wdps = 0.3, pen = 0.2 }),
	},
	MAGE = {
		order = { "arcane", "fire", "frost" },
		arcane = S("Arcane", "Big mana pool and regen to keep Arcane spells going.",
			{ sp = 1, arcane = 1, frost = 0.4, fire = 0.4, int = 0.7, spi = 0.4, sta = 0.3, scrit = 8, shit = 8, mp5 = 1.4, wdps = 0.3 }),
		fire = S("Fire", "Fireball and crits: spell damage and crit first.",
			{ sp = 1, fire = 1, frost = 0.2, int = 0.45, sta = 0.3, spi = 0.2, scrit = 11, shit = 9, mp5 = 1, wdps = 0.3 }),
		frost = S("Frost (AoE grinding)", "Pulling packs and Blizzarding them down: spell damage, then intellect and stamina to survive the pull.",
			{ sp = 1, frost = 1, fire = 0.2, arcane = 0.3, int = 0.55, sta = 0.4, spi = 0.3, scrit = 7, shit = 8, mp5 = 1.5, wdps = 0.3 }),
	},
	PRIEST = {
		order = { "healer", "healer", "shadow" },
		healer = S("Healer", "Healing dungeons: healing power, then intellect, spirit and regen.",
			{ heal = 1, sp = 1, int = 0.6, spi = 0.6, mp5 = 2, scrit = 5, sta = 0.2, wdps = 0.2 }),
		shadow = S("Shadow", "Shadow damage, with spirit for Spirit Tap and stamina for solo leveling. Shadow spells don't crit, so spell crit counts for little.",
			{ sp = 1, shadow = 1, sta = 0.45, spi = 0.45, int = 0.35, scrit = 0.5, shit = 8, mp5 = 1.2, wdps = 0.4 }),
	},
	DRUID = {
		order = { "balance", "cat", "resto" },
		balance = S("Balance", "Starfire and Moonfire: spell damage, intellect and regen.",
			{ sp = 1, nature = 1, arcane = 0.9, int = 0.5, spi = 0.35, sta = 0.3, scrit = 8, shit = 8, mp5 = 1.5 }),
		cat = S("Feral: cat (damage)", "Cat form damage: agility and strength, then crit and hit. Weapon damage doesn't count in forms.",
			{ agi = 1, str = 0.9, feralap = 0.45, ap = 0.45, crit = 14, hit = 12, sta = 0.3, armor = 0.01, int = 0.05 }),
		bear = S("Feral: bear (tank)", "Bear tanking: stamina and armor (bear form multiplies it), agility for dodge, then defense.",
			{ sta = 1, agi = 0.8, armor = 0.06, str = 0.6, feralap = 0.2, ap = 0.2, def = 1.2, dodge = 15, hit = 8, crit = 5 }),
		resto = S("Restoration", "Healing: healing power, intellect, spirit and regen.",
			{ heal = 1, sp = 1, int = 0.6, spi = 0.6, mp5 = 2, scrit = 4, sta = 0.2 }),
	},
	SHAMAN = {
		order = { "elemental", "enhancement", "resto" },
		elemental = S("Elemental", "Lightning Bolt and shocks: spell damage, crit and intellect.",
			{ sp = 1, nature = 1, fire = 0.6, frost = 0.3, int = 0.45, sta = 0.3, scrit = 9, shit = 9, mp5 = 1.5 }),
		enhancement = S("Enhancement", "A slow two-hander for Windfury: weapon damage counts a lot, then strength, crit and hit.",
			{ str = 1, agi = 0.7, ap = 0.5, crit = 12, hit = 10, int = 0.3, sta = 0.35, dps = 6, sp = 0.2, mp5 = 0.7, armor = 0.004 }),
		resto = S("Restoration", "Healing: healing power, intellect and regen.",
			{ heal = 1, sp = 1, int = 0.55, mp5 = 2.2, spi = 0.2, scrit = 4, sta = 0.2 }),
	},
	PALADIN = {
		order = { "holy", "protection", "retribution" },
		holy = S("Holy", "Healing: healing power, intellect, crit and regen.",
			{ heal = 1, sp = 1, int = 0.7, mp5 = 1.6, scrit = 7, spi = 0.15, sta = 0.2 }),
		protection = S("Protection (tank)", "Tanking: stamina, armor and defense, with spell damage for holy threat.",
			{ sta = 1, str = 0.6, agi = 0.5, armor = 0.03, def = 1.3, dodge = 12, parry = 10, block = 6, blockv = 0.3, sp = 0.5, holy = 0.5, int = 0.3, hit = 6, dps = 1 }),
		retribution = S("Retribution", "A slow two-hander: weapon damage and strength, then crit and hit.",
			{ str = 1, agi = 0.5, ap = 0.45, crit = 10, hit = 9, int = 0.25, sta = 0.35, dps = 5, sp = 0.3, holy = 0.3, mp5 = 0.6, armor = 0.004 }),
	},
	WARRIOR = {
		order = { "dps", "dps", "tank" },
		dps = S("Arms / Fury (damage)", "Weapon damage and strength first, then crit and hit.",
			{ str = 1, agi = 0.7, ap = 0.5, crit = 13, hit = 12, sta = 0.4, dps = 7, armor = 0.005 }),
		tank = S("Protection (tank)", "Tanking: stamina, armor and defense, then avoidance and shield block.",
			{ sta = 1, agi = 0.6, str = 0.5, armor = 0.04, def = 1.5, dodge = 14, parry = 12, block = 7, blockv = 0.35, hit = 8, ap = 0.2, dps = 2 }),
	},
	ROGUE = {
		order = { "rogue", "rogue", "rogue" },
		rogue = S("Rogue", "Agility first, then hit, crit and weapon damage.",
			{ agi = 1, str = 0.55, ap = 0.55, crit = 13, hit = 15, sta = 0.3, dps = 6, armor = 0.002 }),
	},
	HUNTER = {
		order = { "hunter", "hunter", "hunter" },
		hunter = S("Hunter", "Your ranged weapon's damage and agility first; melee weapons are mostly for their stats.",
			{ agi = 1, rap = 0.5, ap = 0.2, int = 0.3, sta = 0.35, crit = 13, hit = 12, rdps = 8, dps = 0.5, spi = 0.1, mp5 = 0.6, str = 0.05 }),
	},
}

-- the three talent trees, in the game's order
W.trees = {
	WARLOCK = { "Affliction", "Demonology", "Destruction" },
	MAGE = { "Arcane", "Fire", "Frost" },
	PRIEST = { "Discipline", "Holy", "Shadow" },
	DRUID = { "Balance", "Feral Combat", "Restoration" },
	SHAMAN = { "Elemental", "Enhancement", "Restoration" },
	PALADIN = { "Holy", "Protection", "Retribution" },
	WARRIOR = { "Arms", "Fury", "Protection" },
	ROGUE = { "Assassination", "Combat", "Subtlety" },
	HUNTER = { "Beast Mastery", "Marksmanship", "Survival" },
}
-- before talents: what most of each class levels as
W.early = { WARLOCK = "affliction", MAGE = "frost", PRIEST = "shadow", DRUID = "balance", SHAMAN = "enhancement",
	PALADIN = "retribution", WARRIOR = "dps", ROGUE = "rogue", HUNTER = "hunter" }

local function Class()
	local _, c = UnitClass("player")
	return c
end

---------------------------------------------------------------------------
-- Points in each tree
---------------------------------------------------------------------------
-- From Optix DPS when it's loaded (it reads Forever's talents); else our own reading.
local function TalentInfo(tab, i)
	local C = C_SpecializationInfo
	if C and C.GetTalentInfo then
		for _, q in ipairs({ { specializationIndex = tab, talentIndex = i }, { specializationIndex = tab, talentIndex = i, groupIndex = 1 } }) do
			local ok, r = pcall(C.GetTalentInfo, q)
			if ok and type(r) == "table" and not G.IsSecret(r) and type(r.name) == "string" then
				local rank = r.rank
				if G.IsSecret(rank) then rank = 0 end
				return r.name, rank or 0
			end
		end
	end
	if GetTalentInfo then
		local ok, name, _, _, _, rank = pcall(GetTalentInfo, tab, i)
		if ok and type(name) == "string" then return name, tonumber(rank) or 0 end
	end
end

function W:Points()
	local dps = _G.OptixDPS
	if dps and dps.Talents and dps.Talents.tabs and #dps.Talents.tabs > 0 then
		pcall(dps.Talents.Refresh, dps.Talents)
		local out = {}
		for i, t in ipairs(dps.Talents.tabs) do out[i] = t.spent or 0 end
		local any = false
		for _, n in ipairs(out) do if n > 0 then any = true end end
		if any then return out end
	end
	local out = {}
	for tab = 1, 3 do
		local spent = 0
		for i = 1, 40 do
			local name, rank = TalentInfo(tab, i)
			if not name then break end
			spent = spent + rank
		end
		out[tab] = spent
	end
	return out
end

-- the tree with the most points (1-3), or nil with none spent
function W:MainTree()
	local pts = self:Points()
	local best, n = nil, 0
	for i = 1, 3 do
		if (pts[i] or 0) > n then best, n = i, pts[i] end
	end
	return best, pts
end

---------------------------------------------------------------------------
-- The style you're scored for
---------------------------------------------------------------------------
-- returns { key, title, note, w, className, auto, tree }
function W:Current()
	local class = Class()
	local set = self.styles[class]
	if not set then return { key = "none", title = "?", note = "", w = {} } end
	local tree, pts = self:MainTree()
	local auto = tree and set.order[tree] or self.early[class]
	local key = G.cdb and G.cdb.style
	if not (key and set[key]) then key = auto end
	local s = set[key]
	return {
		key = key, title = s.title, note = s.note, w = s.w, className = UnitClass("player"),
		auto = auto, tree = tree and self.trees[class] and self.trees[class][tree], points = pts,
	}
end

-- every style your class can pick, in a fixed order
function W:Choices()
	local class = Class()
	local set = self.styles[class]
	local out, seen = {}, {}
	if not set then return out end
	for _, k in ipairs(set.order) do
		if not seen[k] then seen[k] = true; out[#out + 1] = { key = k, title = set[k].title } end
	end
	for k, v in pairs(set) do
		if k ~= "order" and not seen[k] then seen[k] = true; out[#out + 1] = { key = k, title = v.title } end
	end
	return out
end
