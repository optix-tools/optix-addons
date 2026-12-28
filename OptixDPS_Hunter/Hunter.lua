-- Optix DPS - Hunter: the module
-- Spec detection, your choices, shared cooldowns, range, and pet checks.
local ADDON, ns = ...
local DPS = _G.OptixDPS
local Read, IsSecret = DPS.Read, DPS.IsSecret
local State = DPS.State

local M = {
	title = "Hunter",
	specs = {},          -- filled in by Rotations.lua
	specOrder = { "beastmastery", "marksmanship", "survival" },
	treeNames = { "Beast Mastery", "Marksmanship", "Survival" },
	builds = {},         -- filled in by Talents.lua
}
ns.M = M

local TREE_TO_SPEC = { ["Beast Mastery"] = "beastmastery", Marksmanship = "marksmanship", Survival = "survival" }

function M:DetectSpec()
	local T = DPS.Talents
	if T then
		if not T.stamp then T:Refresh() end
		local tree = T:MainTree()
		if tree and TREE_TO_SPEC[tree] then return TREE_TO_SPEC[tree] end
	end
	return "beastmastery"   -- the easiest leveling spec
end

---------------------------------------------------------------------------
-- Your choices (Settings tab)
---------------------------------------------------------------------------
M.options = {
	{ key = "cooldowns", label = "Big cooldowns (Bestial Wrath, Rapid Fire)", choices = {
		{ "elite", "Elites, bosses, and group fights" },
		{ "always", "Always, when ready" },
		{ "off", "Never (I'll use them myself)" },
	} },
	{ key = "sting", label = "Serpent Sting only on mobs that will live long enough",
		tip = "Guides agree: don't spend mana on Serpent Sting if the mob dies before it ticks out." },
	{ key = "melee", label = "Melee when a mob reaches you (Raptor Strike, Immolation Trap)" },
}
M.optionDefaults = { cooldowns = "elite", sting = true, melee = true }

local function Opt(key)
	local v = DPS.char.options[key]
	if v == nil then v = M.optionDefaults[key] end
	return v
end
M.Opt = Opt

local function PlayerAura(name)
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
	local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
	if not ok or IsSecret(a) then return nil end
	return a and true or false
end
M.PlayerAura = PlayerAura

-- spells that share a cooldown in WoW Forever
local SHARED = {
	["Arcane Shot"] = { "Summon Hawk" }, ["Summon Hawk"] = { "Arcane Shot" },
	["Multi-Shot"] = { "Aimed Shot" }, ["Aimed Shot"] = { "Multi-Shot" },
	["Immolation Trap"] = { "Explosive Trap", "Freezing Trap", "Frost Trap" },
	["Explosive Trap"] = { "Immolation Trap", "Freezing Trap", "Frost Trap" },
	["Freezing Trap"] = { "Immolation Trap", "Explosive Trap", "Frost Trap" },
	["Frost Trap"] = { "Immolation Trap", "Explosive Trap", "Freezing Trap" },
}

function M:BigCooldowns(S)
	local c = Opt("cooldowns")
	if c == "off" then return false end
	if c == "always" then return true end
	return S.boss or S.elite or S.grouped or false
end

function M:Snapshot(S)
	local cls = Read(UnitClassification, "target")
	S.elite = cls == "elite" or cls == "rareelite" or cls == "worldboss"
	S.grouped = (IsInGroup and Read(IsInGroup)) or false
	if DPS.PlayerHealth then
		S.myHpPct = DPS.PlayerHealth()
		S.manaPct = DPS.PlayerMana()
	end
	S.close = S.target and Read(CheckInteractDistance, "target", 3) and true or false
	S.autoShot = (IsAutoRepeatSpell and Read(IsAutoRepeatSpell, "Auto Shot")) and true or false
	local B = DPS.Bars()
	local procs = {}
	for k, v in pairs(S.procs or {}) do procs[k] = v end
	if B and B.glowNames then for k, v in pairs(B.glowNames) do procs[k] = v end end
	S.procs = procs
end

---------------------------------------------------------------------------
-- Pre-fight checks
---------------------------------------------------------------------------
function M:Checks(S)
	local out = {}
	local K = State.Known
	local spec = DPS:SpecKey()
	-- pet (Marksmanship with Lone Wolf goes without)
	if K("Call Pet") and DPS.Talents:Rank("Lone Wolf") == 0 then
		if not S.pet then
			out[#out + 1] = { spell = "Call Pet", title = "No pet out", text = "Call your pet: it tanks while you shoot." }
		elseif S.petDead and K("Revive Pet") then
			out[#out + 1] = { spell = "Revive Pet", title = "Your pet is dead", text = "Revive Pet before the next pull." }
		else
			local happy = GetPetHappiness and Read(GetPetHappiness)
			if happy and happy < 3 and K("Feed Pet") then
				out[#out + 1] = { spell = "Feed Pet", title = "Your pet isn't happy", text = "Feed your pet: a happy pet does more damage." }
			end
		end
	end
	-- aspect
	local want = (spec == "survival" and K("Aspect of the Beast")) and "Aspect of the Beast" or (K("Aspect of the Hawk") and "Aspect of the Hawk") or (K("Aspect of the Monkey") and "Aspect of the Monkey")
	if want then
		local any = PlayerAura("Aspect of the Hawk") or PlayerAura("Aspect of the Beast") or PlayerAura("Aspect of the Monkey")
			or PlayerAura("Aspect of the Cheetah") or PlayerAura("Aspect of the Pack") or PlayerAura("Aspect of the Wild")
		if any == false then
			out[#out + 1] = { spell = want, title = "No aspect", text = want .. (want == "Aspect of the Beast" and ": 30% faster melee attacks for Survival." or ".") }
		end
	end
	-- Trueshot Aura
	if K("Trueshot Aura") and PlayerAura("Trueshot Aura") == false then
		out[#out + 1] = { spell = "Trueshot Aura", title = "Trueshot Aura is off", text = "Turn on Trueshot Aura before the pull." }
	end
	-- ammo
	local ammo = GetInventoryItemCount and Read(GetInventoryItemCount, "player", 0)
	if type(ammo) == "number" and ammo < 200 then
		out[#out + 1] = { spell = "Auto Shot", title = string.format("Low on ammo (%d)", ammo), text = "Buy arrows or bullets before you head out." }
	end
	return out
end

---------------------------------------------------------------------------
-- Activation
---------------------------------------------------------------------------
function M:OnActivate()
	local cd = State.cdLength
	cd["Arcane Shot"] = 6
	cd["Summon Hawk"] = 6
	cd["Multi-Shot"] = 10
	cd["Aimed Shot"] = 10
	cd["Raptor Strike"] = 6
	cd["Mongoose Bite"] = 5
	cd["Immolation Trap"] = 30
	cd["Explosive Trap"] = 30
	cd["Freezing Trap"] = 30
	cd["Frost Trap"] = 30
	cd["Volley"] = 30
	cd["Bestial Wrath"] = 120
	cd["Rapid Fire"] = 300
	cd["Intimidation"] = 60
	cd["Disengage"] = 5
	local B = DPS.Bars()
	if B and B.TrackExtra then
		B:TrackExtra("Hunter's Mark", 120)
	end
	if B and B.OnCast and not self.hooked then
		self.hooked = true
		B:OnCast(function(name)
			local others = SHARED[name]
			if others then
				local now = GetTime()
				for _, o in ipairs(others) do State.lastCast[o] = now end
			end
		end)
	end
end

DPS:RegisterClass("HUNTER", M)
