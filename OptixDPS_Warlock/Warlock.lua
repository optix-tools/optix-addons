-- Optix DPS - Warlock: the module
-- Spec detection, your choices (curse, banes, wand, shards), what the
-- rotations need to know beyond the basics, and pre-fight checks.
local ADDON, ns = ...
local DPS = _G.OptixDPS
local Read, IsSecret = DPS.Read, DPS.IsSecret
local State = DPS.State

local M = {
	title = "Warlock",
	specs = {},          -- filled in by Rotations.lua
	specOrder = { "affliction", "demonology", "destruction" },
	treeNames = { "Affliction", "Demonology", "Destruction" },
	builds = {},         -- filled in by Talents.lua
}
ns.M = M

local TREE_TO_SPEC = { Affliction = "affliction", Demonology = "demonology", Destruction = "destruction" }

function M:DetectSpec()
	local T = DPS.Talents
	if T then
		if not T.stamp then T:Refresh() end
		local tree = T:MainTree()
		if tree and TREE_TO_SPEC[tree] then return TREE_TO_SPEC[tree] end
	end
	return "affliction"   -- before talents: Affliction is the leveling default
end

---------------------------------------------------------------------------
-- Your choices (Settings tab)
---------------------------------------------------------------------------
M.options = {
	{ key = "curse", label = "Your curse", choices = {
		{ "auto", "Auto (Elements on mobs that will live 20+ seconds)" },
		{ "Curse of the Elements", "Elements" },
		{ "Curse of Recklessness", "Recklessness" },
		{ "Curse of Weakness", "Weakness" },
		{ "Curse of Tongues", "Tongues" },
		{ "none", "None" },
	} },
	{ key = "doom", label = "Bane of Doom on bosses instead of Bane of Agony",
		tip = "Bane of Doom hits once after 60 seconds. Only on bosses and long fights; Optix DPS keeps using Bane of Agony on everything else." },
	{ key = "wand", label = "Suggest your wand when you're out of mana or the mob is almost dead",
		tip = "Needs a wand equipped. Saves mana while leveling." },
	{ key = "drainSoul", label = "Finish mobs with Drain Soul when you're low on Soul Shards",
		tip = "Only when the mob's health is readable (out of combat it always is; in combat WoW Forever sometimes hides it)." },
	{ key = "shardGoal", label = "Keep at least this many Soul Shards", choices = { { 2, "2" }, { 3, "3" }, { 5, "5" }, { 10, "10" } } },
	{ key = "survival", label = "Survival (Drain Life, Drain Mana, safer Life Tap)", choices = {
		{ "auto", "Auto (when no healer is with you)" },
		{ "always", "Always" },
		{ "off", "Off" },
	} },
	{ key = "wrack", label = "Use Wrack as Affliction's filler (once learned)",
		tip = "Guides disagree on Wrack after the November hotfix. Turn off to use Shadow Bolt (or Drain Life) instead." },
}
M.optionDefaults = { survival = "auto", curse = "auto", doom = true, wand = true, drainSoul = true, shardGoal = 3, wrack = true }

local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

-- the curse you should keep on this target (nil for none)
function M:Curse(S)
	local c = Opt("curse")
	if c == "none" then return nil end
	if c == "auto" then
		-- Elements costs a global cooldown and adds 8% to your magic damage:
		-- it pays for itself once the mob lives about 20 more seconds.
		local ttk = S.ttk and (S.ttk - (S.t or 0))
		if ttk then
			if ttk >= 20 then return "Curse of the Elements" end
			if (S.boss or S.grouped) and ttk >= 12 then return "Curse of the Elements" end   -- it helps your group too
			return nil
		end
		-- until Optix has learned your damage: long fights only
		if S.boss or S.elite or S.grouped then return "Curse of the Elements" end
		return nil
	end
	return c
end

---------------------------------------------------------------------------
-- Extra state for the rules
---------------------------------------------------------------------------
local lastBy = {}   -- [spell] = { [targetKey] = time }

-- (spell IDs of the buffs looked for, every rank, for when a lookup by name comes back empty)
local AURA_IDS = {
	["Demon Armor"] = { 706, 1086, 11733, 11734, 11735 },
	["Demon Skin"] = { 687, 696 },
}

-- Is a buff on you? true, false, or nil when the game won't say.
-- The quick lookup by name can come back empty where it shouldn't (in a battleground the
-- game holds some aura details back), so "not there" is only believed once your buffs
-- have been read one by one, and by spell ID, and none of it was held back.
local function PlayerAura(name)
	if not C_UnitAuras then return nil end
	if C_UnitAuras.GetAuraDataBySpellName then
		local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
		if ok and IsSecret(a) then return nil end
		if ok and a then return true end
	end
	for _, id in ipairs(AURA_IDS[name] or {}) do
		if C_UnitAuras.GetPlayerAuraBySpellID then
			local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
			if ok and IsSecret(a) then return nil end
			if ok and a then return true end
		end
	end
	if not C_UnitAuras.GetAuraDataByIndex then return nil end
	for i = 1, 40 do
		local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or IsSecret(a) then return nil end
		if not a then break end
		local n = a.name
		if IsSecret(n) then return nil end
		if n == name then return true end
		local sid = a.spellId
		if not IsSecret(sid) then
			for _, id in ipairs(AURA_IDS[name] or {}) do if sid == id then return true end end
		end
	end
	-- (in a battleground or arena, an empty answer still isn't proof)
	local okI, inst, kind = pcall(IsInInstance)
	if okI and inst and (kind == "pvp" or kind == "arena") and not next(AURA_IDS[name] or {}) then return nil end
	return false
end
M.PlayerAura = PlayerAura

function M:Snapshot(S)
	local cls = Read(UnitClassification, "target")
	S.elite = cls == "elite" or cls == "rareelite" or cls == "worldboss"
	S.grouped = (IsInGroup and Read(IsInGroup)) or false
	if DPS.PlayerHealth then
		S.myHpPct, S.myHpSource = DPS.PlayerHealth()
		S.manaPct, S.manaSource = DPS.PlayerMana()
	else
		local hp, mx = Read(UnitHealth, "player"), Read(UnitHealthMax, "player")
		S.myHpPct = (hp and mx and mx > 0) and hp / mx or nil
		local mp, mmx = Read(UnitPower, "player", 0), Read(UnitPowerMax, "player", 0)
		S.manaPct = (mp and mmx and mmx > 0) and mp / mmx or nil
	end
	S.wand = (Read(HasWandEquipped) and true) or false
	-- survival: is anyone healing you?
	S.healer = self:HasHealer()
	local inc = UnitGetIncomingHeals and Read(UnitGetIncomingHeals, "player")
	S.incomingHeal = type(inc) == "number" and inc > 0 or false
	local mode = Opt("survival")
	S.survival = mode == "always" or (mode == "auto" and not S.healer and not S.incomingHeal)
	-- the target has mana to drain
	local ptype = Read(UnitPowerType, "target")
	local tmax = Read(UnitPowerMax, "target", 0)
	local tmana = Read(UnitPower, "target", 0)
	S.targetMana = ptype == 0 and tmax and tmax > 0 and (tmana == nil or tmana > tmax * 0.1) or false
	-- Shadow and Flame: Shadowburn gives 20 s of extra Fire damage
	local sb = State.lastCast["Shadowburn"]
	if sb and S.now - sb < 20 then S.buffs["Shadow and Flame"] = 20 - (S.now - sb) end
	-- Demonic Brand: your Searing Pain marks the mob for your demon
	local key = S.key
	local sp = key and lastBy["Searing Pain"] and lastBy["Searing Pain"][key]
	if sp and S.now - sp < 30 then S.dots["Demonic Brand"] = 30 - (S.now - sp) end
	S.curse = self:Curse(S)
	if S.curse == "Curse of the Elements" and S.coe then S.dots["Curse of the Elements"] = 300 end
	S.soulLink = PlayerAura("Soul Link")
end

-- A healer is with you when someone in your group is marked as one, or (with
-- roles unset) is a class that heals: Priest, Druid, Shaman, or Paladin.
local HEAL_CLASS = { PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true }
function M:HasHealer()
	if not (IsInGroup and Read(IsInGroup)) then return false end
	local raid = IsInRaid and Read(IsInRaid)
	local n = (GetNumGroupMembers and Read(GetNumGroupMembers)) or 0
	for i = 1, n do
		local unit = raid and ("raid" .. i) or (i < n and ("party" .. i) or nil)
		if unit and not Read(UnitIsUnit, unit, "player") and Read(UnitExists, unit) and not Read(UnitIsDeadOrGhost, unit) then
			local role = UnitGroupRolesAssigned and Read(UnitGroupRolesAssigned, unit)
			if role == "HEALER" then return true end
			if (role == nil or role == "NONE") then
				local _, cls = Read(UnitClass, unit)
				if cls and HEAL_CLASS[cls] then return true end
			end
		end
	end
	return false
end

-- remember a few casts per mob (Searing Pain for Demonic Brand)
local E = CreateFrame("Frame")
E:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
E:SetScript("OnEvent", function(_, _, unit, _, spellID)
	if unit ~= "player" or not spellID or IsSecret(spellID) then return end
	local B = DPS.Bars()
	local name = B and B.SpellName and B.SpellName(spellID)
	if name == "Searing Pain" and B.DotTargetKey then
		local key = B.DotTargetKey()
		if key then
			lastBy[name] = lastBy[name] or {}
			lastBy[name][key] = GetTime()
		end
	end
end)

---------------------------------------------------------------------------
-- Pre-fight checks (shown above the box out of combat)
---------------------------------------------------------------------------
local HEALTHSTONES = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }

local function HasHealthstone()
	for _, id in ipairs(HEALTHSTONES) do
		if (Read(GetItemCount, id) or 0) > 0 then return true end
	end
	return false
end

local PET_FOR = {
	affliction = "Summon Voidwalker",
	demonology = "Summon Succubus",
	destruction = "Summon Imp",
}

-- Buffs Demonic Sacrifice gives, one per demon, by spell ID (Forever renamed some: the Imp's is
-- Burning Shadow, the Succubus's Touch of Fire), with names as a fallback.
local SACRIFICE_IDS = { [18789] = true, [18790] = true, [18791] = true, [18792] = true, [35701] = true }
local SACRIFICE_NAMES = { ["Burning Shadow"] = true, ["Burning Wish"] = true, ["Fel Stamina"] = true, ["Touch of Fire"] = true,
	["Touch of Shadow"] = true, ["Fel Energy"] = true }
local IMP_SACRIFICE = 18789

local function Plain(v) return v ~= nil and not IsSecret(v) and v or nil end

-- true / false, or nil when the game hides your buffs
local function HasBuffID(id)
	local U = C_UnitAuras
	if U and U.GetPlayerAuraBySpellID then
		local ok, a = pcall(U.GetPlayerAuraBySpellID, id)
		if ok and a and not IsSecret(a) then return true end
	end
	return nil
end

local function Sacrificed()
	local U = C_UnitAuras
	for id in pairs(SACRIFICE_IDS) do
		if HasBuffID(id) then return true end
	end
	for i = 1, 40 do
		local id, name
		if U and U.GetAuraDataByIndex then
			local ok, a = pcall(U.GetAuraDataByIndex, "player", i, "HELPFUL")
			if not ok or not a then break end
			if not IsSecret(a) then id, name = Plain(a.spellId), Plain(a.name) end
		elseif UnitBuff then
			local ok, n, _, _, _, _, _, _, _, sid = pcall(UnitBuff, "player", i)
			if not ok or not n then break end
			id, name = Plain(sid), Plain(n)
		else
			break
		end
		if (id and SACRIFICE_IDS[id]) or (name and SACRIFICE_NAMES[name]) then return true end
	end
	return false
end
M.Sacrificed = Sacrificed

function M:Checks(S)
	local out = {}
	local K = State.Known
	-- armor
	local armor = K("Demon Armor") and "Demon Armor" or (K("Demon Skin") and "Demon Skin")
	if armor and PlayerAura(armor) == false then
		out[#out + 1] = { spell = armor, title = armor .. " is missing", text = "Cast " .. armor .. ": armor and health regeneration for 30 minutes." }
	end
	local specKey = DPS:SpecKey()
	-- Demonic Pact: sacrifice an Imp, then summon your fighting demon
	if DPS.Talents:Rank("Demonic Pact") > 0 and K("Demonic Sacrifice") and not HasBuffID(IMP_SACRIFICE) and PlayerAura("Burning Shadow") == false then
		out[#out + 1] = { spell = "Demonic Sacrifice", title = "Sacrifice an Imp", text = "Summon your Imp and use Demonic Sacrifice for 15% more Shadow damage. With Demonic Pact you keep it after summoning another demon (but not another Imp)." }
	end
	-- pet (none needed while a Demonic Sacrifice buff is up)
	if Sacrificed() then
		-- your demon is gone on purpose
	elseif not S.pet or S.petDead then
		local want = PET_FOR[specKey]
		if want and not K(want) then want = "Summon Imp" end
		if want and K(want) then
			out[#out + 1] = { spell = want, title = "No pet out", text = "Summon a demon" .. (PET_FOR[specKey] and (" (" .. PET_FOR[specKey]:gsub("^Summon ", "") .. " suggested for " .. specKey:gsub("^%l", string.upper) .. ")") or "") .. ", or use Demonic Sacrifice for its buff." }
		end
	elseif K("Soul Link") and S.soulLink == false then
		out[#out + 1] = { spell = "Soul Link", title = "Soul Link is off", text = "Cast Soul Link: 30% of the damage you take goes to your demon, and you both deal 3% more." }
	end
	-- healthstone
	if K("Create Healthstone") and not HasHealthstone() and (S.shards or 0) > 0 then
		out[#out + 1] = { spell = "Create Healthstone", title = "No Healthstone", text = "Create a Healthstone (costs a Soul Shard) for emergencies." }
	end
	-- weapon stone
	local stone = (specKey == "destruction" and K("Create Firestone")) and "Create Firestone" or (K("Create Spellstone") and "Create Spellstone") or nil
	if stone then
		local has = Read(GetWeaponEnchantInfo)
		if has == false then
			out[#out + 1] = { spell = stone, title = "No weapon stone", text = stone .. " and apply it to your weapon: " .. (stone == "Create Firestone" and "more Fire damage and crit." or "more Shadow damage and haste.") }
		end
	end
	-- shards
	if (S.shards or 0) < Opt("shardGoal") and K("Drain Soul") then
		out[#out + 1] = { spell = "Drain Soul", title = string.format("Low on Soul Shards (%d)", S.shards or 0), text = "Finish a few mobs with Drain Soul to collect shards." }
	end
	return out
end

---------------------------------------------------------------------------
-- Activation
---------------------------------------------------------------------------
function M:OnActivate()
	-- cooldowns the game may hide in combat
	local cd = State.cdLength
	cd["Conflagrate"] = 10
	cd["Shadowburn"] = 15
	cd["Death Coil"] = 120
	cd["Bane of Doom"] = 60
	cd["Curse of Doom"] = 60
	cd["Amplify Curse"] = 180
	cd["Howl of Terror"] = 40
	cd["Shadow Ward"] = 30
	-- ask Optix to follow your curses on each mob, like your DoTs
	local B = DPS.Bars()
	if B and B.TrackExtra then
		B:TrackExtra("Curse of the Elements", 300)
		B:TrackExtra("Curse of Recklessness", 120)
		B:TrackExtra("Curse of Weakness", 120)
		B:TrackExtra("Curse of Tongues", 30)
	end
end

DPS:RegisterClass("WARLOCK", M)
